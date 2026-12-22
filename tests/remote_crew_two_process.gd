extends SceneTree
# Run in TWO actual Godot processes with isolated XDG dirs and the same
# REMOTE_CREW_SYNC. Files are only test barriers, never gameplay transport.
const Session = preload("res://network/session.gd")
const Map = preload("res://gameplay/open_map.gd")
const Balance = preload("res://economy/balance.gd")
var _main: Node3D
var _session: Session
var _directory: String
var _role: String
var _other: String
var _drive := Vector2.ZERO
var _guest_id := 0
var _failures: Array[String] = []
var _count := 0
var _baseline := false
var _media := false

func _initialize() -> void:
	_run.call_deferred()

func _ck(ok: bool, label: String) -> void:
	_count += 1
	if not ok:
		_failures.append(label)
		printerr(_role, " FAIL ",label)

func _wait(pred:Callable, seconds:float=4.0)->bool:
	var deadline := Time.get_ticks_msec()+int(seconds*1000*(4.0 if _media else 1.0))
	while Time.get_ticks_msec()<deadline:
		if pred.call():
			return true
		await process_frame
	return false

func _pause(seconds: float) -> void:
	await create_timer(seconds).timeout

func _mark(code: String) -> void:
	var f := FileAccess.open(_directory.path_join(code),FileAccess.WRITE)
	f.store_string("1")
	f.close()

func _seen(code: String) -> bool:
	return FileAccess.file_exists(_directory.path_join(code))

func _barrier(what: String) -> bool:
	_mark(_role+"_"+what)
	var found := await _wait(func():return _seen(_other+"_"+what),8.0)
	_ck(found,"barrier "+what)
	return found

func _peer() -> int:
	return _guest_id if _role == "host" else 1

func _avatar() -> Node3D:
	return _main.deckhands.get(_peer()) as Node3D

func _gesture_count() -> int:
	var avatar := _avatar()
	if not is_instance_valid(avatar) or _baseline:
		return 0
	return int(avatar._action_count)

func _step() -> void:
	if not is_instance_valid(_session):
		return
	_session.move_local(_drive,1.0/60)
	if _main.has_method("_update_remote_crew_pose"):
		_main._update_remote_crew_pose(1.0/60)
	else:
		for id in _main.deckhands:
			if _session.positions.has(id):
				var at: Vector2 = _session.positions[id]
				_main.deckhands[id].follow(Vector3(at.x,_session.actor_foot_y(id),at.y),1.0/60,_session.actor_airborne(id))

func _fixture(tag: String,a: Vector2,b: Vector2,variant: int=0)->bool:
	if _role=="host":
		_session.positions[1]=a
		_session.positions[_guest_id]=b
		_session.feet_y.clear()
		_session._vertical_speed.clear()
		if variant == 1:
			_session.trade_tool_tiers[1]=1
		elif variant == 2:
			_session.trade_tool_tiers[0]=2
			_session.trade_tool_tiers[1]=3
		_session._send_world(false)
		_mark(tag+"_committed")
	if not await _wait(func():return _seen(tag+"_committed")):
		_ck(false,"receipt "+tag)
		return false
	var arrived := await _wait(func():
		return (_session.positions.has(1) and _session.positions.has(_guest_id)
			and _session.positions[1].distance_to(a)<.03 and _session.positions[_guest_id].distance_to(b)<.03))
	_ck(arrived,"authoritative positions "+tag)
	await _pause(.42)
	return arrived

func _shoot(tag: String) -> void:
	if DisplayServer.get_name()=="headless" or not OS.has_environment("REMOTE_CREW_SHOTS"):
		return
	var avatar := _avatar()
	if avatar == null:
		return
	var camera: Camera3D = _main.view_camera
	camera.fov=78.0
	var mine := _session.actor_foot_y(_session.multiplayer.get_unique_id())
	var at: Vector2 = _session.positions[_session.multiplayer.get_unique_id()]
	camera.global_position=Vector3(at.x,mine+1.65,at.y)
	camera.look_at(avatar.global_position+Vector3.UP*.94)
	for n in _main.get_children():
		if n is CanvasLayer:
			n.visible=false
	_main.trade_vessel.hide()
	RenderingServer.render_loop_enabled=true
	await RenderingServer.frame_post_draw
	var filename := OS.get_environment("REMOTE_CREW_SHOTS").path_join("%s_sees_%s_%s.png" % [_role,_other,tag])
	_ck(root.get_texture().get_image().save_png(filename)==OK,"shot "+tag)
	print(_role," SHOT ",filename)
	RenderingServer.render_loop_enabled=false

func _grip_error() -> float:
	var a := _avatar()
	if not is_instance_valid(a) or not is_instance_valid(a._carry):
		return INF
	var gear: Node3D = a._carry
	return a._hand_world(1).distance_to(gear.to_global(gear.grip()))

