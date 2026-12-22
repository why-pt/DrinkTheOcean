extends RefCounted
## Authoritative, island-local turf coverage. R8 texel centres match the CPU
## bilinear sampler and the GPU's linear clamp sampler (X across, +Z down).
const Map = preload("res://gameplay/open_map.gd")
const Housing = preload("res://gameplay/isle_housing_layout.gd")
const TradeBase = preload("res://gameplay/trade_base_layout.gd")
const Biomes = preload("res://gameplay/north_biomes.gd")
const BuildLots = preload("res://economy/isle_build_lots.gd")
const WestRing = preload("res://gameplay/isle_west_ring.gd")
const FarWalks = preload("res://gameplay/far_walk_dressing.gd")
const SouthTerrace = preload("res://gameplay/south_terrace_layout.gd")
const MIN := Map.VIEW_MIN
const MAX := Map.VIEW_MAX
const SIZE := Vector2i(384, 400)
const STEP := (MAX - MIN) / Vector2(SIZE)
const DEFAULT_SITES: Array[Vector3] = [
	Vector3(43.1, 46.3, 2.45), Vector3(46.25, 48.5, 2.65),
	Vector3(51.92, 51.55, 4.55), Vector3(53.2, 72.1, 5.0),
	Vector3(-18.0, 46.6, 4.2), Vector3(2.4, 74.7, 3.6)
]
const START_ROUTES := [TradeBase.START_TO_SHORE,TradeBase.WATER_TO_TANK,TradeBase.WATER_TO_MARKET,
	TradeBase.TANK_TO_WORKSHOP,TradeBase.WORKSHOP_TO_BEACON,TradeBase.ARRIVAL_TO_JUNCTION,
	TradeBase.PUBLIC_MARKET_SPUR,TradeBase.INLAND_SPUR,TradeBase.COVE_SPUR]
static var _cached: Image

static func build(exclusions: Array[Vector3] = []) -> Image:
	if exclusions.is_empty() and is_instance_valid(_cached):
		return _cached
	var terrain := _make_ground()
	var clear := PackedByteArray()
	clear.resize(SIZE.x * SIZE.y)
	clear.fill(255)
	for i in Biomes.PATH_ANCHORS.size():
		_clear_route(clear, Biomes.PATH_ANCHORS[i], 0.96 if i < 4 else 0.77)
	for route in START_ROUTES:
		_clear_route(clear, route, 0.72)
	_clear_disk(clear, TradeBase.TANK,1.15,.54)
	_clear_disk(clear,TradeBase.START_BOARD,.70,.34)
	_clear_rect(clear,Rect2(TradeBase.WORKSHOP_FRAME-Vector2(1.70,1.1),Vector2(3.4,2.2)),.54)
	_clear_disk(clear, TradeBase.CHECKOUT_FRAME, 1.30, .65)
	_clear_disk(clear, TradeBase.WORKSHOP_FRAME, 1.17, .65)
	_clear_route(clear, [TradeBase.QUEUE_HEAD, TradeBase.queue_slot(2)], 0.70)
	var housing_paths := Housing.routes()
	for i in housing_paths.size():
		_clear_route(clear, housing_paths[i], .94 if i == 0 else .60)
	_clear_route(clear,SouthTerrace.BRANCH,0.89)
	_clear_rect(clear,SouthTerrace.PAD,0.60)
	for route in WestRing.paths():
		_clear_route(clear, route, 0.88)
	for route in FarWalks.paths():
		_clear_route(clear,route,.79)
	_clear_disk(clear, WestRing.WEST_VIEW, 1.78, .68)
	_clear_disk(clear, WestRing.GROVE, 2.04, .63)
	for site in Housing.scenery_clearance():
		_clear_disk(clear, Vector2(site.x, site.y), site.z, .70)
	for site in Biomes.LANDMARKS:
		_clear_disk(clear, Vector2(site.x, site.y), site.z * 0.70, 1.65)
	for site in DEFAULT_SITES:
		_clear_disk(clear, Vector2(site.x, site.y), site.z, 1.0)
	for site in exclusions:
		_clear_disk(clear, Vector2(site.x, site.y), site.z, 1.0)
	_clear_disk(clear, Vector2(0.0, -0.5), 4.95, 1.35)
	_clear_disk(clear, Map.LIGHTHOUSE, 1.55, 0.85)
	_clear_disk(clear, Map.EAST_COVE, 1.15, 0.95)
	for plot_id in BuildLots.PLOT_COUNT:
		_clear_rect(clear, BuildLots.footprint(plot_id), 0.52)
	for i in terrain.size():
		terrain[i] = (terrain[i] * clear[i] + 127) / 255
	var image := Image.create_from_data(SIZE.x, SIZE.y, false, Image.FORMAT_R8, terrain)
	if exclusions.is_empty():
		_cached = image
	return image

static func sample(image: Image, at: Vector2) -> float:
	if not is_instance_valid(image):
		return 0.0
	var dims := Vector2(image.get_size())
	var p := ((at - MIN) / (MAX - MIN) * dims - Vector2(0.5, 0.5)).clamp(Vector2.ZERO, dims - Vector2.ONE)
	var lo := Vector2i(p.floor())
	var hi := Vector2i(p.ceil())
	var t := p - Vector2(lo)
	return lerpf(
		lerpf(image.get_pixel(lo.x,lo.y).r, image.get_pixel(hi.x,lo.y).r, t.x),
		lerpf(image.get_pixel(lo.x,hi.y).r, image.get_pixel(hi.x,hi.y).r, t.x), t.y)

