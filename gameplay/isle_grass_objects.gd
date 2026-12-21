extends RefCounted
## Deterministic near/medium-distance grass objects over the same island-local
## greenness mask as terrain. Not part of navigation, physics or save data.
const OpenMap = preload("res://gameplay/open_map.gd")
const ROOT_NAME := &"IsleGrassObjects"
const TILE_SIZE := 22.0
const STEP := 0.90
const MIN_COVER := 0.30
const MAX_INSTANCES := 8000
const MAX_BATCHES := 120
const TILE_VIEW_RANGE := 48.0

static func populate(parent: Node3D, coverage: Image, height_at: Callable) -> Node3D:
	var previous := parent.get_node_or_null(NodePath(ROOT_NAME)) as Node3D
	if previous != null:
		return previous
	var layer := Node3D.new()
	layer.name = ROOT_NAME
	layer.set_meta(&"instance_count", 0)
	layer.set_meta(&"batch_count", 0)
	layer.set_meta(&"placement_roots", PackedVector3Array())
	parent.add_child(layer)
	if coverage == null or coverage.is_empty() or not height_at.is_valid():
		return layer
	var cover_rule := load("res://gameplay/isle_grass_cover.gd") as GDScript
	var blade_source := load("res://gameplay/isle_grass_blade_mesh.gd") as GDScript
	if cover_rule == null or blade_source == null:
		return layer
	var blades: Array[Mesh] = blade_source.variants()
	if blades.size() < 2:
		return layer
	var minimum := OpenMap.VIEW_MIN
	var maximum := OpenMap.VIEW_MAX
	var size := maximum - minimum
	var tile_count := Vector2i(ceili(size.x / TILE_SIZE), ceili(size.y / TILE_SIZE))
	var rng := RandomNumberGenerator.new()
	var instances := 0
	var placements := PackedVector3Array()
	var batches := 0
	for z in tile_count.y:
		for x in tile_count.x:
			var start := minimum + Vector2(x, z) * TILE_SIZE
			var stop := start + Vector2.ONE * TILE_SIZE
			stop = Vector2(minf(stop.x, maximum.x), minf(stop.y, maximum.y))
			var center := (start + stop) * 0.5
			var tile: Array[Array] = [[], []]
			rng.seed = 872731 + x * 27127 + z * 35729
			var cell_count := Vector2i(ceili((stop.x - start.x) / STEP),
				ceili((stop.y - start.y) / STEP))
			for j in cell_count.y:
				for i in cell_count.x:
					if instances >= MAX_INSTANCES:
						break
					var at := start + (Vector2(i, j) + Vector2(rng.randf(), rng.randf())) * STEP
					if at.x >= stop.x or at.y >= stop.y:
						continue
					var density := float(cover_rule.sample(coverage, at))
					if density < MIN_COVER:
						continue
					var chance := smoothstep(MIN_COVER, 0.80, density) * 0.92
					if rng.randf() > chance:
						continue
					var height := float(height_at.call(at))
					if not is_finite(height) or height < 0.0 or not OpenMap.walkable(at):
						continue
					var variant := 1 if density < 0.58 and rng.randf() < 0.76 else 0
					var scale_y := rng.randf_range(0.75, 1.18) * lerpf(0.85, 1.05, density)
					var spread := rng.randf_range(0.82, 1.24)
					var facing := Basis(Vector3.UP, rng.randf_range(-PI, PI))
					var shape := facing * Basis.from_scale(Vector3(spread, scale_y, spread))
					var local := Vector3(at.x - center.x, height - 0.005, at.y - center.y)
					tile[variant].append(Transform3D(shape, local))
					placements.append(Vector3(at.x,height - 0.005,at.y))
					instances += 1
			for i in 2:
				if tile[i].is_empty() or batches >= MAX_BATCHES:
					continue
				_make_batch(layer, blades[i], center, tile[i], Vector3i(x, z, i))
				batches += 1
	layer.set_meta(&"instance_count", instances)
	layer.set_meta(&"batch_count", batches)
	layer.set_meta(&"placement_roots", placements)
	return layer

static func _make_batch(parent: Node3D, blade: Mesh, anchor: Vector2, values: Array, id: Vector3i) -> void:
	var buffer := MultiMesh.new()
	buffer.transform_format = MultiMesh.TRANSFORM_3D
	buffer.mesh = blade
	buffer.instance_count = values.size()
	var bounds := AABB(values[0].origin, Vector3.ZERO)
	for i in values.size():
		var transform: Transform3D = values[i]
		buffer.set_instance_transform(i, transform)
		bounds = bounds.expand(transform.origin)
	buffer.custom_aabb = bounds.grow(0.64)
	var tile := MultiMeshInstance3D.new()
	tile.name = "Patch_%d_%d_%d" % [id.x, id.y, id.z]
	tile.multimesh = buffer
	tile.position = Vector3(anchor.x, 0.0, anchor.y)
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Protect tight frustum bounds and shadow stability while the material
	# shortens blades near the viewing limit. Terrain colour stays continuous.
	tile.visibility_range_end = TILE_VIEW_RANGE
	tile.visibility_range_end_margin = 2.0
	parent.add_child(tile)
