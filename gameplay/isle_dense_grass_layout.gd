extends RefCounted
## Compact weighted tile layout for the 100x grass pass. Only requested tiles
## materialize roots; the persistent data is a small table of mask cell IDs.
const Map = preload("res://gameplay/open_map.gd")
const Cover = preload("res://gameplay/isle_grass_cover.gd")
const TILE_SIZE := 6.0
const EXTRA_COUNT := 507771
const MIN_COVERAGE := 0.30
const MIN_DRY_MARGIN := 0.25
const STREAM_SEED := 719431087
# OpenMap.terrain_height reaches full upland weight 3.3 m inland.
const SATURATED_INLAND := 3.31

static var _coverage: Image
static var _dimensions := Vector2i.ZERO
static var _step := Vector2.ZERO
static var _cells: Dictionary = {}
static var _quota: Dictionary = {}

static func plan(coverage: Image) -> Dictionary:
	if not is_instance_valid(coverage) or coverage.is_empty():
		return {}
	if coverage != _coverage:
		_compile(coverage)
	return _quota.duplicate()

static func roots(coverage: Image, key: Vector2i, count: int) -> PackedVector3Array:
	var result := PackedVector3Array()
	if count <= 0 or not is_instance_valid(coverage) or coverage.is_empty():
		return result
	if coverage != _coverage:
		_compile(coverage)
	if not _cells.has(key):
		return result
	var data: Array = _cells[key]
	var ids: PackedInt32Array = data[0]
	var cumulative: PackedFloat32Array = data[1]
	var limit: float = cumulative[-1]
	var tile := _tile_rect(key)
	# Signed distance to the rim is 1-Lipschitz. When the tile centre exceeds
	# the farthest corner plus the saturation range, all positions have exactly
	# the same height result at any distance in that range.
	var centre_distance := Map.coast_distance(tile.get_center())
	var radius := tile.size.length() * 0.5
	var fully_inland := centre_distance < -(SATURATED_INLAND + radius)
	var segments := PackedVector2Array()
	var crossings := PackedVector2Array()
	if not fully_inland:
		var max_reach := absf(centre_distance) + 2.0 * radius + 0.0001
		var previous := Map.DRY_RIM.back() as Vector2
		for endpoint in Map.DRY_RIM:
			if _edge_distance_sq(tile.get_center(), previous, endpoint) <= max_reach * max_reach:
				segments.append(previous)
				segments.append(endpoint)
			if absf(centre_distance) <= radius and minf(previous.y, endpoint.y) <= tile.end.y and maxf(previous.y, endpoint.y) >= tile.position.y:
				crossings.append(previous)
				crossings.append(endpoint)
			previous = endpoint
	var rng := RandomNumberGenerator.new()
	rng.seed = STREAM_SEED + key.x * 1597334677 + key.y * 3812015801
	result.resize(count)
	var filled := 0
	# All cells have four mask values >= .30, so an interpolated root cannot
	# enter a bare route. Check the real coastline before using its exact Y.
	for attempt in range(count * 3 + 32):
		if filled == count:
			break
		var cell_id := ids[mini(cumulative.bsearch(rng.randf() * limit), ids.size() - 1)]
		var index := Vector2i(cell_id % _dimensions.x, cell_id / _dimensions.x)
		var cell := Rect2(_cell_origin(index), _step).intersection(tile)
		var at := cell.position + cell.size * Vector2(rng.randf(), rng.randf()).clamp(
			Vector2(0.00005,0.00005), Vector2(0.99995,0.99995))
		var distance := -SATURATED_INLAND
		if not fully_inland:
			distance = _edge_signed_distance(at, segments, crossings, centre_distance < 0.0)
		if distance > -MIN_DRY_MARGIN or Map._blocked_by_rock(at):
			continue
		result[filled] = Vector3(at.x, Map.terrain_height(at, distance), at.y)
		filled += 1
	# A malformed externally supplied mask never causes wet or trail roots.
	result.resize(filled)
	return result

