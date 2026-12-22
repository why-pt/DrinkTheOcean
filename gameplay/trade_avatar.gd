extends Node3D
## An original islander per crew seat. Local -Z is forward; root sits at the sole plane.
const EFIM := preload("res://gameplay/crew/Efim.glb")
const Gear = preload("res://gameplay/remote_crew_gear.gd")
const Actions = preload("res://gameplay/remote_crew_actions.gd")
const VLAD := preload("res://gameplay/crew/Vlad.glb")
const STEP := 0.53
const SEGMENT := 0.35
var _model: Node3D
var _hips: Node3D
var _torso: Node3D
var _head: Node3D
var _thighs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _forearms: Array[Node3D] = []
var _phase := 0.25
var _weight := 0.0
var _jump := 0.0
var _slot := -1
var _carry: Node3D
var _last_airborne := false
var _landing := 0.0
var _speed_weight := 0.0
var _ground: Callable
var _support_bias := 0.0
var _action := Actions.NONE
var _action_age := 0.0
var _action_count := 0
var _action_target := Vector2.INF

func build(crew_color: Color) -> void:
	set_crew_slot(0 if crew_color.r > crew_color.g else 1)

func set_crew_slot(seat: int) -> void:
	seat = clampi(seat,0,1)
	if _slot == seat:
		return
	_slot = seat
	if _model:
		remove_child(_model)
		_model.queue_free()
	for bones in [_thighs,_shins,_feet,_arms,_forearms]:
		bones.clear()
	_model = (EFIM if seat == 0 else VLAD).instantiate() as Node3D
	_model.name = "Efim" if seat == 0 else "Vlad"
	add_child(_model)
	_hips = _model.find_child("Hips",true,false) as Node3D
	_torso = _model.find_child("Torso",true,false) as Node3D
	_head = _model.find_child("Head",true,false) as Node3D
	for side in ["L","R"]:
		_thighs.append(_model.find_child("Thigh"+side,true,false) as Node3D)
		_shins.append(_model.find_child("Shin"+side,true,false) as Node3D)
		_feet.append(_model.find_child("Foot"+side,true,false) as Node3D)
		_arms.append(_model.find_child("UpperArm"+side,true,false) as Node3D)
		_forearms.append(_model.find_child("Forearm"+side,true,false) as Node3D)
	_pose()

func set_remote_tool(tier: int, kit: int, amount: int, capacity: int, compass := false) -> void:
	if not is_instance_valid(_carry):
		_carry = Gear.new()
		_carry.name = "RemoteCrewHeldTool"
		add_child(_carry)
	var changed:bool=_carry.select_compass() if compass else _carry.select(tier,kit,amount,capacity)
	if changed:
		_action = Actions.NONE

func show_confirmed_action(kind: int, at: Vector2) -> void:
	if kind not in [Actions.SCOOP,Actions.POUR] or not is_instance_valid(_carry) or _carry.is_compass():
		return
	_action = kind
	_action_age = 0.0
	_action_count += 1
	_action_target = at

func _gesture() -> float:
	if _action == Actions.NONE:
		return 0.0
	var t := _action_age / (0.66 if _action == Actions.SCOOP else .78)
	var fade := smoothstep(0.0,.22,t) * (1.0-smoothstep(.55,1.0,t))
	return fade

func align_landing_from_snapshot(target: Vector3, airborne: bool, floor_at: Callable) -> void:
	if not _last_airborne or airborne or not is_instance_valid(_model):
		return
	# Session can emit after Main's physics tick. Settle the very first drawn
	# landing frame instead of displaying the previous airborne position.
	_ground=floor_at
	var at := Vector2(position.x,position.z)
	var above := target.y - float(_ground.call(Vector2(target.x,target.z)))
	_support_bias = above if above>.035 else 0.0
	position.y = target.y if _support_bias>0.0 else float(_ground.call(at))
	_land()
	_pose()

func _land() -> void:
	_landing = 1.0
	_jump = 0.0
	_phase = .25
	_last_airborne = false

func follow(target: Vector3, delta: float, airborne: bool = false, floor_at: Callable = Callable()) -> void:
	if not _model or delta <= 0.0:
		return
	_ground = floor_at
	var target_xz := Vector2(target.x,target.z)
	var support := target.y - float(_ground.call(target_xz)) if _ground.is_valid() else 0.0
	_support_bias = support if not airborne and support > .035 else 0.0
	var diff := target-position
	var flat := Vector2(diff.x,diff.z)
	if diff.length_squared() > 5.0*5.0:
		position = target
		_weight=0.0
		_phase=0.25
		_jump=float(airborne)
		_last_airborne=airborne
		_landing=0.0
		_action=Actions.NONE
		_pose()
		return
	var ease := 1.0-exp(-18.0*delta)
	var travel := flat*ease
	position.x += travel.x
	position.z += travel.y
	var floor := float(_ground.call(Vector2(position.x,position.z))) if _ground.is_valid() else target.y
	if airborne:
		position.y = maxf(lerpf(position.y,target.y,ease),floor if _ground.is_valid() else -INF)
	else:
		# A landing position is an authoritative support, not another airborne
		# position to ease into. Sample the ramp under the interpolated XZ.
		position.y = target.y if _support_bias>0.0 else floor
	if _last_airborne and not airborne:
		_land() # Tucked legs must not keep soles hovering after landing.
	_last_airborne=airborne
	_landing = maxf(0.0,_landing-delta/.24)
	_action_age += delta
	if _action_age >= (.66 if _action == Actions.SCOOP else .78):
		_action = Actions.NONE
	var speed := travel.length()/delta
	if speed > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-diff.x,-diff.z),1.0-exp(-16.0*delta))
	elif not airborne and _gesture()>.01 and _action_target.is_finite():
		# Stylized orientation at the confirmed fixture; does not claim to
		# replicate the other player's view direction when idle.
		var aim := _action_target-Vector2(position.x,position.z)
		if aim.length_squared()>.045 and aim.length_squared()<7.0:
			rotation.y = lerp_angle(rotation.y,atan2(-aim.x,-aim.y),1.0-exp(-13.0*delta))
	var walk := clampf((speed-.045)/.70,0,1) if not airborne else 0.0
	_weight = lerpf(_weight,walk,1.0-exp(-14.0*delta))
	_speed_weight = lerpf(_speed_weight,smoothstep(1.7,3.55,speed) if not airborne else 0.0,1.0-exp(-9.0*delta))
	_jump = lerpf(_jump,float(airborne),1.0-exp(-14.0*delta))
	if not airborne:
		_phase = fposmod(_phase+travel.length()/(2.0*STEP),1.0)
	_pose()

func _pose() -> void:
	var turn := TAU*_phase
	var drop := (0.068-0.012*cos(turn*2))*_weight + .067 * _landing * _landing
	_torso.rotation = Vector3(0.028*_weight+.081*_speed_weight+.078*_landing,-0.063*sin(turn)*_weight,-0.027*sin(turn)*_weight)
	_head.rotation = Vector3(-0.02*_weight,0.038*sin(turn)*_weight,0.015*sin(turn)*_weight)
	var legs: Array[Vector4] = []
	for i in 2:
		var cycle := fposmod(_phase+0.5*i,1.0)
		var swing := cycle>=0.5
		var t := fposmod(cycle,0.5)*2.0
		var front := STEP*(0.5-t) if not swing else STEP*(smoothstep(0.0,1.0,t)-0.5)
		var lift := ((0.118+.024*_speed_weight)*pow(maxf(0.0,sin(t*PI)),1.5)) if swing else 0.0
		var f := front*_weight + (0.092 if i==0 else -0.035)*_jump
		var local_y := 0.0
		if _ground.is_valid() and not _last_airborne and _support_bias<=0.0:
			var probe := to_global(Vector3(_thighs[i].position.x,0,-f))
			local_y = clampf(float(_ground.call(Vector2(probe.x,probe.z)))-position.y,-.19,.19)
		var d0 := 2.0*SEGMENT-lift*_weight-(0.105 if i==0 else 0.078)*_jump-local_y
		drop = maxf(drop,d0-sqrt(maxf(.02,4.0*SEGMENT*SEGMENT-f*f)))
		legs.append(Vector4(f,d0,t,float(swing)))
	_hips.position.y = .8-drop
	for i in 2:
		var cycle := fposmod(_phase+0.5*i,1.0)
		var leg := legs[i]
		var f := leg.x
		var d := leg.y-drop
		var t := leg.z
		var swing := leg.w>.5
		var knee := -acos(clampf((d*d+f*f-2.0*SEGMENT*SEGMENT)/(2.0*SEGMENT*SEGMENT),-1.0,1.0))
		var thigh := atan2(f,d)-atan2(SEGMENT*sin(knee),SEGMENT*(1.0+cos(knee)))
		_thighs[i].rotation.x=thigh
		_shins[i].rotation.x=knee
		_feet[i].rotation.x=-thigh-knee+(0.10*sin(TAU*t)*_weight if swing else 0.0)-0.10*_jump
		_arms[i].rotation.x= -0.43*cos(TAU*cycle)*_weight + (0.15 if i==0 else -0.13)*_jump
		_forearms[i].rotation.x=0.08+0.13*(0.5-0.5*cos(TAU*cycle))*_weight+0.21*_jump

	if is_instance_valid(_carry):
		_hold_tool()

