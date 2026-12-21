extends Node3D
## Cosmetic Scientist kit. Origin at countertop, front +Z, bounds ~0.32 × 0.21 × 0.19 m.
## The host places the stand; no labels, interactive surfaces, lights or collision.

var _active := false

func _ready() -> void:
	var navy := _finish(Color("#26434b"), 0.69)
	var cream := _finish(Color("#ebd4a3"), 0.62)
	var teal := _finish(Color("#4b8a87"), 0.54)
	var solution := _finish(Color("#69bcb4"), 0.34)
	var glass := _finish(Color(0.70, 0.93, 0.87, 0.24), 0.22)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_box(Vector3(0.31, 0.019, 0.165), Vector3(0, 0.0095, 0), navy)
	_box(Vector3(0.278, 0.008, 0.135), Vector3(0, 0.022, 0), teal)
	_box(Vector3(0.075, 0.003, 0.012), Vector3(-0.09, 0.027, 0.030), cream)
	var x := -0.084
	_cylinder(Vector3(x, 0.034, 0.012), 0.047, 0.046, 0.017, cream)
	_cylinder(Vector3(x, 0.048, 0.012), 0.035, 0.036, 0.011, navy)
	var top := 0.183
	var bottom := 0.050
	var tube := _open_tube(0.031, bottom, top)
	tube.material_override = glass
	tube.position += Vector3(x, 0, 0.012)
	_cylinder(Vector3(x, 0.079, 0.012), 0.025, 0.025, 0.048, solution)
	_cylinder(Vector3(x, 0.104, 0.012), 0.024, 0.025, 0.004, _finish(Color("#b2e2cf"), 0.39))
	_ring(Vector3(x, top, 0.012), 0.029, 0.037, cream)
	for i in 6:
		var tick_length := 0.024 if i % 2 == 0 else 0.014
		_box(Vector3(tick_length, 0.0032, 0.004), Vector3(x + 0.021 - tick_length * 0.5, 0.069 + 0.017 * i, 0.044), navy)
	# Offset pipette, clipped into a soft teal holder rather than sticking into reach.
	_box(Vector3(0.070, 0.033, 0.062), Vector3(0.072, 0.042, -0.010), teal)
	_box(Vector3(0.061, 0.012, 0.040), Vector3(0.072, 0.061, -0.009), cream)
	var tip := Vector3(0.017, 0.033, 0.041)
	var shaft := Vector3(0.100, 0.123, 0.007)
	var handle := Vector3(0.130, 0.154, -0.004)
	_rod(tip, shaft, 0.010, 0.003, glass)
	_rod(shaft, handle, 0.017, 0.016, teal)
	_rod(handle, handle + Vector3(0.010, 0.011, -0.003), 0.012, 0.014, cream)
	visible = _active

func set_active(on: bool) -> void:
	_active = on
	visible = on

func _finish(color: Color, roughness: float) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	finish.roughness = roughness
	return finish

func _draw_mesh(mesh: Mesh, position_at: Vector3, finish: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = finish
	part.position = position_at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part

func _box(size: Vector3, pos: Vector3, finish: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_draw_mesh(mesh, pos, finish)

func _cylinder(pos: Vector3, top: float, base: float, height: float, finish: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = base
	mesh.height = height
	mesh.radial_segments = 24
	mesh.rings = 0
	return _draw_mesh(mesh, pos, finish)

func _open_tube(radius: float, bottom: float, top: float) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = top - bottom
	mesh.cap_top = false
	mesh.cap_bottom = false
	mesh.radial_segments = 28
	mesh.rings = 0
	return _draw_mesh(mesh, Vector3(0, (bottom + top) * 0.5, 0), null)

func _ring(pos: Vector3, inner: float, outer: float, finish: Material) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 28
	mesh.ring_segments = 8
	_draw_mesh(mesh, pos, finish)

func _rod(a: Vector3, b: Vector3, top: float, base: float, finish: Material) -> void:
	var direction := b - a
	var part := _cylinder((a + b) * 0.5, top, base, direction.length(), finish)
	part.quaternion = Quaternion(Vector3.UP, direction.normalized())
