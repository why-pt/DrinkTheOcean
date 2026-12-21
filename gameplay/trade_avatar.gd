extends Node3D
## Low-poly deckhand readable against bright sand and ocean.

var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _phase := 0.0

func build(crew_color: Color) -> void:
	var skin := Color("#d99663")
	var navy := Color("#253e54")
	var straw := Color("#e8b05d")
	_piece(self, Vector3(0, 0.99, 0), Vector3(0.39, 0.51, 0.28), crew_color, false)
	_piece(self, Vector3(0, 0.83, 0), Vector3(0.40, 0.09, 0.30), navy, false)
	_piece(self, Vector3(0, 1.37, 0), Vector3(0.31, 0.35, 0.29), skin, true)
	_piece(self, Vector3(0, 1.56, 0), Vector3(0.49, 0.06, 0.43), straw, true)
	_piece(self, Vector3(0, 1.61, 0), Vector3(0.33, 0.15, 0.32), straw, true)
	for side: int in [-1, 1]:
		var arm := _pivot(Vector3(side * 0.27, 1.15, 0))
		_arms.append(arm)
		_piece(arm, Vector3(0, -0.07, 0), Vector3(0.17, 0.20, 0.20), crew_color, true)
		_piece(arm, Vector3(0, -0.25, 0), Vector3(0.12, 0.25, 0.13), skin, true)
		var leg := _pivot(Vector3(side * 0.12, 0.75, 0))
		_legs.append(leg)
		_piece(leg, Vector3(0, -0.19, 0), Vector3(0.17, 0.44, 0.18), navy, false)
		_piece(leg, Vector3(0, -0.57, 0), Vector3(0.16, 0.35, 0.17), skin, true)
		_piece(leg, Vector3(0, -0.71, -0.045), Vector3(0.18, 0.10, 0.25), navy, false)
		_piece(self, Vector3(side * 0.063, 1.39, -0.126), Vector3(0.030, 0.032, 0.017), navy, true)

func follow(target: Vector3, delta: float) -> void:
	var movement := target - position
	var walking := movement.length_squared() > 0.003
	if walking:
		rotation.y = lerp_angle(rotation.y, atan2(-movement.x, -movement.z), 1.0 - exp(-14.0 * delta))
		_phase += delta * 11.0
	position = position.lerp(target, 1.0 - exp(-18.0 * delta))
	for idx in _legs.size():
		var swing := sin(_phase + idx * PI) * (0.50 if walking else 0.0)
		_legs[idx].rotation.x = lerpf(_legs[idx].rotation.x, swing, 1.0 - exp(-19.0 * delta))
		_arms[idx].rotation.x = lerpf(_arms[idx].rotation.x, -swing * 0.65, 1.0 - exp(-19.0 * delta))

func _pivot(pos: Vector3) -> Node3D:
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.position = pos
	return pivot

func _piece(parent: Node3D, pos: Vector3, dimensions: Vector3, color: Color, rounded: bool) -> void:
	var model := MeshInstance3D.new()
	if rounded:
		var mesh := SphereMesh.new()
		mesh.radial_segments = 8
		mesh.rings = 4
		model.mesh = mesh
		model.scale = dimensions
	else:
		var mesh := BoxMesh.new()
		mesh.size = dimensions
		model.mesh = mesh
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	finish.roughness = 0.9
	model.material_override = finish
	parent.add_child(model)
	model.position = pos
