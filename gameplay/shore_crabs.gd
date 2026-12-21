extends Node3D
## Deterministic ambient shore vignette: no collision, state, RNG, or input.
const LOOP_SECONDS := 12.0
const LANDMARK := Vector3(-4.44, 0.015, -2.40)

var _body_mesh: SphereMesh
var _ball_mesh: SphereMesh
var _rod_mesh: CylinderMesh
var _shell_material: StandardMaterial3D
var _claw_material: StandardMaterial3D
var _leg_material: StandardMaterial3D
var _cream_material: StandardMaterial3D
var _eye_material: StandardMaterial3D
var _shell: Node3D
var _crabs: Array[Node3D] = []
var _time := 0.0

func _ready() -> void:
	_body_mesh = SphereMesh.new()
	_body_mesh.radial_segments = 12
	_body_mesh.rings = 6
	_ball_mesh = SphereMesh.new()
	_ball_mesh.radial_segments = 8
	_ball_mesh.rings = 4
	_rod_mesh = CylinderMesh.new()
	_rod_mesh.top_radius = 0.44
	_rod_mesh.bottom_radius = 0.5
	_rod_mesh.radial_segments = 7
	_rod_mesh.rings = 0
	_shell_material = _material("#d97556")
	_claw_material = _material("#ee9870")
	_leg_material = _material("#ae5543")
	_cream_material = _material("#ffe9c9")
	_eye_material = _material("#30343e")
	_shell = _pivot(self, LANDMARK)
	_make_seashell()
	var big := _make_crab(1.0)
	big.name = &"ShellInspector"
	_crabs.append(big)
	var small := _make_crab(0.52)
	small.name = &"BeachCrablet"
	_crabs.append(small)
	_update_poses()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time = fposmod(_time + delta, LOOP_SECONDS)
	_update_poses()

func _update_poses() -> void:
	var t := _time
	var approach := smoothstep(0.55, 2.85, t)
	var retreat := smoothstep(4.05, 6.10, t)
	var home := smoothstep(7.85, 10.1, t)
	var big_x := lerpf(-0.49, -0.216, approach) - retreat * 0.31 + home * 0.036
	var big_z := lerpf(0.18, -0.16, approach) + retreat * 0.24 + home * 0.10
	var push := smoothstep(2.83, 3.30, t) * (1.0 - smoothstep(3.43, 3.96, t))
	var active := (t > 0.55 and t < 2.85) or (t > 4.05 and t < 6.10) or (t > 7.85 and t < 10.1)
	_pose(_crabs[0], LANDMARK + Vector3(big_x, 0, big_z), -0.20 + push * 0.24, t * 13.0, 0.95 if active else 0.17, push)
	var small_phase := t * TAU / LOOP_SECONDS
	var small_pos := LANDMARK + Vector3(0.41 + sin(small_phase * 2.0) * 0.29, 0, 0.35 + sin(small_phase) * 0.10)
	_pose(_crabs[1], small_pos, PI + 0.24 * sin(small_phase), small_phase * 15.0,
		absf(cos(small_phase * 2.0)) * 0.9, 0)
	var bounce := maxf(0.0, t - 3.25)
	var settling := sin(bounce * 16.0) * exp(-bounce * 4.9) if t > 3.25 else 0.0
	_shell.position = LANDMARK + Vector3(0.063 * push, 0.022 * absf(settling), -0.021 * push)
	_shell.rotation.z = -0.26 * push + 0.47 * settling

func _pose(crab: Node3D, at: Vector3, yaw: float, phase: float, stride: float, push: float) -> void:
	crab.position = at + Vector3(0, absf(sin(phase)) * stride * 0.012 * crab.scale.y, 0)
	crab.rotation.y = yaw
	var legs: Array = crab.get_meta(&"legs")
	for i in legs.size():
		var side := -1.0 if i < 3 else 1.0
		legs[i].rotation.y = side * sin(phase + float(i) * PI) * stride * 0.28
		legs[i].rotation.x = cos(phase + float(i) * PI) * stride * 0.10
	var pincers: Array = crab.get_meta(&"pincers")
	pincers[0].rotation.z = 0.055 * sin(phase * 0.4)
	pincers[1].rotation.z = -0.11 * sin(phase * 0.30) + push * 0.24
	pincers[1].rotation.y = push * 0.70
	pincers[1].position.x = 0.107 + push * 0.048

