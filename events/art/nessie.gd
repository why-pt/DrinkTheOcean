extends Node3D
## Origin is sea surface, faces -Z. Controller owns target, event clock, and water projectiles.

var body: Node3D
var neck: Node3D
var head: Node3D
var jaw: Node3D
var tail: Node3D
var muzzle: Node3D
var pose_ready := false
var current_phase := "rise"
var current_t := 0.0

func _ready() -> void:
	body = $Model.find_child("Swimmer", true, false)
	neck = $Model.find_child("Neck", true, false)
	head = $Model.find_child("Head", true, false)
	jaw = $Model.find_child("Jaw", true, false)
	tail = $Model.find_child("Tail", true, false)
	muzzle = $Model.find_child("Muzzle", true, false)
	pose_ready = true
	set_pose(current_phase, current_t)

func get_mouth_position() -> Vector3:
	return muzzle.global_position if is_instance_valid(muzzle) else to_global(Vector3(0,1.55,-1.34))

func set_pose(phase: String, t01: float) -> void:
	current_phase = phase
	current_t = clampf(t01, 0.0, 1.0)
	if not pose_ready:
		return
	var t := current_t
	var s := smoothstep(0.0, 1.0, t)
	visible = phase in ["rise", "aim", "spit", "sink"]
	if not visible:
		return
	body.position = Vector3.ZERO
	body.rotation = Vector3.ZERO
	neck.rotation = Vector3.ZERO
	head.rotation = Vector3.ZERO
	jaw.rotation.x = 0.0
	tail.rotation = Vector3.ZERO
	match phase:
		"rise":
			body.position.y = -2.0*(1.0-s)
			neck.rotation.x = -.2*(1.0-s)
			neck.rotation.z = .07*sin(PI*t)
			tail.rotation.y = .32*sin(t*TAU)
		"aim":
			neck.rotation.x = -.19*s
			head.rotation.x = .27*s
			jaw.rotation.x = -.27*s
			tail.rotation.y = .37*sin(t*TAU)
			body.position.y = .025*sin(t*TAU)
		"spit":
			var attack := sin(PI*smoothstep(0.0,.38,t)) if t < .38 else 0.0
			var recover := 1.0-smoothstep(.35,1.0,t)
			neck.rotation.x = -.19*recover - .20*attack
			head.rotation.x = .27*recover + .15*attack
			jaw.rotation.x = -.27*recover - .32*attack
			body.position = Vector3(0,.026*attack,.12*attack)
			tail.rotation.y = -.42*attack
		"sink":
			body.position = Vector3(0,-2.07*s,.23*s)
			neck.rotation.x = -.28*s
			tail.rotation.y = .29*sin(TAU*t)
