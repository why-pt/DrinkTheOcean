extends RefCounted
## Island-local geometry shared by renderer, server movement, fauna and set dressing.
const ActorContact = preload("res://gameplay/actor_contact.gd")
const VIEW_MIN := Vector2(-76, -20)
const VIEW_MAX := Vector2(76, 138)
const SHORE_SLOPE := 0.31
const TIDE_FULL := -0.245
const WADING_DEPTH := 0.075
const LIGHTHOUSE := Vector2(-14, -2)
const HILL := Vector2(0, 10)
const EAST_COVE := Vector2(13, 3)
const ORIGINAL_RIM: Array[Vector2] = [
	Vector2(-19, 3), Vector2(-18.6, -1.6), Vector2(-16.8, -5.7),
	Vector2(-14.6, -7.7), Vector2(-11.8, -8.7), Vector2(-9.0, -7.6),
	Vector2(-7.0, -5.8), Vector2(-5.4, -4.1), Vector2(-4.48, -3.58),
	Vector2(4.48, -3.58), Vector2(5.33, -3.72), Vector2(6.6, -4.3),
	Vector2(8.7, -5.9), Vector2(11.6, -7.7), Vector2(14.7, -7.6),
	Vector2(17.7, -5.0), Vector2(19.0, -1.3), Vector2(18.9, 2.4),
	Vector2(16.6, 4.7), Vector2(16.8, 7.3), Vector2(18.4, 10.1),
	Vector2(17.2, 13.4), Vector2(13.45, 15.5), Vector2(9.4, 16.4),
	Vector2(4.9, 16.1), Vector2(0, 17.0), Vector2(-4.7, 16.6),
	Vector2(-8.1, 15.9), Vector2(-11.6, 14.0), Vector2(-15.1, 12.5),
	Vector2(-17.7, 10.0), Vector2(-19.1, 6.6),
]
# Starter shores are identical except for the walkable neck to the new northern island.
const DRY_RIM: Array[Vector2] = [
	Vector2(-19, 3), Vector2(-18.6, -1.6), Vector2(-16.8, -5.7),
	Vector2(-14.6, -7.7), Vector2(-11.8, -8.7), Vector2(-9, -7.6),
	Vector2(-7, -5.8), Vector2(-5.4, -4.1), Vector2(-4.48, -3.58),
	Vector2(4.48, -3.58), Vector2(5.33, -3.72), Vector2(6.6, -4.3),
	Vector2(8.7, -5.9), Vector2(11.6, -7.7), Vector2(14.7, -7.6),
	Vector2(17.7, -5), Vector2(19, -1.3), Vector2(18.9, 2.4),
	Vector2(16.6, 4.7), Vector2(16.8, 7.3), Vector2(18.4, 10.1),
	Vector2(17.2, 13.4), Vector2(13.45, 15.5), Vector2(9.4, 16.4),
	Vector2(4.9, 16.1), Vector2(0, 17), Vector2(-4.7, 16.6),
	Vector2(-4.8, 20), Vector2(-1.3, 23.1), Vector2(12, 24.5),
	Vector2(22.4, 22.2), Vector2(31.5, 19.1), Vector2(44.8, 18.3),
	Vector2(53.5, 23.2), Vector2(61.5, 32.4), Vector2(64.2, 39.7),
	Vector2(62.3, 48.2), Vector2(55.6, 52.3), Vector2(50.2, 52.2),
	Vector2(46.8, 56.2), Vector2(48.8, 63.9), Vector2(55.8, 66.1),
	Vector2(59.7, 72.7), Vector2(58.5, 81.4), Vector2(62.1, 88.3),
	Vector2(60.1, 96.2), Vector2(53.6, 103.7), Vector2(46.7, 109),
	Vector2(34.7, 110.8), Vector2(29, 114.8), Vector2(23.3, 123.4),
	Vector2(13.1, 125.9), Vector2(3.1, 122.4), Vector2(-6.3, 118.6),
	Vector2(-15.3, 120.9), Vector2(-25.3, 123.1), Vector2(-35.9, 119.7),
	Vector2(-45.9, 112.6), Vector2(-51.3, 105.6), Vector2(-59.9, 99.1),
	Vector2(-64.4, 89.3), Vector2(-63.5, 80.8), Vector2(-59.2, 73.4),
	Vector2(-57.8, 66.7), Vector2(-62.6, 58.4), Vector2(-65.3, 49.8),
	Vector2(-63.1, 41.4), Vector2(-58.4, 34.4), Vector2(-50.9, 33.2),
	Vector2(-44.8, 27.7), Vector2(-41.5, 22), Vector2(-34.3, 18.2),
	Vector2(-27.3, 16.2), Vector2(-25, 19.1), Vector2(-17.3, 20.2),
	Vector2(-12.6, 18), Vector2(-11.6, 14), Vector2(-15.1, 12.5),
	Vector2(-17.7, 10), Vector2(-19.1, 6.6),
]
const WEST_RIDGE := Vector2(-32, 48)
const INLAND_BASIN := Vector2(0, 49)
const EAST_BAY := Vector2(36, 46)
const NORTH_HEAD := Vector2(-8, 100)
const COAST_RESOLUTION := Vector2i(1088, 1128)
const SDF_RANGE := 24.0
static var _coast_image: Image
static var _coast_texture: ImageTexture

const FREIGHT_GANGWAY := Rect2(-2.39,-10.24,1.08,7.23)
const PIER := Rect2(3.43, -6.54, 0.96, 3.36)
# Only broad cores are solid; outer shelves and the eastern approach stay walkable.
const HEADLAND_CORES: Array[Vector4] = [
	Vector4(-16.68,-3.95,0.70,0.95), Vector4(-16.18,-4.88,0.61,0.90),
	Vector4(-15.27,-5.49,0.84,0.57), Vector4(-14.11,-5.32,0.55,0.41),
	Vector4(-4.93,8.58,0.35,0.26), Vector4(-4.15,9.52,0.48,0.28),
]

static func coast_distance(p: Vector2) -> float:
	return _distance_for_rim(p, DRY_RIM)

static func _distance_for_rim(p: Vector2, rim: Array[Vector2]) -> float:
	var near_squared := INF
	var inside := false
	var a := rim.back() as Vector2
	for b in rim:
		var e := b - a
		var r := p - a
		var t := clampf(r.dot(e) / e.length_squared(), 0.0, 1.0)
		near_squared = minf(near_squared, (r - e * t).length_squared())
		if (a.y > p.y) != (b.y > p.y):
			if p.x < a.x + (b.x - a.x) * (p.y - a.y) / (b.y - a.y):
				inside = not inside
		a = b
	return sqrt(near_squared) * (-1.0 if inside else 1.0)

static func mound(p: Vector2, center: Vector2, radius: Vector2, height: float) -> float:
	var weight := maxf(0.0, 1.0 - ((p - center) / radius).length_squared())
	return height * weight * weight

static func terrain_height(p: Vector2, distance: float) -> float:
	if distance > 0.0:
		return -SHORE_SLOPE * distance
	var hills := mound(p, HILL, Vector2(10.0, 7.4), 1.45)
	hills += mound(p, Vector2(-13.1, 5.2), Vector2(5.6, 6.3), 0.68)
	hills += mound(p, Vector2(11.0, 11.6), Vector2(5.8, 5.5), 0.48)
	# Keep the old mounds, including the shallow northern shell strand. Where
	# the attachment removed some old wet fringe, only the neck becomes flat.
	if p.y > 11.5 and p.y < 20.0 and hills > 0.0:
		hills *= smoothstep(0.0, 2.1, -_distance_for_rim(p, ORIGINAL_RIM))
	else:
		hills *= smoothstep(0.0, 2.1, -distance)
	if p.y <= 20.0:
		return hills
	# Broad landmarks with low grades; the route from the narrow neck stays clear.
	var uplands := mound(p, Vector2(-38, 51), Vector2(24, 23), 4.7)
	uplands += mound(p, Vector2(-32, 80), Vector2(23, 24), 2.8)
	uplands += mound(p, Vector2(0, 54), Vector2(31, 26), 0.93)
	uplands += mound(p, Vector2(35, 44), Vector2(22, 21), 3.2)
	uplands += mound(p, Vector2(31, 81), Vector2(26, 22), 3.6)
	uplands += mound(p, Vector2(-8, 100), Vector2(37, 31), 6.3)
	return hills + uplands * smoothstep(20.0, 30.0, p.y) * smoothstep(0.0, 3.3, -distance)

