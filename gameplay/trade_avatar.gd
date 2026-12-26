extends Node3D
## An original islander per crew seat. Local -Z is forward; root sits at the sole plane.
const EFIM := preload("res://gameplay/crew/Efim.glb")
const Gear = preload("res://gameplay/remote_crew_gear.gd")
const Actions = preload("res://gameplay/remote_crew_actions.gd")
const TankDressing=preload("res://gameplay/tank_dressing.gd")
const FillTrough=preload("res://gameplay/fill_trough.gd")
const Vessel=preload("res://gameplay/trade_vessel.gd")
var _pour_stream:MeshInstance3D
const VLAD := preload("res://gameplay/crew/Vlad.glb")
const CrewArt19 = preload("res://gameplay/crew19/actor19.gd")
var art19:Node3D
func set_helm_targets(points:PackedVector3Array)->void:
	if is_instance_valid(art19):art19.helm=points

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
# Original forearm meshes include a one-piece mitten; retain for an empty
# swinging hand, use seated shaped forearm/wrist while the new hand is fitted.
var _empty_right:MeshInstance3D
var _replacement: Array[MeshInstance3D] = []
var _arm_finish := StandardMaterial3D.new()
var _wrist_finish := StandardMaterial3D.new()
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
	for lower in _replacement:
		lower.free()
	_replacement.clear()
	if is_instance_valid(_empty_right): _empty_right.free()
	_empty_right=MeshInstance3D.new()
	_empty_right.name="RelaxedRightHand"
	_empty_right.mesh=Gear._hand_mesh(4,1)
	_empty_right.visible=false
	add_child(_empty_right)
	_arm_finish.roughness=.76
	_arm_finish.albedo_color=Color("#dd9c75") if seat==0 else Color("#ca8e64")
	_empty_right.material_override=_arm_finish
	_arm_finish.vertex_color_use_as_albedo=true
	_wrist_finish.roughness=.87
	_wrist_finish.albedo_color=Color("#437c7b") if seat==0 else Color("#345565")
	if is_instance_valid(_carry): _carry.set_seat(seat)
	for bones in [_thighs,_shins,_feet,_arms,_forearms]:
		bones.clear()
	_model = (EFIM if seat == 0 else VLAD).instantiate() as Node3D
	_costume=-1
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
		var lower:=MeshInstance3D.new()
		lower.name="ForearmToGrip"+side
		lower.mesh=_make_lower(side=="R")
		lower.visible=false
		add_child(lower)
		_replacement.append(lower)
	# The original pose graph now acts only as the conservative collision and
	# physical receiver solver. Its artwork and cast shadows are never drawn.
	_model.visible=false
	for n in _replacement+[ _empty_right ]:n.layers=0;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if is_instance_valid(art19):art19.free()
	art19=CrewArt19.new();art19.name="RemoteSkinnedCrew";add_child(art19);art19.setup(seat)
	_pose()

var _costume := -1
func set_costume(id:int)->void:
	if id!=_costume and is_instance_valid(_head) and is_instance_valid(_torso):
		_costume=id
		preload("res://resort_wear/wardrobe_art.gd").dress(_head,_torso,id,_slot)
		if is_instance_valid(art19):art19.dress(id)

func set_remote_tool(tier: int, kit: int, amount: int, capacity: int, compass := false) -> void:
	if not is_instance_valid(_carry):
		_carry = Gear.new()
		_carry.name = "RemoteCrewHeldTool"
		add_child(_carry)
		_carry.set_seat(_slot)
	var changed:bool=_carry.select_compass() if compass else _carry.select(tier,kit,amount,capacity)
	if changed:
		_action = Actions.NONE

func show_confirmed_action(kind: int, at: Vector2) -> void:
	if not is_instance_valid(_carry) or kind<Actions.SCOOP or kind>Actions.SHOP or (_carry.is_compass() and kind in [Actions.SCOOP,Actions.POUR]):
		return
	_action = kind
	_action_age = 0.0
	_action_count += 1
	_action_target = at
	if kind==Actions.POUR and _carry.hangs_by_handle():
		var socket:=FillTrough.mouth(TankDressing.site())
		_action_target=Vector2(socket.x,socket.z)

