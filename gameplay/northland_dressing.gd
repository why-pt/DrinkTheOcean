extends Node3D
## Cosmetic district landmarks: no interaction, blockers or new save state.
const Map = preload("res://gameplay/open_map.gd")
const Palms = preload("res://gameplay/coast_palms.gd")
const BuildLots = preload("res://economy/isle_build_lots.gd")
const ZONES := [
	[Vector2(-30, 48), "Ветровой кряж", Color("#ba7460")],
	[Vector2(1, 49), "Зелёная низина", Color("#7a9c5e")],
	[Vector2(36, 46), "Дальняя бухта", Color("#3d8589")],
	[Vector2(-8, 100), "Северный мыс", Color("#ccae61")]
]
var timber := StandardMaterial3D.new()
var cloth := StandardMaterial3D.new()

func _ready() -> void:
	timber.albedo_color = Color("#664b3b")
	timber.roughness = 0.94
	cloth.albedo_color = Color("#e6d6aa")
	cloth.roughness = 0.92
	var trees := Palms.new()
	add_child(trees)
	for i in ZONES.size():
		var at: Vector2 = ZONES[i][0]
		if not Map.walkable(at):
			continue
		var text: String = ZONES[i][1]
		var accent: Color = ZONES[i][2]
		_sign(at, text, accent)
		var center := _ground(at + Vector2(3.2, 2.8))
		match i:
			1: _camp(center)
			2: _float_store(center)
		var rng := RandomNumberGenerator.new()
		rng.seed = 420 + i * 95
		for j in 8 if i == 1 else 4:
			var a := TAU * float(j) / (8.0 if i == 1 else 4.0)
			var radius := rng.randf_range(3.0, 7.5)
			var plant_at := at + Vector2(cos(a), sin(a)) * radius
			if not BuildLots.in_reserved_footprint(plant_at, 2.4) and Map.walkable(plant_at) and Map.coast_distance(plant_at) < -1.0:
				trees.add_palm(_ground(plant_at), 603 + i * 85 + j * 7)
	_sign(Vector2(-9.8, 22.8), "Тропа на север ↑", Color("#668b72"))

func _ground(at: Vector2) -> Vector3:
	return Vector3(at.x, Map.ground_y(at), at.y)

func _piece(mesh: Mesh, origin: Vector3, material: Material) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.mesh = mesh
	model.position = origin
	model.material_override = material
	add_child(model)
	return model

func _box(at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _piece(mesh, at, material)

func _bar(a: Vector3, b: Vector3, width: float, material: Material) -> void:
	var direction := b - a
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, direction.length(), width)
	var bar := _piece(mesh, a.lerp(b, 0.5), material)
	bar.quaternion = Quaternion(Vector3.UP, direction.normalized())

func _sign(at: Vector2, text: String, tint: Color) -> void:
	if not Map.walkable(at):
		return
	var origin := _ground(at)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	paint.roughness = 0.78
	for x in [-0.57, 0.57]:
		_box(origin + Vector3(x,0.68,0), Vector3(0.10,1.36,0.09), timber)
	_box(origin + Vector3(0,1.22,0), Vector3(1.46,0.31,0.065), paint)
	var label := preload("res://gameplay/boardwalk_print/printed_sign.gd").new()
	label.text = text
	label.position = origin + Vector3(0,1.22,-0.05)
	label.rotation.y = PI
	label.font_size = 34
	label.pixel_size = 0.0026
	label.outline_size = 3
	label.outline_modulate = Color("#193640")
	add_child(label)

# Ground-level survey bivouac; the boards and courier handoff stay outside it.
func _camp(at: Vector3) -> void:
	var ochre := cloth.duplicate() as StandardMaterial3D
	ochre.albedo_color = Color("#b58a54")
	var chalk := cloth.duplicate() as StandardMaterial3D
	chalk.albedo_color = Color("#d3c3a0")
	var worn := timber.duplicate() as StandardMaterial3D
	worn.albedo_color = Color("#8b6a4b")
	var anchor_points := [Vector2(-1.52, -0.83), Vector2(1.52, -0.83),
		Vector2(-1.52, 0.85), Vector2(1.52, 0.85)]
	for index in anchor_points.size():
		var corner: Vector2 = anchor_points[index]
		var foot := _ground(Vector2(at.x, at.z) + corner)
		var upper := at + Vector3(corner.x, 1.99 - floorf(float(index) * 0.5) * 0.19, corner.y)
		_bar(foot, upper, 0.083, timber)
		var stake := _ground(Vector2(at.x, at.z) + corner * 1.34)
		_bar(stake + Vector3.UP * 0.06, upper - Vector3.UP * 0.13, 0.014, worn)
		_bar(stake - Vector3.UP * 0.08, stake + Vector3.UP * 0.14, 0.045, timber)
	# Nine roof strips undulate around the support poles rather than a rigid slab.
	for i in 9:
		var ratio := (float(i) + 0.5) / 9.0
		var span := 3.19 / 9.0
		var sag := pow(sin(ratio * PI), 2.0) * 0.11
		var section := _box(at + Vector3((ratio - 0.5) * 3.19, 1.895 - sag, 0.01),
			Vector3(span + 0.009, 0.038, 1.78), chalk if i == 1 or i == 7 else ochre)
		section.rotation = Vector3(0.114, 0.0, -0.105 * sin(ratio * TAU))
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var foot := _ground(Vector2(at.x + side * 0.93, at.z + 0.48))
		_box(foot + Vector3.UP * 0.17, Vector3(0.65, 0.34, 0.47), worn).rotation.y = side * 0.1
		for slat in 2:
			_box(foot + Vector3((float(slat) - 0.5) * 0.43, 0.345, 0.0),
				Vector3(0.068, 0.02, 0.47), timber).rotation.y = side * 0.1

func _float_store(at: Vector3) -> void:
	for i in 6:
		_box(at+Vector3(0.0,0.16,0.23*i-0.60),Vector3(2.7,0.12,0.20),timber)
	for x in [-0.96,0,0.96]:
		var cylinder := CylinderMesh.new()
		cylinder.radial_segments = 12
		cylinder.top_radius = 0.21
		cylinder.bottom_radius = 0.24
		cylinder.height = 0.44
		_piece(cylinder, at+Vector3(x,0.45,0.2),cloth)