static func ground_y(p: Vector2) -> float:
	return terrain_height(p, coast_distance(p))

static func foot_y(p: Vector2) -> float:
	var y := ground_y(p)
	if FREIGHT_GANGWAY.has_point(p):return maxf(y,.148)
	if PIER.has_point(p):
		return maxf(y, 0.151 * smoothstep(0.0, 0.42, -p.y - 3.18))
	return y

static func _blocked_by_rock(p: Vector2) -> bool:
	for core in HEADLAND_CORES:
		if ((p - Vector2(core.x, core.y)) / Vector2(core.z, core.w)).length_squared() < 1.0:
			return true
	return false

static func walkable(p: Vector2, surface_y: float = TIDE_FULL) -> bool:
	if not p.is_finite() or _blocked_by_rock(p):
		return false
	if PIER.has_point(p) or FREIGHT_GANGWAY.has_point(p):
		return true
	return ground_y(p) >= surface_y - WADING_DEPTH

static func walk_speed(p: Vector2, surface_y: float) -> float:
	if PIER.has_point(p) or FREIGHT_GANGWAY.has_point(p):
		return 1.0
	var depth := surface_y - ground_y(p)
	return lerpf(1.0, 0.73, smoothstep(0.005, WADING_DEPTH, depth))

static func _can_step(from: Vector2, target: Vector2, surface_y: float) -> bool:
	if walkable(target, surface_y):
		return true
	# If the rising tide catches a player beyond the new limit, retreat remains legal.
	return not _blocked_by_rock(target) and not walkable(from, surface_y) and ground_y(target) > ground_y(from) + 0.0001

static func walk(from: Vector2, toward: Vector2, surface_y: float = TIDE_FULL, obstacles: Array = [], foot_offset: float = 0.0) -> Vector2:
	if not from.is_finite() or not toward.is_finite():
		return from
	var pending := (toward - from).limit_length(2.4)
	var count := clampi(ceili(pending.length() / 0.115), 1, 21)
	var unit := pending / count
	var at := from
	for i in count:
		var next := at + unit
		if not obstacles.is_empty():
			next = ActorContact.solve(at, next, obstacles, foot_offset)
		var terrain_next := _step(at, next, surface_y)
		# Terrain sliding projects the endpoint onto an axis. This new path must
		# not enter a prop even if the original diagonal touched neither.
		if not obstacles.is_empty() and not terrain_next.is_equal_approx(next):
			var safe := ActorContact.solve(at, terrain_next, obstacles, foot_offset)
			at = safe if _can_step(at, safe, surface_y) else at
		else:
			at = terrain_next
	return at

static func _step(from: Vector2, toward: Vector2, surface_y: float) -> Vector2:
	if _can_step(from, toward, surface_y):
		return toward
	var along_x := Vector2(toward.x, from.y)
	var along_z := Vector2(from.x, toward.y)
	if _can_step(from, along_x, surface_y):
		return along_x
	if _can_step(from, along_z, surface_y):
		return along_z
	return from

static func coast_texture() -> ImageTexture:
	# Pixel centers match shader sampling in world coordinates. Each texel is ~0.14 m.
	# Evaluate only within a segment's clamping rectangle; sign comes from exact
	# sorted scanline crossings, including the concave inlet and narrow land neck.
	if is_instance_valid(_coast_texture):
		return _coast_texture
	var width := COAST_RESOLUTION.x
	var height := COAST_RESOLUTION.y
	var unit := (VIEW_MAX - VIEW_MIN) / Vector2(COAST_RESOLUTION)
	var first := VIEW_MIN + unit * 0.5
	var squared := PackedFloat32Array()
	squared.resize(width * height)
	squared.fill(SDF_RANGE * SDF_RANGE)
	var crossings: Array[PackedFloat32Array] = []
	for row in height:
		crossings.append(PackedFloat32Array())
	var a := DRY_RIM.back() as Vector2
	for b in DRY_RIM:
		_accumulate_segment(a, b, first, unit, squared, crossings)
		a = b
	var bytes := PackedByteArray()
	bytes.resize(width * height * 4)
	for row in height:
		var crossing := crossings[row]
		crossing.sort()
		var crossed := 0
		var point := first.x
		for col in width:
			while crossed < crossing.size() and point >= crossing[crossed]:
				crossed += 1
			var index := row * width + col
			var distance := sqrt(squared[index]) * (1.0 if crossed % 2 == 0 else -1.0)
			bytes.encode_float(index * 4, distance / (SDF_RANGE * 2.0) + 0.5)
			point += unit.x
	_coast_image = Image.create_from_data(width, height, false, Image.FORMAT_RF, bytes)
	_coast_texture = ImageTexture.create_from_image(_coast_image)
	return _coast_texture

static func _accumulate_segment(a: Vector2, b: Vector2, first: Vector2, unit: Vector2,
		squared: PackedFloat32Array, crossings: Array[PackedFloat32Array]) -> void:
	var width := COAST_RESOLUTION.x
	var height := COAST_RESOLUTION.y
	var low := a.min(b)
	var high := a.max(b)
	var edge := b - a
	var inverse := 1.0 / edge.length_squared()
	var first_row := clampi(ceili((low.y - SDF_RANGE - first.y) / unit.y), 0, height - 1)
	var last_row := clampi(floori((high.y + SDF_RANGE - first.y) / unit.y), 0, height - 1)
	var first_col := clampi(ceili((low.x - SDF_RANGE - first.x) / unit.x), 0, width - 1)
	var last_col := clampi(floori((high.x + SDF_RANGE - first.x) / unit.x), 0, width - 1)
	var x0 := first.x + float(first_col) * unit.x - a.x
	for row in range(first_row, last_row + 1):
		var y := first.y + float(row) * unit.y
		var ey := y - a.y
		if (a.y > y) != (b.y > y):
			var scan := crossings[row]
			scan.append(a.x + edge.x * (ey / edge.y))
			crossings[row] = scan
		var dx := x0
		var offset := row * width
		var py := ey * edge.y
		for col in range(first_col, last_col + 1):
			var t := clampf((dx * edge.x + py) * inverse, 0.0, 1.0)
			var rx := dx - edge.x * t
			var ry := ey - edge.y * t
			var d2 := rx * rx + ry * ry
			var index := offset + col
			if d2 < squared[index]:
				squared[index] = d2
			dx += unit.x

static func visual_distance(p: Vector2) -> float:
	# Bilinear atlas sampling for visual terrain limits its build cost. Movement and
	# prop ground heights still use exact signed polygon distance.
	if not is_instance_valid(_coast_image):
		coast_texture()
	var uv := (p - VIEW_MIN) / (VIEW_MAX - VIEW_MIN)
	var pixel := (uv * Vector2(COAST_RESOLUTION) - Vector2(0.5, 0.5)).clamp(Vector2.ZERO, Vector2(COAST_RESOLUTION - Vector2i.ONE))
	var x := floori(pixel.x)
	var y := floori(pixel.y)
	var right := mini(x + 1, COAST_RESOLUTION.x - 1)
	var below := mini(y + 1, COAST_RESOLUTION.y - 1)
	var u := pixel.x - float(x)
	var v := pixel.y - float(y)
	var top := lerpf(_coast_image.get_pixel(x, y).r, _coast_image.get_pixel(right, y).r, u)
	var bottom := lerpf(_coast_image.get_pixel(x, below).r, _coast_image.get_pixel(right, below).r, u)
	return (lerpf(top, bottom, v) - 0.5) * (SDF_RANGE * 2.0)
