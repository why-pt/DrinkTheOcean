extends Node3D
## Trade backdrop and peripheral wayfinding. All geometry is non-colliding.

const PathCairn = preload("res://gameplay/coast_path_art.gd")
const FarIslands = preload("res://gameplay/coast_far_islands.gd")

var _far_islands := FarIslands.new()

func set_far_day_grade(daylight: float, haze: Color) -> void:
	_far_islands.set_day_grade(daylight,haze)

func _ready() -> void:
	add_child(_far_islands)

	var rock := _material("#998a73")
	var pale_rock := _material("#b1a38b")
	for side: int in [-1, 1]:
		var nook := Vector3(4.48 * side, 0, 2.55)
		_islet(nook + Vector3(0.055, -0.06, 0.035), Vector3(0.36, 0.42, 0.25), 3.6 * side, rock)
		_islet(nook + Vector3(-0.25 * side, -0.045, -0.08), Vector3(0.20, 0.21, 0.17), side, pale_rock)
	add_child(PathCairn.new())

func _islet(at: Vector3, size: Vector3, phase: float, surface: Material) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_smooth_group(-1)
	var bases := PackedVector3Array()
	var shoulders := PackedVector3Array()
	for i in 9:
		var theta := TAU * float(i) / 9.0
		var wiggle := 0.84 + 0.13 * sin(float(i) * 2.43 + phase)
		bases.append(Vector3(cos(theta) * size.x * wiggle, -0.11, sin(theta) * size.z * wiggle))
		shoulders.append(Vector3(cos(theta + 0.22) * size.x * 0.61 * wiggle,
			size.y * (0.25 + 0.21 * sin(float(i) * 2.3 + phase)), sin(theta + 0.22) * size.z * 0.64 * wiggle))
	var apex := Vector3(size.x * sin(phase) * 0.24, size.y, size.z * -0.12)
	for i in 9:
		var j := (i + 1) % 9
		_tri(mesh, bases[i], bases[j], shoulders[i])
		_tri(mesh, bases[j], shoulders[j], shoulders[i])
		_tri(mesh, shoulders[i], shoulders[j], apex)
	_finish(mesh, surface, at)

func _tri(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	mesh.add_vertex(a)
	mesh.add_vertex(b)
	mesh.add_vertex(c)

func _finish(tool: SurfaceTool, surface: Material, at: Vector3) -> void:
	tool.generate_normals()
	_instance(tool.commit(), surface, at)

func _instance(mesh: Mesh, surface: Material, at: Vector3) -> MeshInstance3D:
	var display := MeshInstance3D.new()
	display.mesh = mesh
	display.material_override = surface
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	display.position = at
	add_child(display)
	return display

func _material(hex_color: String, backdrop := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(hex_color)
	mat.roughness = 0.89
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if backdrop:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat
