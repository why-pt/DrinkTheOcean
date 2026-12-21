extends Node3D
## Beach wayfinding. All marks sit on the sand or outside the main walking lanes.

var _sand := _material("#d7b783")
var _shell := _material("#ead6ad")
var _rose := _material("#ce9e81")
var _wood := _material("#a07a54")
var _blue := _material("#527f85")
var _rope := _material("#cdb388")

func _ready() -> void:
	# Small worn patches imply traffic, not a fully paved route.
	for i in 6:
		var phase := float(i)
		var center := Vector3(sin(phase * 0.94) * 0.12, 0.012, 0.49 + phase * 0.225)
		_sand_mark(center, Vector2(0.19 + 0.027 * cos(phase), 0.079), phase * 0.77)
	# Two short lateral accents, kept away from the pier and the queue lane.
	for side: int in [-1, 1]:
		for i in 3:
			_sand_mark(Vector3(side * (0.50 + i * 0.27), 0.012, 0.78 - i * 0.19),
				Vector2(0.082, 0.043), side * (0.55 + i * 0.21))

	# A restrained nautical detail near the right rear, never a barrier.
	var a := Vector3(3.88, 0.19, 2.98)
	var b := Vector3(4.56, 0.19, 2.98)
	for endpoint: Vector3 in [a, b]:
		_box(endpoint - Vector3.UP * 0.066, Vector3(0.072, 0.28, 0.072), _wood)
		_box(endpoint + Vector3.UP * 0.036, Vector3(0.075, 0.029, 0.075), _blue)
	var last := a
	for i in range(1, 7):
		var u := float(i) / 6.0
		var next := a.lerp(b, u) - Vector3.UP * sin(u * PI) * 0.070
		var span := next - last
		var segment := _box((last + next) * 0.5, Vector3(0.019, 0.019, span.length() + 0.006), _rope)
		segment.basis = Basis.looking_at(span.normalized(), Vector3.UP)
		last = next

	_marker(Vector3(0.65, 0.0, 1.62))
	_shells(Vector3(0.87, 0.0, 1.54))
	_shells(Vector3(3.71, 0.0, 2.72))

func _sand_mark(at: Vector3, radius: Vector2, phase: float) -> void:
	var geometry := SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var a := TAU * float(i) / 9.0
		var b := TAU * float(i + 1) / 9.0
		for p: Vector3 in [Vector3.ZERO, _edge(a, radius, phase), _edge(b, radius, phase)]:
			geometry.add_vertex(p)
	geometry.generate_normals()
	_display(geometry.commit(), at, _sand)

func _edge(a: float, radius: Vector2, phase: float) -> Vector3:
	var wobble := 0.80 + 0.19 * cos(a * 3.0 + phase)
	return Vector3(cos(a) * radius.x * wobble, 0, sin(a) * radius.y * wobble).rotated(Vector3.UP, phase * 0.35)

func _marker(at: Vector3) -> void:
	# Small direction marker, pictogram only: gold trail leads straight back.
	_box(at + Vector3.UP * 0.11, Vector3(0.059, 0.22, 0.054), _wood)
	_box(at + Vector3.UP * 0.23, Vector3(0.18, 0.093, 0.050), _blue)
	var mark := preload("res://gameplay/boardwalk_print/printed_sign.gd").new()
	mark.text = "↑"
	mark.font_size = 30
	mark.pixel_size = 0.0025
	mark.outline_size = 0
	mark.modulate = Color("#fff1cc")
	mark.position = at + Vector3(0.0, 0.235, -0.027)
	mark.rotation.y = PI
	add_child(mark)

func _shells(at: Vector3) -> void:
	var shell := SphereMesh.new()
	shell.radial_segments = 7
	shell.rings = 4
	for i in 3:
		var offset := Vector3(i * 0.10, 0.027, sin(float(i) * 2.6) * 0.10)
		var node := _display(shell, at + offset, _shell if i != 1 else _rose)
		node.scale = Vector3(0.062 + i * 0.011, 0.052, 0.091)
		node.rotation.y = i * 0.8

func _box(at: Vector3, dimensions: Vector3, surface: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	return _display(mesh, at, surface)

func _display(mesh: Mesh, at: Vector3, surface: Material) -> MeshInstance3D:
	var display := MeshInstance3D.new()
	display.mesh = mesh
	display.material_override = surface
	display.position = at
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(display)
	return display

func _material(hex_color: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(hex_color)
	mat.roughness = 0.93
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat
