extends Node3D
## Cosmetic workstation props attached to TradeIsland; interaction stays on Session.
const Balance = preload("res://economy/balance.gd")

func _ready() -> void:
	position = Vector3(Balance.SHOP.x, 0.0, Balance.SHOP.y + 0.75)
	var ink := _mat("#253e49")
	var teal := _mat("#356c70")
	var amber := _mat("#da9b3b", 0.54)
	var ivory := _mat("#f7d999", 0.59)
	var timber := _mat("#805735")
	var peg := _mat("#ad7d55")
	var steel := _mat("#a8b8b2", 0.38, 0.27)
	var red := _mat("#b8613d")
	var sepia := _mat("#543d32")
	# The interact point is on -Z, so put the main sign on that side.
	_box(Vector3(1.11, 0.26, 0.043), Vector3(0, 1.905, -0.624), amber)
	_box(Vector3(1.06, 0.216, 0.015), Vector3(0, 1.905, -0.651), ink)
	_box(Vector3(0.84, 0.009, 0.009), Vector3(0, 1.829, -0.662), teal)
	_label("МАСТЕРСКАЯ", Vector3(0, 1.914, -0.667), 0.0030, 36)
	for x in [-0.495, 0.495]:
		_disc(Vector3(x, 1.908, -0.662), 0.012, 0.009, ivory, true)
		_box(Vector3(0.043, 0.19, 0.07), Vector3(x, 1.843, -0.560), ink)
	# Mounted on the back of the worktop, not across the approach to it.
	_box(Vector3(0.86, 0.53, 0.054), Vector3(-0.104, 1.128, 0.296), timber)
	_box(Vector3(0.81, 0.47, 0.021), Vector3(-0.104, 1.128, 0.260), peg)
	_peg_holes(sepia)
	# Wrench, hammer and screwdriver grouped with asymmetric spacing.
	_bar(Vector3(-0.39, 0.965, 0.222), Vector3(-0.32, 1.25, 0.222), 0.043, 0.036, steel)
	_bar(Vector3(-0.32, 1.24, 0.222), Vector3(-0.36, 1.295, 0.222), 0.034, 0.036, steel)
	_bar(Vector3(-0.31, 1.24, 0.222), Vector3(-0.257, 1.277, 0.222), 0.034, 0.036, steel)
	_bar(Vector3(-0.129, 0.947, 0.206), Vector3(-0.103, 1.235, 0.206), 0.042, 0.037, timber)
	_bar(Vector3(-0.19, 1.23, 0.208), Vector3(-0.020, 1.22, 0.208), 0.069, 0.053, steel)
	_bar(Vector3(0.107, 1.025, 0.215), Vector3(0.132, 1.272, 0.215), 0.021, 0.019, steel)
	_bar(Vector3(0.106, 0.96, 0.215), Vector3(0.115, 1.074, 0.215), 0.047, 0.039, red)
	_box(Vector3(0.88, 0.041, 0.16), Vector3(-0.10, 0.886, 0.225), timber)
	# A compact warm lantern silhouette rather than an extra world light.
	var glow := _mat("#ffe09a", 0.43)
	glow.emission_enabled = true
	glow.emission = Color("#ffb85f")
	glow.emission_energy_multiplier = 0.85
	_box(Vector3(0.132, 0.017, 0.14), Vector3(0.464, 0.831, 0.29), ink)
	_box(Vector3(0.074, 0.105, 0.075), Vector3(0.464, 0.892, 0.29), glow)
	for x in [0.417, 0.511]:
		for z in [0.245, 0.335]:
			_bar(Vector3(x, 0.84, z), Vector3(x, 0.95, z), 0.011, 0.011, ink)
	_box(Vector3(0.108, 0.022, 0.108), Vector3(0.464, 0.953, 0.29), ink)
	_box(Vector3(0.043, 0.018, 0.035), Vector3(0.464, 0.977, 0.29), amber)

func _peg_holes(material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.012, 0.011, 0.005)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = 60
	for i in 10:
		for j in 6:
			var p := Vector3(-0.459 + i * 0.079, 0.938 + j * 0.073, 0.247)
			multimesh.set_instance_transform(6 * i + j, Transform3D(Basis.IDENTITY, p))
	var holes := MultiMeshInstance3D.new()
	holes.multimesh = multimesh
	holes.material_override = material
	holes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(holes)

func _label(text: String, p: Vector3, pixels: float, size: int) -> void:
	var label := preload("res://gameplay/boardwalk_print/printed_sign.gd").new()
	label.text = text
	label.position = p
	label.rotation.y = PI
	label.pixel_size = pixels
	label.font_size = size
	label.outline_size = 0
	label.modulate = Color("#ffdd96")
	add_child(label)

func _bar(a: Vector3, b: Vector3, w: float, d: float, mat: Material) -> void:
	var node := _box(Vector3(w, a.distance_to(b), d), (a + b) * 0.5, mat)
	node.rotation.z = -(b - a).normalized().angle_to(Vector3.UP) * signf(b.x - a.x)

func _box(size: Vector3, p: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(mesh, p, mat)

func _disc(p: Vector3, radius: float, height: float, mat: Material, front: bool) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	var instance := _mesh(mesh, p, mat)
	if front:
		instance.rotation.x = PI * 0.5

func _mesh(mesh: Mesh, p: Vector3, mat: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = p
	add_child(instance)
	return instance

func _mat(hex: String, roughness := 0.83, metal := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(hex)
	mat.roughness = roughness
	mat.metallic = metal
	return mat