static func _compile(coverage: Image) -> void:
	_coverage = coverage
	_cells.clear()
	_quota.clear()
	_dimensions = coverage.get_size()
	if _dimensions.x < 2 or _dimensions.y < 2:
		return
	_step = (Cover.MAX - Cover.MIN) / Vector2(_dimensions)
	var bytes := coverage.get_data() if coverage.get_format() == Image.FORMAT_R8 else PackedByteArray()
	var raw: Dictionary = {}
	for y in range(_dimensions.y - 1):
		for x in range(_dimensions.x - 1):
			var id := y * _dimensions.x + x
			var a := _value(coverage, bytes, x, y)
			if a < MIN_COVERAGE:
				continue
			var b := _value(coverage, bytes, x+1, y)
			var c := _value(coverage, bytes, x, y+1)
			var d := _value(coverage, bytes, x+1, y+1)
			if minf(minf(a,b), minf(c,d)) < MIN_COVERAGE:
				continue
			var origin := _cell_origin(Vector2i(x,y))
			var rect := Rect2(origin, _step)
			var lo := Vector2i((origin / TILE_SIZE).floor())
			var hi := Vector2i((rect.end / TILE_SIZE).floor())
			var density := (a + b + c + d) * 0.25
			for iz in range(lo.y, hi.y + 1):
				for ix in range(lo.x, hi.x + 1):
					var key := Vector2i(ix,iz)
					var area := rect.intersection(_tile_rect(key)).get_area()
					if area < 0.00001:
						continue
					if not raw.has(key):
						raw[key] = [PackedInt32Array(), PackedFloat32Array(), 0.0]
					var data: Array = raw[key]
					data[2] += density * area
					data[0].append(id)
					data[1].append(data[2])
	var keys := raw.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y if a.y != b.y else a.x < b.x)
	var total := 0.0
	for key in keys:
		total += raw[key][2]
	if total <= 0.0:
		return
	var accumulated := 0.0
	var used := 0
	for key in keys:
		var data: Array = raw[key]
		accumulated += data[2]
		var target := roundi(EXTRA_COUNT * accumulated / total)
		var quota := target - used
		if quota > 0:
			_cells[key] = data
			_quota[key] = quota
		used = target

# An edge farther from the centre than the nearest edge plus two cell radii
# cannot be the nearest edge anywhere in the tile (triangle inequality).
static func _edge_distance_sq(p: Vector2, a: Vector2, b: Vector2) -> float:
	var e := b - a
	var r := p - a
	var t := clampf(r.dot(e) / e.length_squared(), 0.0, 1.0)
	return (r - e * t).length_squared()

static func _edge_signed_distance(at: Vector2, edges: PackedVector2Array,
		crossings: PackedVector2Array, centre_inside: bool) -> float:
	var best := INF
	for i in range(0, edges.size(), 2):
		best = minf(best, _edge_distance_sq(at, edges[i], edges[i+1]))
	var inside := centre_inside
	if not crossings.is_empty():
		inside = false
		for i in range(0, crossings.size(), 2):
			var a := crossings[i]
			var b := crossings[i+1]
			if (a.y > at.y) != (b.y > at.y):
				if at.x < a.x + (b.x - a.x) * (at.y - a.y) / (b.y - a.y):
					inside = not inside
	return sqrt(best) * (-1.0 if inside else 1.0)

static func _cell_origin(index: Vector2i) -> Vector2:
	return Cover.MIN + (Vector2(index) + Vector2(0.5, 0.5)) * _step

static func _tile_rect(key: Vector2i) -> Rect2:
	return Rect2(Vector2(key) * TILE_SIZE, Vector2.ONE * TILE_SIZE)

static func _value(image: Image, bytes: PackedByteArray, x: int, y: int) -> float:
	if not bytes.is_empty():
		return float(bytes[y * _dimensions.x + x]) / 255.0
	return image.get_pixel(x,y).r