func _action_span()->float:
	if _action==Actions.SCOOP:return .66
	if _action==Actions.POUR and is_instance_valid(_carry) and _carry.hangs_by_handle():return FillTrough.POUR_DURATION
	return .78

func _gesture() -> float:
	if _action == Actions.NONE:
		return 0.0
	var t := _action_age/_action_span()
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
	if is_instance_valid(art19):art19.tick(delta)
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
	if _action_age>=_action_span():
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

func _make_lower(bracelet:bool)->ArrayMesh:
	# Quiet elliptical anatomical loft. Origin at elbow; +Y points to wrist.
	# Rings turn from the fuller elbow to the flat radial/ulnar wrist.
	var dst:=ArrayMesh.new()
	var rings: Array = [[-.045,.040,.043],[-.016,.047,.049],[.016,.051,.049],[.052,.049,.043],[.094,.043,.037],[.137,.034,.031],[.176,.027,.025],[.191,.025,.023],[.205,.023,.021]]
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(_arm_finish)
	_loft(st,rings)
	st.commit(dst)
	if bracelet:
		var band:=SurfaceTool.new()
		band.begin(Mesh.PRIMITIVE_TRIANGLES)
		band.set_material(_wrist_finish)
		_loft(band,[[.149,.032,.031],[.152,.033,.0315],[.165,.030,.029],[.167,.0285,.027]])
		band.commit(dst)
	return dst

static func _loft(st:SurfaceTool,rings:Array)->void:
	var segments:=20
	for ring in range(rings.size()-1):
		for col in segments:
			for ij:Vector2i in [Vector2i(ring,col),Vector2i(ring+1,col+1),Vector2i(ring+1,col),Vector2i(ring,col),Vector2i(ring,col+1),Vector2i(ring+1,col+1)]:
				var row:Array=rings[ij.x]
				var phi:=TAU*float(ij.y)/segments
				var xx:=cos(phi)
				var zz:=sin(phi)
				st.set_normal(Vector3(xx/float(row[1]),.6,zz/float(row[2])).normalized())
				st.add_vertex(Vector3(float(row[1])*xx,row[0],float(row[2])*zz))
	st.index()

func _pose() -> void:
	if is_instance_valid(_pour_stream):_pour_stream.hide()
	var turn := TAU*_phase
	var drop := (0.068-0.012*cos(turn*2))*_weight + .067 * _landing * _landing
	_torso.rotation = Vector3(0.028*_weight+.081*_speed_weight+.078*_landing,-0.063*sin(turn)*_weight,-0.027*sin(turn)*_weight)
	if _action==Actions.POUR and is_instance_valid(_carry) and _carry.hangs_by_handle():
		var radial:=global_position-TankDressing.site();radial.y=0.
		var t:=clampf(_action_age/FillTrough.POUR_DURATION,0.,1.)
		var lean:float=(.36 if _carry._key==1 else .29)*(1.-smoothstep(.70,.89,radial.length()))*smoothstep(.01,.17,minf(t,1.-t))
		if _carry._key==2:lean*=1.-.95*smoothstep(.28,.43,minf(t,1.-t))
		_torso.rotation.x+=lean*smoothstep(.86,.95,radial.normalized().dot(FillTrough.AXIS))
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
		_arms[i].rotation=Vector3(-0.43*cos(TAU*cycle)*_weight + (0.15 if i==0 else -0.13)*_jump,0,0)
		_forearms[i].rotation=Vector3(0.08+0.13*(0.5-0.5*cos(TAU*cycle))*_weight+0.21*_jump,0,0)

	if is_instance_valid(_carry):
		if _carry.has_method("set_art_offset"):_carry.set_art_offset(Transform3D.IDENTITY)
		_hold_tool()
	if is_instance_valid(art19):art19.present(self)

static func _hand_point(i: int) -> Vector3:
	return Vector3(-.004 if i==1 else .004,-.196,0)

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
	_update_forearm(i)

func _update_forearm(i:int)->void:
	var fore:=_forearms[i]
	var elbow_local:=to_local(fore.global_position)
	var wrist_local:=to_local(_hand_world(i))
	var delta:=wrist_local-elbow_local
	var sleeve:=_replacement[i]
	sleeve.position=elbow_local
	sleeve.basis=Basis(Quaternion(Vector3.UP,delta.normalized()))*Basis.from_scale(Vector3(1.,delta.length()/.196,1.))

