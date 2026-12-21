extends Node3D
## Grounded sea-grape-like shrub and low coastal-leaf pockets. Decorative only.

const POSITIONS: Array[Vector3] = [
	Vector3(-4.60, 0.97, 0.49), Vector3(-4.34, -0.54, 0.73),
	Vector3(-4.69, -1.60, 0.77), Vector3(-3.30, 2.81, 0.78),
	Vector3(-4.22, 2.40, 0.69), Vector3(-4.62, 2.75, 0.51),
	Vector3(4.21, 2.38, 0.72), Vector3(4.66, 2.71, 0.58),
	Vector3(5.03, 1.98, 0.82), Vector3(5.17, 0.83, 0.76),
	Vector3(4.89, -1.42, 0.88), Vector3(-1.51, 2.98, 0.61),
]
const OpenMap = preload("res://gameplay/open_map.gd")
## Uneven pockets tracing the inland fork and sheltered cove transition.
const COVER_CANDIDATES: Array[Vector2] = [
	Vector2(1.02, 4.29), Vector2(3.43, 4.02), Vector2(3.25, 5.57),
	Vector2(0.92, 5.30), Vector2(2.79, 6.28), Vector2(-0.02, 6.60),
	Vector2(1.77, 7.30), Vector2(-0.78, 7.74), Vector2(1.42, 8.28),
	Vector2(-1.37, 8.72), Vector2(0.91, 9.40), Vector2(-1.24, 9.81),
	Vector2(4.37, 5.77), Vector2(5.42, 3.78), Vector2(6.43, 5.51),
	Vector2(8.15, 5.36), Vector2(9.25, 4.67), Vector2(10.24, 2.43),
	Vector2(-6.0, 3.58), Vector2(-7.52, 1.23), Vector2(-8.66, 2.52),
	Vector2(-0.72, 5.63), Vector2(-1.35, 6.76), Vector2(3.77, 6.63),
	Vector2(2.96, 7.88), Vector2(-2.32, 8.64), Vector2(0.55, 10.48),
	Vector2(2.72, 9.78),
]
const TRAIL_BUFFER := 0.21
const DUNE_DARK := Color("#586850")
const DUNE_LIGHT := Color("#8d9560")
var _trail_edges := PackedVector2Array()
var _cover_sites := PackedVector2Array()
const LEAF_FINISH = preload("res://gameplay/coast_leaf_finish.gdshader")
const VEGETATION_DETAIL = preload("res://gameplay/surface_microdetail.png")
const OLIVE_DARK := Color("#3d5e43")
const OLIVE_MID := Color("#5d793f")
const NEW_GROWTH := Color("#7d8950")
const PETIOLE := Color("#77754c")
const BRANCH := Color("#73543d")

func _ready() -> void:
	var foliage := _new_batch()
	var woody := _new_batch()
	for i in POSITIONS.size():
		var p := POSITIONS[i]
		var at := Vector2(p.x, p.y)
		_cluster(foliage, woody, _ground(at) - Vector3.UP * 0.018, p.z, 42 + i * 13)
	_cache_visible_trail()
	_add_transition_cover(foliage)
	_finish(woody, &"Shrub_Branches", 0.92, false)
	_finish(foliage, &"Folded_Coastal_Leaves", 0.77, true)

func _ground(at: Vector2) -> Vector3:
	return Vector3(at.x, OpenMap.ground_y(at), at.y)

## Use the built ribbon's indexed triangles rather than approximating the
## curved route with separate hard-coded center lines. No changes to the trail.
func _cache_visible_trail() -> void:
	_trail_edges.clear()
	for sibling in get_parent().get_children():
		var script := sibling.get_script() as Script
		if script == null or not script.resource_path.ends_with("/open_trails.gd"):
			continue
		for child in sibling.get_children():
			var mesh_node := child as MeshInstance3D
			if mesh_node == null or mesh_node.mesh == null:
				continue
			for surface in mesh_node.mesh.get_surface_count():
				var arrays := mesh_node.mesh.surface_get_arrays(surface)
				var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				for index in indices:
					var v: Vector3 = (sibling as Node3D).transform * (mesh_node.transform * points[index])
					_trail_edges.append(Vector2(v.x, v.z))

func _outside_trail(at: Vector2, radius: float) -> bool:
	var gap_sq := radius * radius
	for j in range(0, _trail_edges.size(), 3):
		var a := _trail_edges[j]
		var b := _trail_edges[j + 1]
		var c := _trail_edges[j + 2]
		var low := a.min(b).min(c) - Vector2.ONE * radius
		var high := a.max(b).max(c) + Vector2.ONE * radius
		if at.x < low.x or at.y < low.y or at.x > high.x or at.y > high.y:
			continue
		var cross_a := (b - a).cross(at - a)
		var cross_b := (c - b).cross(at - b)
		var cross_c := (a - c).cross(at - c)
		if (minf(cross_a, minf(cross_b, cross_c)) >= 0.0
				or maxf(cross_a, maxf(cross_b, cross_c)) <= 0.0):
			return false
		if at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at, a, b)) < gap_sq:
			return false
		if at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at, b, c)) < gap_sq:
			return false
		if at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at, c, a)) < gap_sq:
			return false
	return true

