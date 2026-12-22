extends Node3D
## Region-authored vegetation for the expanded north. Does not own land, activities,
## saves, collisions or the starter coast. Add under an identity TradeIsland.
const Housing = preload("res://gameplay/isle_housing_layout.gd")
const Map = preload("res://gameplay/open_map.gd")
const Postcard = preload("res://economy/isle_photo_postcard.gd")
const WestRing = preload("res://gameplay/isle_west_ring.gd")
const FarWalks = preload("res://gameplay/far_walk_dressing.gd")
const SouthTerrace = preload("res://gameplay/south_terrace_layout.gd")
const BuildLots = preload("res://economy/isle_build_lots.gd")
const MESH_PATH := "res://gameplay/north_plant_meshes.gd"
const BATCH_SIZE := 27.0
const MIN_NORTH := 24.0
const HIGH_WATER_MEAN := Map.TIDE_FULL
const TYPE_NAMES := ["canopy", "understory", "coastal", "meadow", "flowers"]
const LIMITS := [465, 525, 285, 320, 262]
const BACK_DUNE_SLOTS := 54
const ROUTE_MARGIN := [3.0, 1.65, 1.6, 1.35, 1.48]
const MAX_SLOPE := [0.41, 0.53, 0.63, 0.46, 0.45]
const MIN_SHORE := [4.1, 2.3, 0.65, 3.2, 3.65]

