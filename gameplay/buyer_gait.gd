extends RefCounted
## Procedural gait for the original multipart buyer GLBs (no skeleton or
## authored animation). Their front is +Z, and the same hip/sole coordinates
## are used before each GLB root's own scale. This never drives navigation.

const Idle = preload("res://gameplay/buyer_idle.gd")
const META := &"_buyer_gait"
const CYCLE_DISTANCE := 0.99
const STANCE := 0.56
const SOLE_Y := -0.5785
const HEEL_Z := -0.130
const TOE_Z := 0.219
const MID_Z := (HEEL_Z + TOE_Z) * 0.5
const SHOE_CLEARANCE := 0.002
const SWING_HEIGHT := 0.103
# Free shoulders can sell distinct silhouettes; loaded shoulders stay quiet.
# All original Arm1/Prop transforms remain untouched, including rod and cup.
const FREE_SWING := [.34,.32,.28,.40,.29,.35,.30,.38,.42,.29]
const CARRY_SWING := [.072,.022,.042,.063,.050,.065,.037,.066,.049,.033]

class Rig extends RefCounted:
	var asset: Node3D
	var torso: Node3D
	var head: Node3D
	var head_rest := Basis.IDENTITY
	var legs: Array[Node3D] = []
	var arms: Array[Node3D] = []
	var leg_rest: Array[Transform3D] = []
	var arm_rest: Array[Transform3D] = []
	var torso_rest: Transform3D
	var phase := 0.0
	var weight := 0.0
	var was_moving := false
	var idle_time := 0.0
	var idle_weight := 0.0
	var last_root_pose: Transform3D
	var needs_feet := true
	var style := 0

static func _bind(model: Node3D) -> Rig:
	if model.has_meta(META):
		return model.get_meta(META) as Rig
	var rig := Rig.new()
	rig.asset = model.get_node_or_null("OriginalBuyer") as Node3D
	if rig.asset != null:
		rig.torso = rig.asset.find_child("Torso", true, false) as Node3D
	if rig.torso == null:
		return null
	rig.head = rig.asset.find_child("Head",true,false) as Node3D
	if rig.head != null:
		rig.head_rest = rig.head.basis
	for name_set in [["Leg-1", "Leg_1", "Arm-1", "Arm_1"], ["Leg1", "Leg1", "Arm1", "Arm1"]]:
		var leg := rig.asset.find_child(name_set[0], true, false) as Node3D
		if leg == null:
			leg = rig.asset.find_child(name_set[1], true, false) as Node3D
		var arm := rig.torso.find_child(name_set[2], true, false) as Node3D
		if arm == null:
			arm = rig.torso.find_child(name_set[3], true, false) as Node3D
		if leg == null or arm == null:
			return null
		rig.legs.append(leg)
		rig.leg_rest.append(leg.transform)
		rig.arms.append(arm)
		rig.arm_rest.append(arm.transform)
	rig.torso_rest = rig.torso.transform
	rig.style = int(model.get_meta(&"style", 0))
	var seed_index := int(model.get_meta(&"resident_index", model.get_meta(&"queue_ticket", 0)))
	rig.phase = fposmod(float(rig.style) * 0.271 + float(posmod(seed_index, 11)) * 0.143, 1.0)
	model.set_meta(META, rig)
	return rig

