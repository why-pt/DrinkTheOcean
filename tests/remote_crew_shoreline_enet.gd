extends SceneTree
# Run in TWO actual Godot processes with isolated XDG dirs and the same
# REMOTE_CREW_SYNC. Files are only test barriers, never gameplay transport.
const Session = preload("res://network/session.gd")
const Map = preload("res://gameplay/open_map.gd")
const Shore = preload("res://gameplay/shore_intake_geometry.gd")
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
	var target := Vector2(avatar.position.x,avatar.position.z)
	var separation := at.distance_to(target)
	if separation < 1.68:
		# Framing only: backed-away QA camera of this actual ENet peer.
		at += target.direction_to(at)*(1.80-separation) + Vector2(0,.71)
	camera.global_position=Vector3(at.x,maxf(mine,Map.ground_y(at))+1.65,at.y)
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

	# Old static point and correctly aligned but dry shore are distinct
	# rejected inputs: both commands go through the ordinary E RPC.
	await _fixture("old_intake",Vector2(-.42,-1.80),Vector2(.42,-1.80),1)
	await _barrier("old_ready")
	var seen := _gesture_count()
	_session.interact_local(false)
	await _pause(.45)
	_ck(_session.cargo == [0,0] and _gesture_count()==seen,"old DRINK_AT is dry for Trade E on both sides")
	await _barrier("old_done")
	var dry_a := Vector2(Shore.CENTER_X-.36,Shore.NORTH_LIMIT+.23)
	var dry_b := Vector2(Shore.CENTER_X+.36,Shore.NORTH_LIMIT+.23)
	await _fixture("dry_shore",dry_a,dry_b)
	await _barrier("dry_ready")
	_session.interact_local(false)
	await _pause(.45)
	_ck(_session.cargo == [0,0] and _gesture_count()==seen,"bank test refuses an E without water in reach")
	await _barrier("dry_done")

	var z := _session._local_water_surface()
	var a := Shore.edge_at_x(Shore.CENTER_X-.40,z)+Vector2(0,.27)
	var b := Shore.edge_at_x(Shore.CENTER_X+.40,z)+Vector2(0,.27)
	await _fixture("moving_edge",a,b)
	await _barrier("edge_air_ready")
	_session.jump_local()
	var actual := _session.multiplayer.get_unique_id()
	_ck(await _wait(func():return _session.actor_airborne(actual),1.0),"actor is airborne according to ENet")
	_session.interact_local(false)
	await _pause(.20)
	_ck(_session.cargo == [0,0] and _gesture_count()==seen,"airborne E cannot scoop or animate")
	await _wait(func():return not _session.actor_airborne(actual))
	await _barrier("grounded_edge_ready")
	var own: Vector2 = _session.positions[actual]
	var accept := _session.trade_intake_probe(own,_session.slot(actual))
	_ck(bool(accept.ok),"current moving shoreline admits actual grounded position")
	_session.interact_local(false)
	_ck(await _wait(func():return _session.cargo == [500,3000]),"both real E commits change only the admitted player's bucket")
	_ck(await _wait(func():return _gesture_count()==seen+1 and _avatar()._action_age>.22,1.3),
		"partner sees exactly one accepted shoreline scoop")
	var avatar := _avatar()
	_ck(avatar._action==1 and _grip_error()<.002,"shoreline snapshot carries the real grip and active dip")
	var aim: Vector2 = avatar._action_target
	_ck(aim.is_finite() and absf(aim.x-Shore.CENTER_X)<=Shore.HALF_WIDTH
		and aim.y<Shore.NORTH_LIMIT,"both avatars aim toward the confirmed wet edge, not old drink anchor")
	await _shoot("shore_scoop")
	_session.interact_local(false)
	await _pause(.85)
	_ck(_gesture_count()==seen+1 and _avatar()._action==0,"full scoop repeats do not create a ghost gesture")
	await _barrier("wet_done")
	print(_role," LIVE SHORE E WITH REMOTE CREW checks=",_count," failures=",_failures.size()," edge=",aim)
	for why in _failures:
		print(why)

	_session.close("")
	await _pause(.08)
	quit(0 if _failures.is_empty() else 1)