# x, z, radius x, radius z. Edge pockets, sheltered slopes and north saddle;
# the central basin and the East Bay arrival stay more open.
const WOODS: Array[Vector4] = [
	Vector4(-24,30,11,5), Vector4(-44,40,9,10), Vector4(-42,57,12,8),
	Vector4(-28,64,10,7), Vector4(-48,77,8,11), Vector4(-31,89,12,10),
	Vector4(-32,108,11,7), Vector4(8,105,14,9), Vector4(22,87,9,12),
	Vector4(41,72,8,8), Vector4(39,31,9,6), Vector4(21,33,12,6),
	Vector4(-15,77,5.9,8.0), Vector4(10,77,6.9,6.6)
]
const MEADOWS: Array[Vector4] = [
	Vector4(-13,31,7,5), Vector4(-19,46,8,6), Vector4(-15,58,8,6),
	Vector4(11,54,10,6), Vector4(16,65,11,8), Vector4(-1,73,9,6),
	Vector4(-17,93,9,6), Vector4(17,114,10,6), Vector4(43,54,8,7),
	Vector4(28,57,7,6), Vector4(51,85,6,9), Vector4(-44,96,7,8),
	Vector4(-9,57,4.7,5.0), Vector4(5,89,6.0,6.2)
]
# Additional stands complete the bare saddle and screen exposed northern/east
# shorelines. Narrow lobes stagger the stands rather than filling the whole map.
const WILD_GROVES: Array[Vector4] = [
	Vector4(-20.0,52.4,6.3,6.4), Vector4(-15.1,64.7,5.7,7.4),
	Vector4(-30.8,100.0,7.0,5.8), Vector4(-42.1,108.7,6.0,6.4),
	Vector4(13.2,57.4,6.2,5.3), Vector4(16.5,72.1,6.3,6.5),
	Vector4(48.5,86.4,6.2,6.1), Vector4(15.3,114.6,6.2,4.2),
	Vector4(8.9,32.4,6.2,5.5)
]
const FLOWER_POCKETS: Array[Vector4] = [
	Vector4(-12.4,31.2,3.8,3.0), Vector4(-8.1,42.5,4.8,3.1),
	Vector4(-11.9,55.8,6.6,4.5), Vector4(-18.5,68.1,5.7,4.2),
	Vector4(-21.0,80.8,5.4,5.6), Vector4(-15.7,105.6,5.8,4.3),
	Vector4(12.1,42.8,6.0,2.4), Vector4(17.2,53.0,6.5,4.2),
	Vector4(9.8,86.1,5.6,4.3), Vector4(27.5,101.2,7.0,5.9),
	Vector4(36.8,58.4,6.1,4.9), Vector4(44.0,96.9,5.2,4.3)
]
# Copies centers of the authored north walking ribbons. Cubic subdivision below
# reproduces the trail curve, so safety margins cover the actual painted path.
const PATH_ANCHORS := [
	[Vector2(-0.02,9.84), Vector2(-2,10.8), Vector2(-4.65,12.62), Vector2(-8,14),
		Vector2(-8.6,19), Vector2(-8,25), Vector2(-7.23,30), Vector2(-6.98,34.05),
		Vector2(-2.44,40.12), Vector2(-0.18,48.68)],
	[Vector2(-7.34,34.31), Vector2(-13.1,36), Vector2(-19.1,40.62), Vector2(-25.55,45.1), Vector2(-31.70,47.92)],
	[Vector2(-0.05,48.85), Vector2(7.5,47.6), Vector2(16.1,46.49), Vector2(23.61,43.76),
		Vector2(30.53,44.06), Vector2(35.74,45.78)],
	[Vector2(-0.13,49.14), Vector2(-0.15,56), Vector2(-2.35,64.8), Vector2(-4.64,73.27),
		Vector2(-5.71,83.35), Vector2(-8.32,92.15), Vector2(-8.09,99.61)],
	[Vector2(-31.66,47.87), Vector2(-32.02,48.09), Vector2(-30.45,49.32),
		Vector2(-28.36,49.88), Vector2(-27.20,50.60)],
	[Vector2(0.52,49.04), Vector2(1.59,49.74), Vector2(2.86,50.55), Vector2(3.96,51.56)],
	[Vector2(35.62,45.68), Vector2(36.04,46.01), Vector2(37.24,46.72),
		Vector2(38.45,47.73), Vector2(39.08,48.55)],
	[Vector2(36.88,46.47), Vector2(38.52,45.59), Vector2(41.55,45.77),
		Vector2(44.2,46.83), Vector2(46.1,48.10), Vector2(47.20,49.24)],
	[Vector2(-8.14,99.45), Vector2(-8.05,100.10), Vector2(-7.03,101.22),
		Vector2(-5.97,102.00), Vector2(-5.05,102.61)]
]
# (x, z, radius). Wide views around district boards and existing landmark props.
const LANDMARKS: Array[Vector3] = [
	Vector3(-30,48,5.8), Vector3(-26.8,50.8,4.0),
	Vector3(1,49,6.6), Vector3(4.2,51.8,4.4),
	Vector3(36,46,6.2), Vector3(39.2,48.8,4.4),
	Vector3(-8,100,6.8), Vector3(-4.8,102.8,4.8)
]
@export var layout_seed := 817322
@export var activity_exclusions: Array[Vector3] = []
var _positions: Array[Dictionary] = []
var _counts := PackedInt32Array([0, 0, 0, 0, 0])
var _back_dune_count := 0
var _rng := RandomNumberGenerator.new()
var _route_cells := {}
var _housing_clearance: Array[Vector3] = []
var _plants_occupied := {}
var _batches := {}
var _available := {}
var _groups: Array[MultiMeshInstance3D] = []

func _ready() -> void:
	if ResourceLoader.exists(MESH_PATH):
		var source := load(MESH_PATH) as GDScript
		build(source.meshes())