func _hold_tool() -> void:
	var amount := _gesture()
	if _carry.hangs_by_handle():
		_hold_hanging_tool(amount)
		return
	var pitch := (-.60 if _action==Actions.SCOOP else (-1.18 if _action==Actions.POUR else -.07))*amount
	# Wide field tank needs a shallower tipping arc than the one-handed bail.
	if _carry._key==3 and _action==Actions.POUR:pitch=-.83*amount
	var station:=_action>=Actions.COUNTER
	_carry.lift_support(amount if station else 0.,_action)
	var main_hand:=0 if _carry.is_compass() else 1
	for i in 2:
		_forearms[i].visible=false
		_replacement[i].visible=true
	var offset := Vector3(-.155,1.03,-.245) if main_hand==0 else Vector3(.138,1.015,-.235)
	if _carry.two_hands():
		var deep_support:float=maxf(0.,-.14-_carry.support().y)
		var center:=Vector3(0.,1.055+.63*deep_support,-.38)
		if _carry._key==0: center=Vector3(0.,1.055,-.282)
		offset=center+_carry.grip()
	if _action == Actions.SCOOP:
		offset += Vector3(0,-.116,-.054)*amount
	elif _action == Actions.POUR:
		offset += Vector3(0,.052,-.057)*amount
	offset.y -= .042 * _landing
	offset.y += sin(TAU*_phase*2.0)*.009*_weight
	offset.z -= .052*_jump
	var carry_roll:=sin(TAU*_phase)*.034*_weight
	var carry_yaw:=-.045*sin(TAU*_phase)*_weight
	_carry.basis = Basis.from_euler(Vector3(pitch-.13*_jump,carry_yaw,carry_roll))
	_carry.position = offset-_carry.basis*_carry.grip()
	# Before solving the elbows, bring the requested rigid item pose to the
	# intersection of the arms' reach spheres. Otherwise the off hand flaps
	# below a heavy handle that is physically too far from the shoulder.
	if _carry.two_hands():
		for pass_index in 9:
			_fit_tool_reach(0,_carry.support())
			_fit_tool_reach(1,_carry.grip())
	if _carry.two_hands():
		_clear_carry_front()
	_reach_arm(main_hand,_carry.to_global(_carry.grip()))
	# Anchor the carry to the real fist even at a reach clamp, not a floating
	# marker in front of the player. The off hand follows its authored support.
	_carry.position = to_local(_hand_world(main_hand)) - _carry.basis*_carry.grip()
	if _carry.two_hands():
		_reach_arm(0,_carry.to_global(_carry.support()))
	_empty_right.visible=_carry.is_compass()
	if _empty_right.visible: _swing_empty_right(amount if station else 0.)

# A metal handle bears the load. At rest the elbow points down and the tool
# hangs beside the right thigh; the other hand follows ordinary gait. On an
# actual water gesture the tool arcs outwards, then forward, with the spare
# hand approaching its lip only after the load reaches a two-hand work pose.
func _hold_hanging_tool(amount:float)->void:
	var work:=amount if _action in [Actions.SCOOP,Actions.POUR] else 0.
	var pour_t:=clampf(_action_age/FillTrough.POUR_DURATION,0.,1.) if _action==Actions.POUR else 0.
	# Use normalized time directly, rather than re-easing the already eased
	# gesture amplitude. Otherwise passing the corner collapses to a few frames.
	var progress:=minf(pour_t,1.-pour_t)
	var raise_stage:=smoothstep(0.,.19,progress)
	var bring_in:=smoothstep(.19,.38,progress)
	var tip:=smoothstep(.24,.46,progress)
	var support_blend:=smoothstep(.19,.38,progress)
	var scoop:=work if _action==Actions.SCOOP else 0.
	var site:=TankDressing.site()
	var mouth:=FillTrough.mouth(site)
	var approach:=global_position-site
	approach.y=0.
	var distance:=approach.length()
	var aim:=mouth-global_position;aim.y=0.
	var direction:=global_basis*(-Vector3.BACK)
	direction.y=0.
	# Smoothly fade the extra presentation as the actor walks or turns
	# away while a transfer was already accepted. Stream still requires
	# the actual outlet to fit the physical opening on every frame.
	# Reach at the physical approach only; a nearby player elsewhere must
	# not rotate the entire vessel through the closed part of the tank.
	var side_limit:=lerpf(.989,.963,smoothstep(.70,.82,distance))
	var receiver_weight:=smoothstep(side_limit-.006,side_limit,approach.normalized().dot(FillTrough.AXIS))
	receiver_weight*=smoothstep(.67,.685,distance)*(1.-smoothstep(.93,.96,distance))
	receiver_weight*=smoothstep(.50,.84,aim.normalized().dot(direction.normalized()))
	if _action!=Actions.POUR:receiver_weight=0.
	var aimed:=receiver_weight>.999
	var side_gesture:=0.
	if _action==Actions.POUR and not aimed and distance<1.08:
		# Same accepted game transaction, but this location cannot be
		# represented as a pour through solid metal. Brief handle-lift
		# beside the player; no false stream or displaced character.
		side_gesture=work
		receiver_weight=0.
		raise_stage=0.;bring_in=0.;tip=0.;support_blend=0.

	# Working hinge only when approaching the real receiving socket.
	_carry.side_handle_pose(maxf(scoop,.35*side_gesture),tip,support_blend,pour_t,receiver_weight)
	for i in 2:
		_forearms[i].visible=false
		_replacement[i].visible=true
	_empty_right.hide()
	var shoulder:=to_local(_arms[1].global_position)
	var phase:=TAU*_phase
	var swing:=sin(phase)*.046*_weight
	var idle_wrist:=shoulder+Vector3(.108,-.381+.055*_speed_weight+.045*_jump,-.018+swing-.038*_speed_weight)
	var idle_basis:=Basis.from_euler(Vector3(.04*sin(phase)*_weight,-PI*.5,.047*cos(phase)*_weight))
	var idle_center:Vector3=idle_wrist-idle_basis*_carry.hanging_wrist()
	# One hand dips the load, but a pour is supported: first lift and rotate
	# it by the right hip, then pass the right-front corner of the shirt,
	# then draw in and tilt. Contact isn't traded for reach at any point.
	var pitch:float=-.54*scoop-1.10*tip
	var yaw:=lerpf(-PI*.5,0.,raise_stage)
	var carry_roll:=.047*cos(phase)*_weight*(1.-raise_stage)
	var torso_frame:=global_basis.inverse()*_torso.global_basis
	var frame:=Basis.IDENTITY.slerp(torso_frame,raise_stage)
	var side_axis:=frame.x
	var front_axis:=-frame.z
	_carry.basis=frame*Basis.from_euler(Vector3(pitch+.04*sin(phase)*_weight*(1.-raise_stage),yaw,carry_roll))
	var center:Vector3
	var idle:=frame.inverse()*idle_center
	var wrist_center:Vector3=frame.inverse()*(shoulder-_carry.basis*_carry.grip())
	if raise_stage<.99999:
		var side_x:=_hang_plane(side_axis,true)
		var front_z:float=-_hang_plane(front_axis,false)
		var staging_y:=lerpf(wrist_center.y,1.18,receiver_weight)
		var forward_stage:=lerpf(raise_stage,smoothstep(.08 if _carry._key==1 else .12,1.,raise_stage),receiver_weight)
		var desired:=Vector3(lerpf(idle.x,side_x,raise_stage),lerpf(idle.y,staging_y,raise_stage),lerpf(idle.z,front_z,forward_stage))
		desired+=Vector3(.015*scoop,-.025*scoop,-.115*scoop)+Vector3(.025,.038,.045)*side_gesture
		center=_hang_clear_pose(frame*desired,side_axis,0.,true)
	else:
		# At the switching point the whole upright vessel is already outside
		# BOTH body planes. The subsequent path clears the whole front plane.
		var side_x:=_hang_plane(side_axis,true)
		var front_z:float=-_hang_plane(front_axis,false)
		var staging_y:=lerpf(wrist_center.y,1.18,receiver_weight)
		var support_y:=lerpf(1.055-.045*_landing,1.29,receiver_weight)
		var desired:=Vector3(lerpf(side_x,0.,bring_in),lerpf(staging_y,support_y,bring_in),minf(front_z,lerpf(front_z,-.36,bring_in)))
		var approach_weight:=receiver_weight*smoothstep(.28,.46,progress)
		if approach_weight>.00001:
			var bucket_mode:bool=_carry._key==1
			var outlet:Vector3=Vessel.POUR_BUCKET_LIP if bucket_mode else Vessel.POUR_CAN_LIP
			var angle:=deg_to_rad(lerpf(105.,75. if bucket_mode else 85.,smoothstep(.69,.905,distance)))
			var heading:=Basis(Vector3.UP,deg_to_rad(0. if bucket_mode else lerpf(-90.,-60.,smoothstep(.69,.905,distance))))*Vector3.FORWARD
			var axis:=Vector3.UP*cos(angle)+heading*sin(angle)
			var working:Basis
			if bucket_mode:
				var z:Vector3=-heading*cos(angle)+Vector3.UP*sin(angle)
				working=Basis(axis.cross(z),axis,z)
			else:
				var x:Vector3=heading*cos(angle)-Vector3.UP*sin(angle)
				working=Basis(x,axis,x.cross(axis))
			_carry.basis=_carry.basis.slerp(working,approach_weight)
			var lateral:=0. if bucket_mode else .045*(1.-smoothstep(.69,.905,distance))
			var target:=to_local(mouth+FillTrough.SIDE*lateral+Vector3.UP*.045)-_carry.basis*outlet
			desired=desired.lerp(frame.inverse()*target,approach_weight)
		center=_hang_clear_pose(frame*desired,front_axis,support_blend,false)
	if _action==Actions.POUR and distance<1.6:
		center=_retreat_from_trough(center,site,side_axis if raise_stage<.99999 else front_axis,support_blend,raise_stage<.99999)
	_carry.position=center
	_reach_arm(1,_carry.to_global(_carry.grip()))
	_carry.position=to_local(_hand_world(1))-_carry.basis*_carry.grip()
	# The free left hand is still attached to its own arm. It swings with the
	# player, then follows a continuous reach to the real bottom rim for E-pour.
	var fore:=_forearms[0]
	if _action>=Actions.COUNTER:
		_arms[0].rotation.x+=.66*amount
		fore.rotation.x+=.51*amount
	var sculpt_wrist:Vector3=_carry._left_wrist
	var wrist:=_hand_world(0)
	var basis_free:=fore.global_basis*Basis(Quaternion(-sculpt_wrist.normalized(),Vector3.DOWN))
	var basis_support:Basis=_carry.global_basis*_carry._left_rest.basis
	var palm_basis:=basis_free.slerp(basis_support,support_blend)
	if support_blend>0.:
		_reach_arm(0,wrist.lerp(_carry.to_global(_carry.support()),support_blend))
		wrist=_hand_world(0)
	else:_update_forearm(0)
	_carry._palms[0].global_transform=Transform3D(palm_basis,wrist-palm_basis*sculpt_wrist)

	_show_trough_stream(site,pour_t,aimed)

func _retreat_from_trough(center:Vector3,site:Vector3,front_axis:Vector3,support:float,side:bool)->Vector3:
	# Conservative sample of the actual rigid prop envelope, including the
	# separately animated bail or cap. Push back away from the receiver,
	# then refit to the existing arm spheres; never lengthen limbs.
	var away:=global_position-site;away.y=0.
	away=away.normalized()
	for retry in 2:
		var retreat:=0.
		for mesh in [_carry._body,_carry._hinge]:
			if not mesh.visible or not mesh.mesh:continue
			var b:AABB=mesh.get_aabb()
			for x in [b.position.x,b.get_center().x,b.end.x]:
				for y in [b.position.y,b.get_center().y,b.end.y]:
					for z in [b.position.z,b.get_center().z,b.end.z]:
						var p:Vector3=to_global(center+_carry.basis*(mesh.transform*Vector3(x,y,z)))-site
						if FillTrough.outside_shell(p):continue
						var f:=Vector2(p.x,p.z)
						var r:=FillTrough.shell_radius(p.y)+.015
						var d:=f.dot(Vector2(away.x,away.z))
						retreat=maxf(retreat,sqrt(maxf(0.,d*d+r*r-f.length_squared()))-d)
		if retreat<.001:break
		center=_hang_clear_pose(center+global_basis.inverse()*away*retreat,front_axis,support,side)
	return center

func _show_trough_stream(site:Vector3,t:float,aimed:bool)->void:
	if is_instance_valid(_pour_stream):_pour_stream.hide()
	if not aimed or t<.43 or t>.57:return
	var outlet:Vector3=Vessel.POUR_BUCKET_LIP if _carry._key==1 else Vessel.POUR_CAN_LIP
	if _carry.has_method("art_socket"):outlet=_carry.art_socket("outlet",outlet)
	var source:Vector3=_carry.to_global(outlet)
	var p:=source-site
	var rim_fall:=p.y-FillTrough.LIP_Y
	if not FillTrough.opening(p,.015) or rim_fall<.016 or rim_fall>.16:return
	var fall:=p.y-FillTrough.floor_height(p)-.002
	if not is_instance_valid(_pour_stream):
		_pour_stream=MeshInstance3D.new();_pour_stream.name="ConfirmedReceiverStream"
		var cylinder:=CylinderMesh.new()
		cylinder.radial_segments=7;cylinder.height=1.;cylinder.top_radius=.007;cylinder.bottom_radius=.005
		var material:=StandardMaterial3D.new()
		material.albedo_color=Color(.31,.77,.84);material.roughness=.21
		_pour_stream.mesh=cylinder;_pour_stream.material_override=material
		add_child(_pour_stream)
	var flow:=smoothstep(.43,.46,t)*(1.-smoothstep(.54,.57,t))
	_pour_stream.global_transform=Transform3D(Basis.from_scale(Vector3(flow,fall,flow)),source-Vector3.UP*fall*.5)
	_pour_stream.show()

func _hang_support_bound(part:MeshInstance3D,axis:Vector3)->float:
	var box:AABB=part.get_aabb()
	var xf:=global_transform.affine_inverse()*part.global_transform
	var local_axis:=xf.basis.transposed()*axis
	return axis.dot(xf*box.get_center())+local_axis.abs().dot(box.size*.5)

func _hang_plane(axis:Vector3,side:bool)->float:
	var body_edge:float=maxf(_hang_support_bound(_torso,axis),_hang_support_bound(_hips,axis))
	if side:
		for leg in _thighs:body_edge=maxf(body_edge,_hang_support_bound(leg,axis))
		for leg in _shins:body_edge=maxf(body_edge,_hang_support_bound(leg,axis))
	var box:AABB=_carry._body.get_aabb()
	var local_axis:Vector3=_carry.basis.inverse()*axis
	var projected_min:float=local_axis.dot(box.get_center())-local_axis.abs().dot(box.size*.5)
	return body_edge-projected_min+.012

func _hang_clear_pose(desired:Vector3,axis:Vector3,support_blend:float,side:bool)->Vector3:
	# Exact disc projection on the existing reach spheres and separating plane.
	# The spare arm's effective reach closes gradually as it approaches support.
	var plane:=_hang_plane(axis,side)
	var centers:Array[Vector3]=[]
	var limits:Array[float]=[]
	for i in 2:
		var hand:Vector3=_carry.support() if i==0 else _carry.grip()
		centers.append(to_local(_arms[i].global_position)-_carry.basis*hand)
		limits.append(_forearms[i].position.length()+_hand_point(i).length()-.010+(1.-support_blend)*1.3 if i==0 else _forearms[i].position.length()+_hand_point(i).length()-.010)
	for k in 6:
		for i in 2:desired=centers[i]+(desired-centers[i]).limit_length(limits[i])
	if axis.dot(desired)>=plane:return desired
	var point:=desired+axis*(plane-axis.dot(desired))
	var discs:Array=[]
	for i in 2:
		var h:=axis.dot(centers[i])-plane
		if absf(h)>=limits[i]:return desired
		discs.append([centers[i]-axis*h,sqrt(limits[i]*limits[i]-h*h)])
	var a:Vector3=discs[0][0];var b:Vector3=discs[1][0]
	var ra:float=discs[0][1];var rb:float=discs[1][1]
	var delta:=b-a;var distance:=delta.length()
	if distance>ra+rb:return desired
	if point.distance_to(a)<=ra and point.distance_to(b)<=rb:return point
	var fa:=a+(point-a).limit_length(ra)
	var fb:=b+(point-b).limit_length(rb)
	if fa.distance_to(b)<=rb:return fa
	if fb.distance_to(a)<=ra:return fb
	if distance>.00001:
		var line:=delta/distance
		var along:float=(ra*ra-rb*rb+distance*distance)/(2.*distance)
		var cross:=line.cross(axis)*sqrt(maxf(0.,ra*ra-along*along))
		var middle:=a+line*along
		var first:=middle+cross;var second:=middle-cross
		return first if first.distance_squared_to(point)<second.distance_squared_to(point) else second
	return point