func _add_transition_cover(batch: SurfaceTool) -> void:
	_cover_sites.clear()
	# Without the real trail available, keep the old shrub ring and do not guess.
	if _trail_edges.is_empty():
		return
	for i in COVER_CANDIDATES.size():
		var anchor := COVER_CANDIDATES[i]
		var seed := 527 + i * 31
		var count := 4 + seed % 4
		for j in count:
			var a := _random(seed, j, 1) * TAU
			var radius := sqrt(_random(seed, j, 2)) * (0.25 + 0.04 * (i % 3))
			var at := anchor + Vector2(cos(a), sin(a)) * radius
			if OpenMap.coast_distance(at) > -0.65 or not _outside_trail(at, TRAIL_BUFFER + 0.15):
				continue
			_cover_sites.append(at)
			_tuft(batch, at, seed + j * 7, OpenMap.ground_y(at) > 0.24)

func _tuft(batch: SurfaceTool, at: Vector2, seed: int, upland: bool) -> void:
	var grass_root := _ground(at) - Vector3.UP * 0.014
	var count := 5 + seed % 4
	var form := lerpf(0.70, 1.12, _random(seed, 0, 18))
	for j in count:
		var theta := 0.72 + j * 2.399 + _random(seed, j, 8) * 0.62
		var forward := Vector3(cos(theta),0,sin(theta))
		var across := forward.cross(Vector3.UP).normalized()
		var height := lerpf(0.081, 0.229 if upland else 0.167, _random(seed,j,12)) * form
		var reach := lerpf(0.032, 0.116, _random(seed,j,16))
		var width := lerpf(0.009, 0.020, _random(seed,j,19))
		var base := grass_root + forward * (_random(seed,j,24) * 0.028)
		var prev := PackedVector3Array([base - across * width * 0.32, base, base + across * width * 0.32])
		var prev_color := DUNE_DARK.darkened(0.15)
		var tip_color := DUNE_LIGHT.lerp(NEW_GROWTH, _random(seed, j, 34) * 0.57)
		for k in range(1,6):
			var t := float(k) / 5.0
			var flex := t * t * reach
			var color := DUNE_DARK.lerp(tip_color, 0.64 * t + 0.17 * _random(seed,j,37))
			var bend := base + forward * flex + Vector3.UP * height * sin(t * PI * 0.55)
			var spread := width * (1.0 - t) * (0.43 + sin(t * PI) * 0.46)
			var cross := PackedVector3Array([bend - across * spread, bend + Vector3.UP * spread * 0.18, bend + across * spread])
			for side in 2:
				var u0 := float(side) * 0.5
				var u1 := u0 + 0.5
				var t0 := t - 0.20
				_tri(batch, prev[side], prev[side+1], cross[side+1], prev_color, prev_color, color,
					Vector2(u0,t0), Vector2(u1,t0), Vector2(u1,t), 2)
				if k < 5:
					_tri(batch, prev[side], cross[side+1], cross[side], prev_color, color, color, Vector2(u0,t0), Vector2(u1,t), Vector2(u0,t), 2)
			prev = cross
			prev_color = color

func _new_batch() -> SurfaceTool:
	var batch := SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	return batch

func _cluster(foliage: SurfaceTool, woody: SurfaceTool, ground: Vector3, scale: float, seed: int) -> void:
	var fuller := scale >= 0.72
	var stems := 4 + seed % 2 + (2 if fuller else 0)
	var rotation := float(seed % 19) * 0.37
	var root := ground + Vector3.UP * 0.024 * scale
	for i in stems:
		var azimuth := rotation + i * 2.35 + _random(seed, i, 1) * 0.48
		var forward := Vector3(cos(azimuth), 0.0, sin(azimuth))
		var lean := (0.13 + _random(seed, i, 2) * 0.10) * scale
		var height := (0.22 + _random(seed, i, 3) * 0.14) * scale
		var middle := root + forward * lean * 0.40 + Vector3.UP * height * 0.54
		var top := root + forward * lean + Vector3.UP * height
		_wood(woody, root, middle, scale * 0.012, scale * 0.008, BRANCH)
		_wood(woody, middle, top, scale * 0.008, scale * 0.003, PETIOLE)
		for j in 4:
			var progress := (0.36 if fuller else 0.44) + j * 0.177
			var knot := (root.lerp(middle, progress / 0.44) if progress < 0.44
				else middle.lerp(top, (progress - 0.44) / 0.56))
			var side := 1.0 if (j + i) % 2 == 0 else -1.0
			var leaf_dir := forward.rotated(Vector3.UP, side * (0.48 + 0.48 * _random(seed, i, j + 4)))
			var petiole_tip := knot + leaf_dir * (0.026 + 0.012 * _random(seed, j, i + 19)) * scale
			petiole_tip.y += scale * (0.006 + 0.012 * _random(seed, j, i + 21))
			_wood(woody, knot, petiole_tip, scale * 0.0034, scale * 0.0021, PETIOLE)
			var leaf_length := scale * (0.107 + 0.054 * _random(seed, i, j + 27)) * (1.0 - j * 0.052)
			leaf_length *= 1.10 if fuller else 1.0
			var leaf_width := leaf_length * (0.67 + 0.17 * _random(seed, i, j + 36))
			var angle_up := (0.05 + 0.52 * _random(seed, i, j + 48)) * (1.0 if j >= 2 else -0.30)
			var cant := side * lerpf(0.06, 0.30, _random(seed, i, j + 57))
			var leaf_color := OLIVE_DARK.lerp(OLIVE_MID, _random(seed, i, j + 62) * 0.76 + 0.24)
			if j == 3:
				leaf_color = leaf_color.lerp(NEW_GROWTH, 0.16 + 0.36 * _random(seed, i, j + 70))
			_leaf(foliage, petiole_tip, leaf_dir, leaf_length, leaf_width, angle_up, cant, leaf_color)