func build(variants: Dictionary) -> void:
	# Explicit variant injection also supports headless layout verification.
	for batch in _groups:
		remove_child(batch)
		batch.queue_free()
	_groups.clear()
	_positions.clear()
	_counts.fill(0)
	_back_dune_count = 0
	_reset_layout()
	_available = variants
	_rng.seed = layout_seed
	_housing_clearance = Housing.scenery_clearance()
	_cache_routes()
	for i in WOODS.size():
		_patch(0, WOODS[i], 52, i)
		var rooted := WOODS[i] + Vector4(0.75 * sin(float(i) * 2.4), -0.82, 1.5, 1.8)
		_patch(1, rooted, 41, i + 19)
	for i in MEADOWS.size():
		_patch(3, MEADOWS[i], 39, i + 37)
	_coastal_bands()
	_rng.seed = layout_seed + 79137
	for i in WILD_GROVES.size():
		_patch(0, WILD_GROVES[i], 53, i + 74)
		_patch(1, WILD_GROVES[i] + Vector4(0.51, 0.67, 1.08, 1.16), 39, i + 94)
	for i in FLOWER_POCKETS.size():
		_patch(4, FLOWER_POCKETS[i], 35, i + 200)
	_dune_back_bands()
	_trim_local_clearances()
	_emit_batches()

func _reset_layout() -> void:
	_batches.clear()
	_route_cells.clear()
	_plants_occupied.clear()

func placement_stats() -> Dictionary:
	return {"canopy": _counts[0], "understory": _counts[1], "coastal": _counts[2],
		"back_dune": _back_dune_count, "meadow": _counts[3], "flowering": _counts[4],
		"draw_batches": _groups.size()}

func _patch(kind: int, shape: Vector4, attempts: int, patch_index: int) -> void:
	var center := Vector2(shape.x, shape.y)
	var before := _counts[kind]
	var cap := (19 if kind == 0 else 21) if patch_index >= 74 else (22 if kind == 0 else 24)
	for i in attempts:
		if _counts[kind] - before >= cap:
			break
		var lobe := i % 4
		var phase := float(patch_index) * 2.41 + float(lobe) * TAU / 4.0
		var axis := Vector2(cos(phase), sin(phase))
		var stagger := Vector2(shape.z, shape.w)
		var from := center + axis * stagger * (0.37 + 0.05 * float(lobe))
		var heading := _rng.randf_range(0.0, TAU)
		var radius := sqrt(_rng.randf()) * (0.40 + 0.025 * float(lobe))
		var candidate := from + Vector2(cos(heading), sin(heading)) * radius * stagger
		_try_place(kind, candidate, patch_index)

func _coastal_bands() -> void:
	# Landward escarpments get tapered dune-fan pockets, with long gaps of clean sand.
	var rim := Map.DRY_RIM
	for k in rim.size():
		var half := floori(float(k) * 0.5)
		var i := half if k % 2 == 0 else rim.size() - 1 - half
		var start := rim[i]
		var end := rim[(i + 1) % rim.size()]
		if minf(start.y, end.y) < 27.0 or i % 5 == 1:
			continue
		var edge := end - start
		var tangent := edge.normalized()
		var inward := Vector2(-tangent.y, tangent.x)
		var lobes := clampi(ceili(edge.length() / 4.7), 1, 3)
		for lobe in lobes:
			var middle := start.lerp(end, (float(lobe) + 0.45) / float(lobes))
			var depth := _rng.randf_range(1.0, 3.2)
			for j in 9:
				if _counts[2] >= LIMITS[2] - BACK_DUNE_SLOTS:
					return
				var point := middle + tangent * _rng.randf_range(-1.6, 1.6)
				point += inward * maxf(0.82, depth + _rng.randf_range(-1.25, 1.25))
				_try_place(2, point, i + lobe)

func _dune_back_bands() -> void:
	# Back-dune rosettes sit farther uphill than the existing leading grass.
	# They only colonize selected aspects, leaving clear long sandy frontage.
	var rim := Map.DRY_RIM
	for k in rim.size():
		var half := floori(float(k) * 0.5)
		var i := half if k % 2 == 0 else rim.size() - 1 - half
		var start := rim[i]
		var end := rim[(i + 1) % rim.size()]
		if minf(start.y, end.y) < 35.0 or i % 3 == 2:
			continue
		var tangent := start.direction_to(end)
		var inward := Vector2(-tangent.y, tangent.x)
		var center := start.lerp(end, 0.32 + 0.35 * _rng.randf())
		for j in 8:
			var at := center + tangent * _rng.randf_range(-1.85, 1.85)
			at += inward * _rng.randf_range(3.2, 5.2)
			_try_place(2, at, i + 270)

