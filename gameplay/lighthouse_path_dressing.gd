extends Node3D
## A small dry lookout at the actual western path end.

const Base = preload("res://gameplay/trade_base_layout.gd")
const Map = preload("res://gameplay/open_map.gd")
var _plank := _mat("#a7794f")
var _paint := _mat("#608f89")
var _iron := _mat("#715e55")

func _ready() -> void:
	var bench := Node3D.new()
	add_child(bench)
	var site := Base.LOOKOUT_BENCH
	bench.position = Vector3(site.x, Map.ground_y(site)+.01, site.y)
	# Local +Z points toward the beacon. Backrest is on the other side.
	var toward := Map.LIGHTHOUSE-site
	bench.rotation.y = atan2(toward.x,toward.y)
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
