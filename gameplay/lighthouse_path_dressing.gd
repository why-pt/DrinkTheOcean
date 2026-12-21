extends Node3D
## Peripheral lookout, not a path to the off-map lighthouse. Decoration only.

var _sandstone := _mat("#bb9b73")
var _stone_high := _mat("#d7b78a")
var _plank := _mat("#a7794f")
var _paint := _mat("#608f89")
var _iron := _mat("#715e55")

func _ready() -> void:
	# Swing left behind the tank rather than across the intake or sales lanes.
	_sett(Vector3(-1.68, 0.006, 1.15), Vector2(0.24, 0.16), -0.07, _sandstone)
	_sett(Vector3(-2.22, 0.008, 1.35), Vector2(0.24, 0.17), 0.18, _stone_high)
	_sett(Vector3(-2.70, 0.006, 1.68), Vector2(0.23, 0.16), -0.16, _sandstone)
	_sett(Vector3(-3.12, 0.008, 1.93), Vector2(0.23, 0.16), 0.25, _stone_high)

	var bench := Node3D.new()
	add_child(bench)
	bench.position = Vector3(-3.60, 0.01, 2.34)
	# Local +Z points toward the beacon. Backrest is on the other side.
	bench.rotation.y = -2.52
	for z: float in [-0.12, 0.0, 0.12]:
		_box(bench, Vector3(0, 0.306, z), Vector3(0.83, 0.05, 0.102), _plank)
	for x: float in [-0.29, 0.29]:
		for z: float in [-0.095, 0.102]:
			_box(bench, Vector3(x, 0.157, z), Vector3(0.067, 0.315, 0.068), _iron)
		_box(bench, Vector3(x, 0.435, -0.143), Vector3(0.054, 0.28, 0.055), _iron).rotation.x = 0.11
	_box(bench, Vector3(0, 0.496, -0.160), Vector3(0.83, 0.13, 0.048), _paint)
	var label := preload("res://gameplay/boardwalk_print/printed_sign.gd").new()
	label.text = "ВИД НА МАЯК"
	label.font_size = 34
	label.pixel_size = 0.00155
	label.position = Vector3(0, 0.507, -0.187)
	label.rotation.y = PI
	label.outline_size = 0
	label.modulate = Color("#ffefd1")
	bench.add_child(label)

func _sett(at: Vector3, radius: Vector2, yaw: float, surface: Material) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_smooth_group(-1)
	var top := PackedVector3Array()
	var base := PackedVector3Array()
	for i in 7:
		var angle := TAU * float(i) / 7.0 + yaw
		var variation := 0.85 + 0.12 * sin(float(i) * 2.71 + yaw * 9.0)
		var edge := Vector3(radius.x * cos(angle), 0.0, radius.y * sin(angle)) * variation
		base.append(edge - Vector3.UP * 0.013)
		top.append(edge * 0.89 + Vector3.UP * (0.023 + sin(float(i) * 4.1) * 0.003))
	for i in 7:
		var j := (i + 1) % 7
		for p: Vector3 in [Vector3.UP * 0.025, top[i], top[j], base[i], base[j], top[i], top[i], base[j], top[j]]:
			mesh.add_vertex(p)
	mesh.generate_normals()
	_display(self, at, mesh.commit(), surface)

func _box(parent: Node3D, at: Vector3, dimensions: Vector3, surface: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	return _display(parent, at, mesh, surface)

func _display(parent: Node3D, at: Vector3, mesh: Mesh, surface: Material) -> MeshInstance3D:
	var display := MeshInstance3D.new()
	display.mesh = mesh
	display.material_override = surface
	display.position = at
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(display)
	return display

func _mat(hex_color: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(hex_color)
	mat.roughness = 0.89
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat
