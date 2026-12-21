extends Node3D
## Real ocean target and optional authoritative, preformatted measurement.
## Decoration only: no collider, arithmetic, input, or progress state.

var _measurement: Label3D
var _measurement_text := ""

func _ready() -> void:
	position = Vector3(-1.64, 0.0, -2.80)
	var navy := _material("#224452")
	var cream := _material("#f1dfb6")
	var teal := _material("#3a8b8b")
	var brown := _material("#865539")
	for x: float in [-0.45, 0.45]:
		_box(Vector3(x, 0.46, 0.011), Vector3(0.068, 0.91, 0.075), brown)
		_box(Vector3(x, 0.028, 0.011), Vector3(0.18, 0.056, 0.15), navy)
	_box(Vector3(0, 0.875, 0), Vector3(1.23, 0.53, 0.071), cream)
	_box(Vector3(0, 0.875, 0.037), Vector3(1.17, 0.471, 0.022), navy)
	_box(Vector3(0, 0.866, 0.050), Vector3(1.06, 0.007, 0.007), teal)
	var emblem := Vector3(-0.485, 0.985, 0.052)
	_badge(emblem, 0.058, brown)
	_badge(emblem + Vector3(0.0, 0.011, 0.007), 0.045, cream)
	_badge(emblem + Vector3(0.0, 0.015, 0.014), 0.029, teal)
	_label("ЗАДАЧА: ВЫПИТЬ ОКЕАН", Vector3(0.065, 0.992, 0.067), 40, 0.00176, Color("#fff1cc"))
	_label("≈1 335 000 000 км³", Vector3(0, 0.793, 0.067), 50, 0.00205, Color("#c4f4eb"))
	_measurement = _label("", Vector3(0, 0.689, 0.067), 31, 0.00158, Color("#ffe4a8"))
	_refresh_measurement()

func update_measurement_label(text: String) -> void:
	_measurement_text = text
	if is_instance_valid(_measurement):
		_refresh_measurement()

func _refresh_measurement() -> void:
	_measurement.text = _measurement_text
	_measurement.visible = not _measurement_text.is_empty()
	if _measurement.visible:
		var font_used := _measurement.font if _measurement.font != null else ThemeDB.fallback_font
		var width := font_used.get_string_size(_measurement_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 31).x
		_measurement.pixel_size = minf(0.00158, 1.08 / maxf(width, 1.0))

func _label(words: String, at: Vector3, size: int, pixels: float, ink: Color) -> Label3D:
	var label := preload("res://gameplay/boardwalk_print/printed_sign.gd").new()
	label.text = words
	label.font_size = size
	label.pixel_size = pixels
	label.modulate = ink
	label.outline_size = 0
	label.position = at
	add_child(label)
	return label

func _badge(at: Vector3, radius: float, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.01
	mesh.radial_segments = 12
	mesh.rings = 0
	_instance(mesh, at, material).rotation.x = PI * 0.5

func _box(at: Vector3, sides: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = sides
	_instance(mesh, at, material)

func _instance(mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func _material(hex_color: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(hex_color)
	mat.roughness = 0.82
	return mat
