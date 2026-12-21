extends Node3D
## Decorative clinker skiff. Root = original boat position; bow faces local −Z.
## Set dock_anchor_local before adding if the pier anchor changes.

@export var dock_anchor_local := Vector3(-0.67, 0.57, -1.39)
@export var include_mooring := true
const Finish = preload("res://gameplay/skiff_finish.gdshader")
const OpenMap = preload("res://gameplay/open_map.gd")
const ROWS: Array[Vector3] = [
	Vector3(0.055, 0.396, -1.26), Vector3(0.22, 0.322, -1.05),
	Vector3(0.405, 0.282, -0.75), Vector3(0.485, 0.268, -0.37),
	Vector3(0.505, 0.263, 0.045), Vector3(0.476, 0.278, 0.47),
	Vector3(0.360, 0.311, 0.91),
]
var _red_dark := _timber("#884439", 1)
var _red := _timber("#ab5441", 1)
var _red_light := _timber("#c76a50", 1)
var _inner := _timber("#a07555", 0)
var _cream := _timber("#e5ba85", 2)
var _deck := _timber("#c18b5d", 0)
var _deck_alt := _timber("#af7951", 0)
var _lining_floor := _timber("#936748", 0)
var _seam := _paint("#694634")
var _metal := _paint("#79858a", 0.49, 0.42)
var _brass := _paint("#b38451", 0.51, 0.23)
var _rope := _paint("#c2a277")

var _berth := Vector3.ZERO
var _pitch_origin := 0.0
var _applied_water_y := INF
var _rest_y := 0.0
var _rest_pitch := 0.0
var _sway := 0.0
var _phase := 0.0
var _rope_segments: Array[MeshInstance3D] = []

func _ready() -> void:
	_berth = position
	_pitch_origin = rotation.x
	_hull()
	_rig_interior()
	_oar(Vector3(-0.24, 0.302, 0.80), Vector3(-0.08, 0.307, -0.73))
	_oar(Vector3(0.18, 0.323, 0.70), Vector3(0.36, 0.313, -0.80))
	_batch_static_parts()
	if include_mooring:
		_build_mooring()
	set_water_surface_y(-0.245)

## Actual sea top in island-local coordinates, including the +0.045 m half-height.
## The berth remains fixed in X/Z. Supports are kept above both water and shore.
func set_water_surface_y(surface_y: float) -> void:
	if not is_node_ready() or is_equal_approx(surface_y, _applied_water_y):
		return
	_applied_water_y = surface_y
	var parent_3d := get_parent_node_3d()
	var world_y := surface_y + (parent_3d.global_position.y if is_instance_valid(parent_3d) else 0.0)
	for material in [_red_dark, _red, _red_light, _inner, _cream, _deck, _deck_alt, _lining_floor]:
		material.set_shader_parameter("water_height_world", world_y)
	# Support hull at the submerged forward keel and the shoreward heel.
	var front_z := -0.82
	var stern_z := 0.72
	var keel_y := -0.096
	var heel_y := 0.019
	var float_berth := surface_y + 0.055
	var bow_world := _berth + Vector3(0, 0, front_z)
	var stern_world := _berth + Vector3(-0.21, 0, stern_z)
	var bow_floor := _bank_y(Vector2(bow_world.x, bow_world.z)) + 0.018 - keel_y
	var stern_floor := _bank_y(Vector2(stern_world.x, stern_world.z)) + 0.018 - heel_y
	var bow_y := maxf(float_berth, bow_floor)
	var stern_y := maxf(float_berth, stern_floor)
	_sway = 1.0 - smoothstep(0.0, 0.08, maxf(bow_floor, stern_floor) - float_berth)
	rotation.z = 0.0
	var drop := clampf((stern_y - bow_y) / (stern_z - front_z), 0.0, 0.42)
	rotation.x = _pitch_origin - asin(drop)
	position.y = lerpf(bow_y, stern_y, -front_z / (stern_z - front_z))
	# Extra checks prevent clipping at the flare and inner side of the transom.
	for row in ROWS:
		for side in [-1, 0, 1]:
			var sample := basis * _at(row, 0.0, float(side))
			var world_xz := Vector2(position.x + sample.x, position.z + sample.z)
			position.y = maxf(position.y, _bank_y(world_xz) - sample.y + 0.009)
	_rest_y = position.y
	_rest_pitch = rotation.x
	_follow_mooring()

func _process(delta: float) -> void:
	if not is_visible_in_tree() or _sway < 0.001:
		return
	_phase = fposmod(_phase + minf(delta, 0.10) * 1.58, TAU * 8.0)
	var roll := sin(_phase * 0.72 + 0.8) * 0.016 * _sway
	var pitch := sin(_phase + 2.0) * 0.010 * _sway
	rotation = Vector3(_rest_pitch + pitch, rotation.y, roll)
	position.y = _rest_y + (0.008 + 0.006 * sin(_phase)) * _sway
	_follow_mooring()


func _bank_y(at: Vector2) -> float:
	return OpenMap.ground_y(at)

## Consolidate hull, ribs, fastening and oar geometry by shared material.
func _batch_static_parts() -> void:
	var batches := {}
	for node in get_children():
		var part := node as MeshInstance3D
		if part == null:
			continue
		for surface_idx in part.mesh.get_surface_count():
			var material := part.get_active_material(surface_idx)
			if not batches.has(material):
				batches[material] = _surface(material)
			var batch: SurfaceTool = batches[material]
			batch.append_from(part.mesh, surface_idx, part.transform)
		remove_child(part)
		part.queue_free()
	for material in batches:
		var batch: SurfaceTool = batches[material]
		_place(batch.commit(), material, Vector3.ZERO)

func _at(row: Vector3, level: float, side: float) -> Vector3:
	var z := row.z
	var lower := 0.012 - 0.108 * exp(-pow((z + 0.67) / 0.56, 2.0))
	lower += 0.096 * smoothstep(0.97, 1.26, -z) + 0.018 * smoothstep(0.45, 0.91, z)
	var beam := row.x * lerpf(0.52, 1.0, pow(level, 0.79))
	return Vector3(beam * side, lerpf(lower, row.y, level), lerpf(z * 0.94, z, level))

func _lining(row: Vector3, level: float, side: float) -> Vector3:
	var floor_y := 0.052 + 0.047 * smoothstep(0.63, 1.26, -row.z)
	var beam := row.x * lerpf(0.51, 0.92, pow(level, 0.79))
	return Vector3(beam * side, lerpf(floor_y, row.y - 0.016, level), lerpf(row.z * 0.929, row.z * 0.987, level))

func _hull() -> void:
	var bands: Array[Material] = [_red_dark, _red, _red_light]
	var levels: Array[float] = [0.0, 0.34, 0.67, 1.0]
	for plank in bands.size():
		var surf := _surface(bands[plank])
		var low := levels[plank]
		var high := levels[plank + 1]
		for i in ROWS.size() - 1:
			var a := ROWS[i]
			var b := ROWS[i + 1]
			_quad(surf, _at(a, low, 1), _at(b, low, 1), _at(b, high, 1), _at(a, high, 1))
			_quad(surf, _at(b, low, -1), _at(a, low, -1), _at(a, high, -1), _at(b, high, -1))
		_finish(surf)

	var interior := _surface(_inner)
	var floor_skin := _surface(_red_dark)
	var cabin_floor := _surface(_lining_floor)
	var lip := _surface(_cream)
	for i in ROWS.size() - 1:
		var a := ROWS[i]
		var b := ROWS[i + 1]
		_quad(interior, _lining(a, 0, 1), _lining(a, 1, 1), _lining(b, 1, 1), _lining(b, 0, 1))
		_quad(interior, _lining(b, 0, -1), _lining(b, 1, -1), _lining(a, 1, -1), _lining(a, 0, -1))
		_quad(cabin_floor, _lining(a, 0, -1), _lining(a, 0, 1), _lining(b, 0, 1), _lining(b, 0, -1))
		_quad(floor_skin, _at(b, 0, -1), _at(b, 0, 1), _at(a, 0, 1), _at(a, 0, -1))
		_quad(lip, _lining(a, 1, 1), _at(a, 1, 1), _at(b, 1, 1), _lining(b, 1, 1))
		_quad(lip, _at(a, 1, -1), _lining(a, 1, -1), _lining(b, 1, -1), _at(b, 1, -1))
		for side: int in [-1, 1]:
			_beam(_at(a, 1, side), _at(b, 1, side), Vector2(0.058, 0.043), _cream)
	_finish(interior)
	_finish(floor_skin)
	_finish(cabin_floor)
	_finish(lip)

	for row_id: int in [0, ROWS.size() - 1]:
		var cap := _surface(_red)
		var inset := _surface(_inner)
		var cap_lip := _surface(_cream)
		var row := ROWS[row_id]
		var a := _at(row, 0, -1)
		var b := _at(row, 1, -1)
		var c := _at(row, 1, 1)
		var d := _at(row, 0, 1)
		var al := _lining(row, 0, -1)
		var bl := _lining(row, 1, -1)
		var cl := _lining(row, 1, 1)
		var dl := _lining(row, 0, 1)
		if row_id == 0:
			_quad(cap, d, c, b, a)
			_quad(inset, al, bl, cl, dl)
			_quad(cap_lip, b, c, cl, bl)
		else:
			_quad(cap, a, b, c, d)
			_quad(inset, dl, cl, bl, al)
			_quad(cap_lip, bl, cl, c, b)
		_finish(cap)
		_finish(inset)
		_finish(cap_lip)
		_beam(b, c, Vector2(0.058, 0.043), _cream)

func _rig_interior() -> void:
	var breast_hook := _surface(_deck)
	var nose_left := Vector3(-0.027, 0.356, -1.226)
	var nose_right := Vector3(0.027, 0.356, -1.226)
	var stern_left := Vector3(-0.211, 0.287, -1.030)
	var stern_right := Vector3(0.211, 0.287, -1.030)
	_quad(breast_hook, nose_left, nose_right, stern_right, stern_left)
	_finish(breast_hook)
	for i in 5:
		var x := (i - 2) * 0.105
		var length := 1.57 - absi(i - 2) * 0.19
		_box(Vector3(x, 0.076, 0.04), Vector3(0.099, 0.026, length), _deck if i % 2 == 0 else _deck_alt)
	for row_idx: int in [2, 3, 5]:
		var row := ROWS[row_idx]
		for side: int in [-1, 1]:
			_beam(_lining(row, 0.04, side * 0.97), _lining(row, 0.94, side * 0.97), Vector2(0.035, 0.043), _cream)
	for seat: Vector2 in [Vector2(0.75, -0.53), Vector2(0.87, 0.16), Vector2(0.74, 0.61)]:
		for plank in 2:
			_box(Vector3(0, 0.201, seat.y + (plank - 0.5) * 0.109), Vector3(seat.x, 0.047, 0.101), _deck if plank == 0 else _cream)
		for side: int in [-1, 1]:
			_disc(Vector3(side * (seat.x * 0.5 - 0.046), 0.228, seat.y - 0.050), 0.012, 0.005, _metal)
	for side: int in [-1, 1]:
		var lock_at := Vector3(side * 0.473, 0.284, -0.025)
		_box(lock_at, Vector3(0.12, 0.024, 0.088), _brass)
		_beam(lock_at + Vector3(-0.028, 0.017, 0), lock_at + Vector3(-0.028, 0.075, 0), Vector2(0.017, 0.020), _metal)
		_beam(lock_at + Vector3(0.028, 0.017, 0), lock_at + Vector3(0.028, 0.075, 0), Vector2(0.017, 0.020), _metal)
	_box(Vector3(0, 0.382, -1.113), Vector3(0.12, 0.025, 0.037), _seam)
	for x: float in [-0.037, 0.037]:
		_box(Vector3(x, 0.405, -1.113), Vector3(0.019, 0.035, 0.019), _brass)
	_box(Vector3(0, 0.424, -1.113), Vector3(0.103, 0.020, 0.019), _brass)

func _oar(handle: Vector3, tip: Vector3) -> void:
	var axis := tip - handle
	var blade_neck := handle + axis * 0.76
	_beam(handle, blade_neck.lerp(tip, 0.18), Vector2(0.033, 0.038), _cream)
	_beam(handle, handle + axis * 0.13, Vector2(0.048, 0.048), _seam)
	var across := axis.normalized().cross(Vector3.UP)
	var surf := _surface(_deck_alt)
	var a := blade_neck - across * 0.020
	var b := blade_neck + across * 0.020
	var c := blade_neck.lerp(tip, 0.86) + across * 0.081
	var d := blade_neck.lerp(tip, 0.86) - across * 0.081
	var e := tip + across * 0.053
	var f := tip - across * 0.053
	# Timber is double-sided. Emit the upper face only; a back copy fights it in the depth buffer.
	_quad(surf, d, c, b, a)
	_quad(surf, f, e, c, d)
	_finish(surf)

func _build_mooring() -> void:
	var shared := BoxMesh.new()
	shared.size = Vector3(0.021, 0.021, 1.0)
	for i in 9:
		_rope_segments.append(_place(shared, _rope, Vector3.ZERO))

func _follow_mooring() -> void:
	if _rope_segments.is_empty():
		return
	var bow := Vector3(0, 0.435, -1.113)
	var anchor := transform.affine_inverse() * (_berth + dock_anchor_local)
	var last := bow
	for i in _rope_segments.size():
		var t := float(i + 1) / _rope_segments.size()
		var next := bow.lerp(anchor, t) - basis.inverse() * Vector3.UP * sin(PI * t) * 0.104
		var segment := _rope_segments[i]
		var d := next - last
		var z := d.normalized()
		var x := Vector3.UP.cross(z).normalized()
		if x.length_squared() < 0.01:
			x = Vector3.RIGHT
		segment.basis = Basis(x, z.cross(x), d)
		segment.position = (last + next) * 0.5
		last = next

func _timber(pigment: String, kind: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = Finish
	material.set_shader_parameter("pigment", Color(pigment))
	material.set_shader_parameter("finish_kind", kind)
	return material

func _paint(color: String, roughness := 0.85, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color)
	material.roughness = roughness
	material.metallic = metallic
	return material

func _surface(material: Material) -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	return surface

func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for point in [a, b, c, a, c, d]:
		surface.add_vertex(point)

func _finish(surface: SurfaceTool) -> void:
	surface.generate_normals()
	# PrimitiveMesh parts supply indices; give hand-built faces indices too, or
	# append_from leaves their vertices unreferenced when timber batches are merged.
	surface.index()
	_place(surface.commit(), null, Vector3.ZERO)

func _beam(from: Vector3, to: Vector3, cross_section: Vector2, material: Material) -> void:
	var d := to - from
	var cube := BoxMesh.new()
	cube.size = Vector3(cross_section.x, cross_section.y, d.length())
	var beam := _place(cube, material, (from + to) * 0.5)
	var z := d.normalized()
	var x := Vector3.UP.cross(z).normalized()
	if x.length_squared() < 0.01:
		x = Vector3.RIGHT
	beam.basis = Basis(x, z.cross(x), z)

func _box(at: Vector3, dimensions: Vector3, material: Material) -> void:
	var cube := BoxMesh.new()
	cube.size = dimensions
	_place(cube, material, at)

func _disc(at: Vector3, radius: float, height: float, material: Material) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 8
	cylinder.rings = 0
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	_place(cylinder, material, at)

func _place(mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	if material != null:
		instance.material_override = material
	add_child(instance)
	instance.position = at
	return instance