static func _make_ground() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(SIZE.x * SIZE.y)
	# Exact polygon distances on one sample per 5x5 terrain texels; linear
	# interpolation is enough as turf coverage fades several metres before shore.
	const SKIP := 5
	var grid_size := Vector2i(ceili(float(SIZE.x) / SKIP) + 1, ceili(float(SIZE.y) / SKIP) + 1)
	var sdf := PackedFloat32Array()
	sdf.resize(grid_size.x * grid_size.y)
	for row in grid_size.y:
		for col in grid_size.x:
			var at := MIN + (Vector2(col, row) * SKIP + Vector2(0.5, 0.5)) * STEP
			sdf[row * grid_size.x + col] = -Map.coast_distance(at)
	for row in SIZE.y:
		var j := row / SKIP
		var fy := float(row % SKIP) / SKIP
		for col in SIZE.x:
			var i := col / SKIP
			var fx := float(col % SKIP) / SKIP
			var k := j * grid_size.x + i
			var inland := lerpf(lerpf(sdf[k], sdf[k+1],fx),
				lerpf(sdf[k+grid_size.x],sdf[k+grid_size.x+1],fx),fy)
			if inland < 0.95:
				continue
			var at := MIN + (Vector2(col,row) + Vector2(0.5,0.5)) * STEP
			var coarse := _noise(at * 0.091 + Vector2(3.2, 9.3))
			var middle := _noise(at * 0.245 + Vector2(23.4, 6.7))
			var fine := _noise(at * 0.70 - Vector2(8.7, 7.3))
			var north := smoothstep(13.0, 27.0, at.y)
			var beach := smoothstep(0.95, 5.0 + 2.6 * coarse - 1.5 * north, inland)
			var patch := smoothstep(0.34, 0.70, coarse * 0.64 + middle * 0.28 + fine * 0.08 + 0.10 * north)
			var cover := patch * beach * lerpf(0.72, 1.0, north)
			out[row * SIZE.x + col] = roundi(255.0 * cover)
	return out

static func _clear_route(clear: PackedByteArray, points: Array, radius: float) -> void:
	for i in range(points.size() - 1):
		var a: Vector2 = points[i]
		var b: Vector2 = points[i+1]
		var pre: Vector2 = points[maxi(i-1,0)]
		var post: Vector2 = points[mini(i+2,points.size()-1)]
		var n := maxi(2, ceili(a.distance_to(b) / 0.40))
		for j in n:
			_clear_disk(clear, a.cubic_interpolate(b,pre,post,float(j)/n), radius, 0.68)
	_clear_disk(clear, points.back(), radius, 0.68)

static func _clear_disk(clear: PackedByteArray, at: Vector2, radius: float, feather: float) -> void:
	var p := (at - MIN) / STEP - Vector2(0.5, 0.5)
	var reach := Vector2.ONE * (radius + feather) / STEP
	var lo := Vector2i((p - reach).floor()).max(Vector2i.ZERO)
	var hi := Vector2i((p + reach).ceil()).min(SIZE - Vector2i.ONE)
	for row in range(lo.y, hi.y + 1):
		for col in range(lo.x, hi.x + 1):
			var dist := ((p - Vector2(col,row)) * STEP).length()
			var strength := roundi(smoothstep(radius,radius + feather,dist) * 255.0)
			var i := row * SIZE.x + col
			clear[i] = mini(clear[i], strength)

static func _clear_rect(clear: PackedByteArray, rect: Rect2, feather: float) -> void:
	var outer := rect.grow(feather)
	var lo := Vector2i(((outer.position - MIN) / STEP).floor()).max(Vector2i.ZERO)
	var hi := Vector2i(((outer.end - MIN) / STEP).ceil()).min(SIZE - Vector2i.ONE)
	for row in range(lo.y, hi.y + 1):
		for col in range(lo.x, hi.x + 1):
			var at := MIN + (Vector2(col, row) + Vector2(0.5, 0.5)) * STEP
			var excess := ((at - rect.get_center()).abs() - rect.size*0.5).max(Vector2.ZERO)
			var strength := roundi(255.0 * smoothstep(0.0, feather, excess.length()))
			var i := row * SIZE.x + col
			clear[i] = mini(clear[i], strength)

static func _hash(x: int, y: int) -> float:
	var t := x * 374761393 + y * 668265263
	t = ((t ^ (t >> 13)) * 1274126177) & 0x7fffffff
	return float((t ^ (t >> 16)) & 65535) / 65535.0

static func _noise(p: Vector2) -> float:
	var i := Vector2i(p.floor())
	var f := p - Vector2(i)
	var s := f * f * (Vector2(3.0,3.0) - 2.0 * f)
	return lerpf(lerpf(_hash(i.x,i.y), _hash(i.x+1,i.y), s.x),
		lerpf(_hash(i.x,i.y+1), _hash(i.x+1,i.y+1), s.x),s.y)