func _run() -> void:
	_role=OS.get_environment("REMOTE_CREW_ROLE")
	_other="guest" if _role=="host" else "host"
	_directory=OS.get_environment("REMOTE_CREW_SYNC")
	_baseline=OS.has_environment("REMOTE_CREW_BASELINE")
	_media=OS.has_environment("REMOTE_CREW_MEDIA")
	var port := int(OS.get_environment("REMOTE_CREW_PORT"))
	_main=load("res://Main.tscn").instantiate()
	root.add_child(_main)
	_main.set_physics_process(false)
	if OS.has_environment("REMOTE_CREW_SHOTS") and DisplayServer.get_name()!="headless":
		# Warm up real island shaders before opening either ENet connection,
		# so a first render cannot stall the server at the apex of a jump.
		var camera: Camera3D = _main.view_camera
		_main.trade_island.visible=true
		var shader_sun: DirectionalLight3D = _main.main_sun
		preload("res://gameplay/coast_light_profile.gd").configure_sun(shader_sun)
		shader_sun.shadow_enabled=true
		_main.trade_island.update_sun(shader_sun.global_basis.z)
		camera.environment=_main.trade_island.beach_environment
		camera.global_position=Vector3(3.60,1.9,-4.55)
		camera.look_at(Vector3(-.2,.8,-1.4))
		for i in 3: await RenderingServer.frame_post_draw
		_main.trade_island.visible=false
		RenderingServer.render_loop_enabled=false
	_session=_main.session
	physics_frame.connect(_step)
	if _role=="host":
		_session.open(true,"127.0.0.1",port,null,false,true)
		_mark("host_open")
	else:
		if not await _wait(func():return _seen("host_open"),24.0):
			printerr("No host process");quit(2);return
		_session.open(false,"127.0.0.1",port)
	var admitted := await _wait(func():return not _session.connecting and _session.positions.size()==2 and _main.deckhands.size()==1,16.0)
	_ck(admitted,"real ENet remote Main scene created")
	if not admitted:
		quit(2);return
	for id in _session.positions:
		if int(id)!=1:_guest_id=int(id)
	_ck(_avatar()._slot==(1 if _role=="host" else 0),"correct partner's model")
	await _barrier("admitted")

	await _fixture("flat",Vector2(-1.3,.42),Vector2(.68,.42),1)
	var before: float = _avatar().position.x
	_drive=Vector2(-.43,0) if _role=="host" else Vector2(.43,0)
	var walking := await _wait(func():return _avatar()._weight>.70 and absf(_avatar().position.x-before)>.16)
	_ck(walking,"walking pose follows real partner's motion")
	_drive=Vector2.ZERO
	await _barrier("before_fast")
	_drive=Vector2(-1,0) if _role=="host" else Vector2(1,0)
	var peak := 0.0
	for i in 37:
		await physics_frame
		if not _baseline:
			peak=maxf(peak,float(_avatar()._speed_weight))
	_ck(absf(_avatar().position.x-before)>.65,"fast step and host-authored travel")
	if not _baseline:
		_ck(peak>.42,"fast stride weight "+str(peak))
	_drive=Vector2.ZERO
	await _barrier("flat_complete")
	await _pause(.25) # allow the guest's last nonzero input to be superseded

	_ck(await _wait(func():return _avatar()._weight<.055),"stopping returns blend to idle")

	await _fixture("pier",Vector2(3.80,-2.91),Vector2(4.01,-2.93))
	await _barrier("before_ramp")
	_drive=Vector2(0,-.52)
	var worst := 0.0
	var samples := 0
	for tick in 46:
		await physics_frame
		var avatar := _avatar()
		if avatar.position.z < -3.2 and avatar.position.z > -3.60 and avatar._weight>.87:
			for leg in 2:
				var stance := fposmod(avatar._phase+.5*leg,1.0)<.5
				if stance:
					var v: Vector3 = avatar._feet[leg].to_global(Vector3(0,-.1,0))
					worst=maxf(worst,absf(v.y-Map.foot_y(Vector2(v.x,v.z))))
					samples+=1
	_drive=Vector2.ZERO
	_ck(samples>=3,"replicated real perched pier stance sampled")
	if not _baseline:
		_ck(worst<.013,"soles follow actual pier ramp, max "+str(worst))
	print(_role," REMOTE RAMP ",samples," samples, max error ",worst)
	await _barrier("ramp_complete")
	await _pause(.36)
	await _fixture("jump_spacing",Vector2(3.88,-3.11),Vector2(3.96,-5.24))
	await _barrier("jump_ready")

	var h := _avatar().position.y
	var facing := _avatar().rotation.y
	_session.jump_local()
	var jump := await _wait(func():return _avatar().position.y>h+.41 and _session.actor_airborne(_peer()))
	_ck(jump,"both peer views see authoritative jump")
	if jump:await _shoot("jump")
	var land := await _wait(func():return not _session.actor_airborne(_peer()))
	_ck(land,"both peer views receive landing")
	if land:
		# Measure the first actual pose evaluated against this received frame.
		_step()
		var avatar := _avatar()
		_ck(absf(angle_difference(avatar.rotation.y,facing))<.035,"in-place jump retains heading")
		var error := absf(avatar.position.y-_session.actor_foot_y(_peer()))
		print(_role," FIRST LANDED FRAME ROOT ERROR ",error)
		if not _baseline:_ck(error<.013,"authoritative landing settles without hovering")
	await _barrier("jump_complete")

	await _fixture("scoop",Vector2(-.74,-1.47),Vector2(.74,-1.47))
	var seen := _gesture_count()
	await _barrier("before_scoop")
	_session.interact_local(false)
	_ck(await _wait(func():return int(_session.cargo[1 if _role=="host" else 0])>0),"real E scoop changed both leads' cargo")
	if not _baseline:
		_ck(await _wait(func():return _gesture_count()==seen+1 and _avatar()._action_age>.22,1.3),"one confirmed scoop seen by other peer")
		_ck(is_instance_valid(_avatar()) and _avatar()._action==1 and _grip_error()<.002,"vessel stays in real fist during scoop")
		await _shoot("scoop")
		seen=_gesture_count()
	_session.interact_local(false) # already full; must NOT generate a gesture
	await _pause(.87)
	_ck(_baseline or (_gesture_count()==seen and is_instance_valid(_avatar()) and _avatar()._action==0),"full vessel repeat and duplicate state do not replay scoop")
	print(_role," ACTION SCOOP signaled=",_gesture_count()," cargo=",_session.cargo)
	await _barrier("scoop_complete")

	await _fixture("pour",Vector2(-2.39,-.30),Vector2(-1.54,-1.04))
	seen=_gesture_count()
	await _barrier("before_pour")
	_session.interact_local(false)
	_ck(await _wait(func():return int(_session.cargo[1 if _role=="host" else 0])==0 and _session.tank_units>0),"real E pour changed cargo and tank")
	if not _baseline:
		_ck(await _wait(func():return _gesture_count()==seen+1 and _avatar()._action_age>.24,1.3),"one confirmed pour seen by other peer")
		_ck(is_instance_valid(_avatar()) and _avatar()._action==2 and _grip_error()<.002,"vessel stays in real fist during pour")
		await _shoot("pour")
		seen=_gesture_count()
	_session.interact_local(false) # empty now, no effect
	await _pause(.90)
	_ck(_baseline or (_gesture_count()==seen and is_instance_valid(_avatar()) and _avatar()._action==0),"empty vessel repeat does not replay pour")
	await _barrier("pour_complete")

	seen=_gesture_count()
	await _fixture("tool_change",Vector2(-2.39,-.30),Vector2(-1.54,-1.04),2)
	_ck(_baseline or (_avatar()._carry._tier==(3 if _role=="host" else 2) and _gesture_count()==seen),
		"authoritative equipment change shows proper model without false swing")
	await _barrier("tool_complete")

	# Retain a confirmed volume across reconnect to catch treating initial state as motion.
	if _role=="host":
		_session.cargo = [1700,1230] # existing legitimate carry volume in join fixture
		_session._send_world(false)
	if not _baseline:await _pause(.12)
	await _barrier("before_reconnect")
	if _role=="guest":
		_session.close("")
		_mark("guest_closed")
		await _wait(func():return _seen("host_saw_close"))
		_session.open(false,"127.0.0.1",port)
	else:
		_ck(await _wait(func():return _seen("guest_closed") and _main.deckhands.is_empty()),"departed partner avatar removed")
		_mark("host_saw_close")
	var reconnect := await _wait(func():return not _session.connecting and _session.positions.size()==2 and _main.deckhands.size()==1,15.0)
	_ck(reconnect,"actual disconnection and rejoin completed")
	if reconnect:
		for id in _session.positions:
			if int(id)!=1:_guest_id=int(id)
		await _pause(.17)
		_ck(_baseline or (_gesture_count()==0 and _avatar()._carry._fill.visible),"loaded rejoin initializes prop but never replays")
		await _barrier("reconnected")
	print(_role," REMOTE CREW ENET checks=",_count," failures=",_failures.size()," baseline=",_baseline)
	for why in _failures:
		print(why)
	_session.close("")
	await _pause(.08)
	quit(0 if _failures.is_empty() else 1)