func _leaf(batch: SurfaceTool, base: Vector3, heading: Vector3, length: float, width: float, pitch: float, cant: float, color: Color) -> void:
	var across := heading.cross(Vector3.UP).normalized()
	var left_old := base
	var right_old := base
	var crest_old := base
	var base_color_old := color.darkened(0.13)
	var edge_old := color.darkened(0.24)
	for i in range(1, 8):
		var t := float(i) / 7.0
		var belly := pow(maxf(0.0, sin(PI * (t * 0.94 + t * t * 0.06))), 0.66)
		var radius := width * 0.5 * belly
		var rise := pitch * t + sin(t * PI) * 0.18 - pow(t, 3.0) * 0.14
		var center := base + heading * length * t + Vector3.UP * length * rise
		var ridge := center + Vector3.UP * radius * 0.18
		var left := center - across * radius + Vector3.UP * radius * (-0.19 - cant)
		var right := center + across * radius + Vector3.UP * radius * (-0.19 + cant)
		var base_color := color.lightened(0.07 * sin(t * PI)).darkened(t * t * 0.04)
		var edge := color.darkened(0.17 + 0.06 * t)
		var t0 := float(i-1) / 7.0
		if i > 1:
			_tri(batch, left_old, crest_old, ridge, edge_old, base_color_old, base_color, Vector2(0,t0), Vector2(0.5,t0), Vector2(0.5,t), 1)
			_tri(batch, crest_old, right_old, right, base_color_old, edge_old, edge, Vector2(0.5,t0), Vector2(1,t0), Vector2(1,t), 1)
		if i < 7:
			_tri(batch, left_old, ridge, left, edge_old, base_color, edge, Vector2(0,t0), Vector2(0.5,t), Vector2(0,t), 1)
			_tri(batch, crest_old, right, ridge, base_color_old, edge, base_color, Vector2(0.5,t0), Vector2(1,t), Vector2(0.5,t), 1)
		left_old = left
		right_old = right
		crest_old = ridge
		base_color_old = base_color
		edge_old = edge

func _wood(batch: SurfaceTool, start: Vector3, end: Vector3, start_radius: float, end_radius: float, color: Color) -> void:
	var up := (end - start).normalized()
	var side := up.cross(Vector3.FORWARD).normalized()
	var front := up.cross(side).normalized()
	for i in 5:
		var a := i * TAU / 5.0
		var b := (i + 1) * TAU / 5.0
		var x := cos(a) * side + sin(a) * front
		var y := cos(b) * side + sin(b) * front
		var tint := color.darkened(0.04 * i)
		_tri(batch, start + start_radius * x, end + end_radius * x, start + start_radius * y, tint, color, tint)
		_tri(batch, start + start_radius * y, end + end_radius * x, end + end_radius * y, tint, color, color)

func _tri(batch: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color,
		ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO, leaf_kind := 0) -> void:
	batch.set_uv2(Vector2(0, leaf_kind))
	batch.set_uv(ua)
	batch.set_color(ca)
	batch.add_vertex(a)
	batch.set_uv(ub)
	batch.set_color(cb)
	batch.add_vertex(b)
	batch.set_uv(uc)
	batch.set_color(cc)
	batch.add_vertex(c)

func _finish(batch: SurfaceTool, title: StringName, roughness: float, two_sided: bool) -> void:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = roughness
	material.cull_mode = BaseMaterial3D.CULL_DISABLED if two_sided else BaseMaterial3D.CULL_BACK
	if two_sided:
		var leaf_material := ShaderMaterial.new()
		leaf_material.shader = LEAF_FINISH
		leaf_material.set_shader_parameter("microdetail", VEGETATION_DETAIL)
		batch.set_material(leaf_material)
	else:
		batch.set_material(material)
	batch.generate_normals()
	var item := MeshInstance3D.new()
	item.name = title
	item.mesh = batch.commit()
	item.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if two_sided
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	add_child(item)

func _random(seed: int, a: int, b: int) -> float:
	var v := sin(float(seed * 19 + a * 113 + b * 47) * 12.9898) * 43758.5453
	return v - floorf(v)