# The tipped rim swings towards the chest when the high handle is used as
# pivot. Hold the full authored prop outside the actual clothed torso plane;
# retain exact wrist closure by solving on that plane, inside both reach discs.
func _clear_carry_front() -> void:
	var torso_mesh := _torso as MeshInstance3D
	var tool_mesh := _carry._body as MeshInstance3D
	var torso_from_local := torso_mesh.global_transform.affine_inverse()*global_transform
	var box:AABB=torso_from_local*_carry.transform*tool_mesh.get_aabb()
	var margin:=.010
	var intrusion:float=box.end.z-torso_mesh.get_aabb().position.z+margin
	if intrusion <= 0.:return
	var front:Vector3=(global_basis.inverse()*torso_mesh.global_basis.z).normalized()
	var desired := _carry.position-front*intrusion
	var discs:Array=[]
	for i in 2:
		var hand:Vector3=_carry.support() if i==0 else _carry.grip()
		var center:Vector3=to_local(_arms[i].global_position)-_carry.basis*hand
		var radius:float=_forearms[i].position.length()+_hand_point(i).length()-.010
		var height:float=front.dot(center-desired)
		if absf(height)>=radius:return
		discs.append([center-front*height,sqrt(radius*radius-height*height)])
	# Closest feasible position on two-disc intersection. The closed form sees
	# both reach limits at once; no iterative push-pull jitter at the rim.
	var a:Vector3=discs[0][0]; var b:Vector3=discs[1][0]
	var ra:float=discs[0][1]; var rb:float=discs[1][1]
	var between:=b-a;var distance:=between.length()
	if distance>ra+rb:return
	if desired.distance_to(a)<=ra and desired.distance_to(b)<=rb:
		_carry.position=desired
		return
	var fa:=a+(desired-a).limit_length(ra)
	var fb:=b+(desired-b).limit_length(rb)
	if fa.distance_to(b)<=rb:
		_carry.position=fa
		return
	if fb.distance_to(a)<=ra:
		_carry.position=fb
		return
	if distance>.00001:
		var line:=between/distance
		var along:float=(ra*ra-rb*rb+distance*distance)/(2.*distance)
		var cross:=line.cross(front)*sqrt(maxf(0.,ra*ra-along*along))
		var center_point:=a+line*along
		var first:=center_point+cross;var second:=center_point-cross
		_carry.position=first if first.distance_squared_to(desired)<second.distance_squared_to(desired) else second

func _fit_tool_reach(i: int, point: Vector3) -> void:
	var shoulder := to_local(_arms[i].global_position)
	var hand := _carry.position + _carry.basis*point
	var diff := hand-shoulder
	var limit := _forearms[i].position.length()+_hand_point(i).length()-.010
	var inner:=absf(_forearms[i].position.length()-_hand_point(i).length())+.018
	if diff.length_squared()<inner*inner and not diff.is_zero_approx():
		_carry.position+=diff.normalized()*inner-diff
	else:
		_carry.position+=diff.limit_length(limit)-diff

func _swing_empty_right(weight:float)->void:
	# Align a relaxed, open palm to the existing gait, rather than exposing the
	# original inseparable mitten when the left hand carries a compass.
	var fore:=_forearms[1]
	if weight>0.:
		_arms[1].rotation.x+=.66*weight
		fore.rotation.x+=.51*weight
	_update_forearm(1)
	var wrist:=to_local(_hand_world(1))
	var offset:=Vector3(.086,-.073,.115)
	var open_rotation:=Basis(Quaternion(-offset.normalized(),Vector3.DOWN))
	_empty_right.basis=global_basis.inverse()*fore.global_basis*open_rotation
	_empty_right.position=wrist-_empty_right.basis*offset