func _try_place(kind: int, at: Vector2, style: int) -> void:
	if _counts[kind] >= LIMITS[kind] or at.y < MIN_NORTH or _excluded(at, kind):
		return
	var available: Array = _available.get(TYPE_NAMES[kind], [])
	if available.is_empty():
		return
	var distance := Map.coast_distance(at)
	if distance > -MIN_SHORE[kind] or (kind == 2 and distance < -6.0):
		return
	var height := Map.terrain_height(at, distance)
	# Keep 7 cm of soil clearance above the safe high-tide envelope; y=0
	# sand terraces remain eligible instead of having most of their coast bare.
	if height < HIGH_WATER_MEAN + 0.19 or not _slope_supported(at, height, MAX_SLOPE[kind]):
		return
	if not _reserve_spacing(at, kind):
		return
	var choice := _rng.randi_range(0, available.size() - 1)
	if kind == 0 and available.size() == 2 and _rng.randf() < 0.69:
		choice = 0 if style < 8 and at.x < -18.0 else 1
	elif kind == 1 and available.size() == 2 and style >= 94:
		choice = 1 if _rng.randf() < 0.68 else 0
	elif kind == 2 and available.size() == 2 and style >= 270:
		choice = 1 if _rng.randf() < 0.72 else 0
	var vegetation_scale := _rng.randf_range(0.73, 1.27)
	var stretch := Vector3(vegetation_scale, vegetation_scale * _rng.randf_range(0.86, 1.16), vegetation_scale)
	var rotation := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(stretch)
	var transform := Transform3D(rotation, Vector3(at.x, height - 0.022, at.y))
	var sector := Vector2i(floori(at.x / BATCH_SIZE), floori(at.y / BATCH_SIZE))
	var key := Vector4i(sector.x, sector.y, kind, choice)
	if not _batches.has(key):
		_batches[key] = []
	_batches[key].append(transform)
	_counts[kind] += 1
	if kind == 2 and style >= 270:
		_back_dune_count += 1
	_positions.append({"position": at, "kind": kind, "height": height, "variant": choice})

func _slope_supported(at: Vector2, height: float, limit: float) -> bool:
	var dx := absf(Map.ground_y(at + Vector2(0.6, 0.0)) - height)
	var dz := absf(Map.ground_y(at + Vector2(0.0, 0.6)) - height)
	dx = maxf(dx, absf(Map.ground_y(at - Vector2(0.6, 0.0)) - height))
	dz = maxf(dz, absf(Map.ground_y(at - Vector2(0.0, 0.6)) - height))
	return maxf(dx, dz) <= limit * 0.6

func _excluded(at: Vector2, kind: int) -> bool:
	if Postcard.blocks_scatter(at, 1.85 if kind == 0 else 0.30):
		return true
	if BuildLots.in_reserved_footprint(at, 1.85 if kind == 0 else 0.22):
		return true
	for landmark in LANDMARKS:
		if at.distance_squared_to(Vector2(landmark.x, landmark.y)) < landmark.z * landmark.z:
			return true
	for zone in activity_exclusions:
		var radius := zone.z + (1.55 if kind == 0 else (0.65 if kind == 1 else 0.27))
		if at.distance_squared_to(Vector2(zone.x, zone.y)) < radius * radius:
			return true
	for zone in _housing_clearance:
		var radius := zone.z + (1.55 if kind == 0 else (0.65 if kind == 1 else 0.27))
		if at.distance_squared_to(Vector2(zone.x, zone.y)) < radius * radius:
			return true
	var margin: float = ROUTE_MARGIN[kind]
	var cell := Vector2i(floori(at.x / 5.0), floori(at.y / 5.0))
	for neighbor in [Vector2i(-1,-1), Vector2i(0,-1), Vector2i(1,-1), Vector2i(-1,0),
			Vector2i.ZERO, Vector2i(1,0), Vector2i(-1,1), Vector2i(0,1), Vector2i(1,1)]:
		var route: PackedVector2Array = _route_cells.get(cell + neighbor, PackedVector2Array())
		for point in route:
			if at.distance_squared_to(point) < margin * margin:
				return true
	return false

func _cache_routes() -> void:
	for anchors: Array in PATH_ANCHORS + Housing.routes():
		for i in range(anchors.size() - 1):
			var before: Vector2 = anchors[maxi(i - 1, 0)]
			var left: Vector2 = anchors[i]
			var right: Vector2 = anchors[i + 1]
			var after: Vector2 = anchors[mini(i + 2, anchors.size() - 1)]
			var count := maxi(2, ceili(left.distance_to(right) / 0.23))
			for j in range(count + 1):
				var point := left.cubic_interpolate(right, before, after, float(j) / count)
				var key := Vector2i(floori(point.x / 5.0), floori(point.y / 5.0))
				var points: PackedVector2Array = _route_cells.get(key, PackedVector2Array())
				points.append(point)
				_route_cells[key] = points

func _reserve_spacing(at: Vector2, kind: int) -> bool:
	var min_distance := 1.67 if kind == 0 else (0.43 if kind == 1 else 0.34)
	var bin_size := 2.0 if kind == 0 else 0.70
	var group := -1 if kind == 0 else 1
	var cx := floori(at.x / bin_size)
	var cz := floori(at.y / bin_size)
	for z in range(cz - 1, cz + 2):
		for x in range(cx - 1, cx + 2):
			var bucket: PackedVector2Array = _plants_occupied.get(Vector3i(x, z, group), PackedVector2Array())
			for old in bucket:
				if at.distance_squared_to(old) < min_distance * min_distance:
					return false
	var key := Vector3i(cx, cz, group)
	var occupied: PackedVector2Array = _plants_occupied.get(key, PackedVector2Array())
	occupied.append(at)
	_plants_occupied[key] = occupied
	return true

func _trim_local_clearances() -> void:
	# Preserve the generator's seeded sequence everywhere outside the new
	# trail, so plots, resident paths and unrelated groves do not rearrange.
	for key: Vector4i in _batches.keys():
		var keep: Array=[]
		for t: Transform3D in _batches[key]:
			if _clears_plant(Vector2(t.origin.x,t.origin.z),key.z):
				_counts[key.z]-=1
			else:
				keep.append(t)
		if keep.is_empty():
			_batches.erase(key)
		else:
			_batches[key]=keep
	_positions = _positions.filter(func(data:Dictionary)->bool:
		return not _clears_plant(data.position,int(data.kind)))

func _clears_plant(at:Vector2,kind:int)->bool:
	var margin := 1.85 if kind == 0 else (0.62 if kind == 1 else 0.19)
	return WestRing.clears_plant(at,kind) or SouthTerrace.scenery_excluded(at,margin) or FarWalks.clears_plant(at,1.52 if kind==0 else .73)

func _emit_batches() -> void:
	for key: Vector4i in _batches:
		var transforms: Array = _batches[key]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = _available[TYPE_NAMES[key.z]][key.w]
		multimesh.instance_count = transforms.size()
		for i in transforms.size():
			multimesh.set_instance_transform(i, transforms[i])
		var instance := MultiMeshInstance3D.new()
		instance.name = "%s_%d_%d_%d" % [TYPE_NAMES[key.z], key.x, key.y, key.w]
		instance.multimesh = multimesh
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if key.z == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Canopy remains visible on overlooks, while sub-metre plants cull
		# before their reeds/flowers get too small to resolve.
		if key.z != 0:
			instance.visibility_range_end = 122.0 if key.z == 1 else 93.0
			instance.visibility_range_end_margin = 8.0
		add_child(instance)
		_groups.append(instance)