static func _hand_point(i: int) -> Vector3:
	var side := -1.0 if i==0 else 1.0
	return Vector3(-side*.012,-.153,-.016)

func _hand_world(i: int) -> Vector3:
	return _forearms[i].to_global(_hand_point(i))

func _reach_arm(i: int, palm_world: Vector3) -> void:
	var arm := _arms[i]
	var fore := _forearms[i]
	var parent := arm.get_parent() as Node3D
	var shoulder := arm.global_position
	var requested := palm_world-shoulder
	if requested.length_squared()<=.000001:
		return
	var axis := requested.normalized()
	var upper := fore.position.length()
	var lower := _hand_point(i).length()
	var reach := clampf(requested.length(),absf(upper-lower)+.014,upper+lower-.005)
	var a := (upper*upper-lower*lower+reach*reach)/(2.0*reach)
	var outside := global_basis.x*(-1.0 if i==0 else 1.0)-global_basis.y*.45
	var elbow_side := (outside-axis*outside.dot(axis)).normalized()
	if elbow_side.is_zero_approx(): elbow_side=global_basis.z
	var elbow := shoulder + axis*a + elbow_side*sqrt(maxf(0.0,upper*upper-a*a))
	var upper_aim := parent.global_basis.inverse()*(elbow-shoulder).normalized()
	arm.quaternion = Quaternion(fore.position.normalized(),upper_aim.normalized())
	var lower_aim := arm.global_basis.inverse()*(shoulder+axis*reach-fore.global_position).normalized()
	fore.quaternion = Quaternion(_hand_point(i).normalized(),lower_aim.normalized())

func _hold_tool() -> void:
	var amount := _gesture()
	var pitch := -.6 * amount if _action == Actions.SCOOP else -1.18 * amount
	var main_hand:=0 if _carry.is_compass() else 1
	var offset := Vector3(-.136,1.073,-.303) if main_hand==0 else Vector3(.133,.957,-.339)
	if _carry.two_hands():
		offset.x=.047
		if _carry._key != 0:
			offset.y=1.07
			offset.z=-.318
	if _action == Actions.SCOOP:
		offset += Vector3(0,-.17,-.069)*amount
	elif _action == Actions.POUR:
		offset += Vector3(0,.044,-.049)*amount
	offset.y -= .042 * _landing
	offset.y += sin(TAU*_phase*2.0)*.009*_weight
	offset.z -= .052*_jump
	_carry.basis = Basis(Vector3.RIGHT,pitch-.13*_jump)
	_carry.position = offset-_carry.basis*_carry.grip()
	# Before solving the elbows, bring the requested rigid item pose to the
	# intersection of the arms' reach spheres. Otherwise the off hand flaps
	# below a heavy handle that is physically too far from the shoulder.
	if _carry.two_hands():
		for pass_index in 5:
			_fit_tool_reach(0,_carry.support())
			_fit_tool_reach(1,_carry.grip())
	_reach_arm(main_hand,_carry.to_global(_carry.grip()))
	# Anchor the carry to the real fist even at a reach clamp, not a floating
	# marker in front of the player. The off hand follows its authored support.
	_carry.position = to_local(_hand_world(main_hand)) - _carry.basis*_carry.grip()
	if _carry.two_hands():
		_reach_arm(0,_carry.to_global(_carry.support()))

func _fit_tool_reach(i: int, point: Vector3) -> void:
	var shoulder := to_local(_arms[i].global_position)
	var hand := _carry.position + _carry.basis*point
	var diff := hand-shoulder
	var limit := _forearms[i].position.length()+_hand_point(i).length()-.010
	_carry.position += diff.limit_length(limit)-diff