func _make_crab(size: float) -> Node3D:
	var crab := _pivot(self, Vector3.ZERO)
	crab.scale = Vector3.ONE * size
	_blob(crab, _body_mesh, Vector3(0, 0.114, 0), Vector3(0.252, 0.145, 0.195), _shell_material)
	_blob(crab, _body_mesh, Vector3(0, 0.086, 0.017), Vector3(0.207, 0.10, 0.176), _claw_material)
	var legs: Array[Node3D] = []
	var pincers: Array[Node3D] = []
	for side: int in [-1, 1]:
		var stem := Vector3(side * 0.052, 0.153, 0.065)
		var eye := Vector3(side * 0.060, 0.203, 0.089)
		_joint(crab, stem, eye, 0.022, _claw_material)
		_blob(crab, _ball_mesh, eye, Vector3(0.049, 0.047, 0.044), _cream_material)
		_blob(crab, _ball_mesh, eye + Vector3(0, 0.002, 0.018), Vector3(0.024, 0.027, 0.018), _eye_material)
		for index in 3:
			var start := Vector3(side * 0.102, 0.092, (1 - index) * 0.046)
			var leg := _pivot(crab, start)
			var elbow := Vector3(side * (0.054 + 0.011 * index), -0.007, (1 - index) * 0.019)
			var knee := Vector3(side * (0.084 + 0.01 * index), -0.038, (1 - index) * 0.029)
			var foot := Vector3(side * (0.111 + 0.01 * index), -0.092, (1 - index) * 0.034)
			_joint(leg, Vector3.ZERO, elbow, 0.027, _leg_material)
			_joint(leg, elbow, knee, 0.024, _claw_material)
			_joint(leg, knee, foot, 0.020, _leg_material)
			legs.append(leg)
		var pincer := _pivot(crab, Vector3(side * 0.107, 0.099, 0.053))
		var wrist := Vector3(side * 0.056, 0.017, 0.047)
		_joint(pincer, Vector3.ZERO, wrist, 0.039, _leg_material)
		_blob(pincer, _ball_mesh, wrist, Vector3(0.066, 0.052, 0.066), _claw_material)
		for tooth: int in [-1, 1]:
			var root_pos := wrist + Vector3(tooth * 0.018, 0.006, 0.013)
			var ridge := wrist + Vector3(tooth * 0.028, 0.012, 0.044)
			var tip := wrist + Vector3(tooth * 0.016, 0.016, 0.063)
			_joint(pincer, root_pos, ridge, 0.028, _claw_material)
			_joint(pincer, ridge, tip, 0.019, _shell_material)
		pincers.append(pincer)
	crab.set_meta(&"legs", legs)
	crab.set_meta(&"pincers", pincers)
	return crab

func _make_seashell() -> void:
	_blob(_shell, _ball_mesh, Vector3(0, 0.026, 0.006), Vector3(0.103, 0.054, 0.090), _cream_material)
	for rib in range(-2, 3):
		var bead := _blob(_shell, _ball_mesh, Vector3(rib * 0.017, 0.048, 0.011), Vector3(0.011, 0.013, 0.062), _claw_material)
		bead.rotation.y = -0.13 * rib

func _pivot(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = at
	return node

func _material(color: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color)
	material.roughness = 0.72
	return material

func _blob(parent: Node3D, mesh: Mesh, at: Vector3, dims: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	instance.position = at
	instance.scale = dims
	return instance

func _joint(parent: Node3D, start: Vector3, end: Vector3, thick: float, material: Material) -> void:
	var movement := end - start
	var limb := _blob(parent, _rod_mesh, (start + end) * 0.5, Vector3.ONE, material)
	var up := movement.normalized()
	var front := up.cross(Vector3.RIGHT).normalized()
	limb.basis = Basis(up.cross(front) * thick, up * movement.length(), front * thick)