## floor_at takes parent-space Vector2(x, z) and returns parent-space y.
## motion is the displacement that navigation actually achieved this frame.
static func update(model: Node3D, motion: Vector2, delta: float, floor_at: Callable, service := 0.0) -> void:
	var rig := _bind(model)
	if rig == null:
		return
	var asset_y_scale := absf(rig.asset.basis.get_scale().y)
	# GLTF may insert a scene wrapper; the leg parent uses the authored scale.
	var leg_parent := rig.legs[0].get_parent() as Node3D
	if leg_parent != rig.asset:
		asset_y_scale *= absf(leg_parent.basis.get_scale().y)
	var scale_y := maxf(absf(model.scale.y) * asset_y_scale, 0.01)
	var distance := motion.length()
	var dt := maxf(delta, 0.0001)
	var moving := distance > 0.00001
	var speed := distance / dt
	if moving:
		rig.phase = fposmod(rig.phase + distance / (CYCLE_DISTANCE * scale_y), 1.0)
	var goal := smoothstep(0.055, 0.42, speed)
	rig.weight = move_toward(rig.weight, goal, dt * (17.0 if moving else 10.0))
	rig.was_moving = moving or rig.weight > .001
	var idle_goal := 0.0 if rig.was_moving else 1.0
	rig.idle_weight = move_toward(rig.idle_weight,idle_goal,dt*(5.2 if rig.was_moving else 2.9))
	if not rig.was_moving:
		rig.idle_time += dt
	elif is_zero_approx(rig.idle_weight):
		rig.idle_time = 0.0

	var gait := rig.phase * TAU
	var acknowledge := clampf(service,0.0,1.0)
	var idle_offset := Idle.pose(rig.style,rig.idle_time)*rig.idle_weight
	var body_rot := Vector3(.028+.021*cos(2.0*gait),-.062*sin(gait),.035*sin(gait))*rig.weight + idle_offset
	body_rot += Vector3(.027,-.032,.013)*acknowledge
	var body_lift := (.009-.013*cos(2.0*gait))*rig.weight
	rig.torso.transform = Transform3D(rig.torso_rest.basis*Basis.from_euler(body_rot),
		rig.torso_rest.origin+Vector3(0,body_lift,0))
	if rig.head != null:
		var eyes := Idle.head_pose(rig.style,rig.idle_time)*rig.idle_weight
		eyes += Vector3(.032*cos(2.0*gait), .036*sin(gait), -.027*sin(gait))*rig.weight
		eyes += Vector3(.094,-.125,.023)*acknowledge
		rig.head.basis = rig.head_rest*Basis.from_euler(eyes)
	var profile := posmod(rig.style,FREE_SWING.size())
	var arm_wave := cos(gait)*rig.weight
	var free := Idle.free_arm_pose(rig.style,rig.idle_time)*rig.idle_weight
	free.x += float(FREE_SWING[profile])*arm_wave
	# A brief thank-you nod/raised palm only uses the explicitly empty shoulder.
	# Nothing new is guessed about the grip or handed between actors.
	free += Vector3(-.26,-.04,.065)*acknowledge
	rig.arms[0].basis = rig.arm_rest[0].basis*Basis.from_euler(free)
	rig.arms[1].basis = rig.arm_rest[1].basis*Basis(Vector3.RIGHT,-float(CARRY_SWING[profile])*arm_wave)

	if not rig.needs_feet and not rig.was_moving and rig.last_root_pose.is_equal_approx(model.transform):
		return
	rig.needs_feet = rig.was_moving
	rig.last_root_pose = model.transform
	var to_asset := model.transform * rig.asset.transform
	if leg_parent != rig.asset:
		to_asset *= leg_parent.transform
	for i in 2:
		var foot := _foot(fposmod(rig.phase + 0.5 * float(i), 1.0))
		var desired_z := foot.x * rig.weight + MID_Z
		# Solve the bent leg's forward reach. The weight fades at the end of
		# a route; on a pause phase freezes, rather than continuing on a clock.
		var pitch := atan2(MID_Z, -SOLE_Y) - asin(clampf(
			desired_z / Vector2(SOLE_Y, MID_Z).length(), -0.94, 0.94))
		var rest := rig.leg_rest[i]
		var leg_basis := rest.basis * Basis(Vector3.RIGHT, pitch)
		# Heel and toe are on the same rigid mesh. Plant whichever part
		# would clip first, including across a ramp or pier transition.
		var heel := to_asset * (rest.origin + leg_basis * Vector3(0.0, SOLE_Y, HEEL_Z))
		var toe := to_asset * (rest.origin + leg_basis * Vector3(0.0, SOLE_Y, TOE_Z))
		var heel_floor := float(floor_at.call(Vector2(heel.x, heel.z)))
		var toe_floor := float(floor_at.call(Vector2(toe.x, toe.z)))
		var floor_delta := maxf(heel_floor - heel.y, toe_floor - toe.y)
		var lift := foot.y * rig.weight * scale_y
		var correction := clampf((floor_delta + SHOE_CLEARANCE + lift) / scale_y, -0.105, 0.175)
		rig.legs[i].transform = Transform3D(leg_basis, rest.origin + Vector3.UP * correction)

static func _foot(phase: float) -> Vector2:
	var half_stance := 0.5 * STANCE * CYCLE_DISTANCE
	if phase < STANCE:
		# During support, local foot travels backward exactly as far as
		# the root moves forward at full weight on a straight path.
		return Vector2(half_stance - phase * CYCLE_DISTANCE, 0.0)
	var u := (phase - STANCE) / (1.0 - STANCE)
	var ease := u * u * (3.0 - 2.0 * u)
	# Cubic swing with a backward tangent at both contacts for a smooth
	# match to the stance phase. The foot stays in contact over half a cycle.
	var z := lerpf(-half_stance, half_stance, ease) - CYCLE_DISTANCE * (1.0 - STANCE) * u * (1.0 - u) * (1.0 - 2.0 * u)
	var arc := sin(PI * u)
	return Vector2(z, SWING_HEIGHT * arc * arc)
