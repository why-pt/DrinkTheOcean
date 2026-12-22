extends SceneTree
# Comparable actual Main screenshots, no UI/reward state injected. This file
# runs unchanged against the old and new visual projects.
const Session = preload("res://network/session.gd")
const Postcard = preload("res://economy/isle_photo_postcard.gd")
const Map = preload("res://gameplay/open_map.gd")
var folder := ""
var modern := false
var failures := PackedStringArray()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	modern = args[1] == "modern"
	RenderingServer.render_loop_enabled = false
	var game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	var host: Session = game.session
	host.set_physics_process(false)
	var port := int(args[2])
	host.open(true, "127.0.0.1", port, null, false, true, true)
	var guest_root := Node.new()
	guest_root.name = "ObserverPeer"
	root.add_child(guest_root)
	set_multiplayer(SceneMultiplayer.new(), guest_root.get_path())
	var remote_main := Node3D.new()
	remote_main.name = game.name
	guest_root.add_child(remote_main)
	var guest := Session.new()
	guest.name = "Session"
	remote_main.add_child(guest)
	guest.set_physics_process(false)
	guest.open(false,"127.0.0.1",port)
	_check(await _wait_until(func():return host.positions.size() == 2 and guest.postcard_is_available()),"native fixture real ENet admission")
	if host.positions.size() != 2:
		quit(2)
		return
	var remote_id := guest.multiplayer.get_unique_id()
	# Match the held bucket and the partner's coconut across both versions.
	host.buckets = [true,false]
	host.trade_tool_tiers = [1,0]
	host.cargo = [1425,275]
	host.event_seed = 193314
	host.positions[remote_id] = Vector2(32.0,45.0)
	var stand: Vector2 = Postcard.STANDS[0]
	_place(game,host,stand,_direction(0).rotated(Vector3.UP,0.40))
	await process_frame
	await _snap("01_aim")
	_press(true)
	await create_timer(.37).timeout
	_check(host.postcard_mask()==0 and game.trade_vessel.bucket.visible, "off-angle hold never confirms or displaces bucket")
	if modern:
		_check(game.postcard_markers._glint_started[0]<0 and game.postcard_hud._flash_until==0, "no off-angle flash or prop cue")
	_press(false)
	_place(game,host,stand,_direction(0))
	await process_frame
	_press(true)
	await create_timer(.43).timeout
	_check(host.postcard_mask()==0 and host.postcard_progress_local(0)>0, "partial exposure is visible without confirmation")
	await _snap("02_focus")
	_check(await _wait_until(func():return host.postcard_mask()==1),"local shutter accepted exact frame")
	await _snap("03_local_confirmed")
	_press(false)
	_check(host.cargo==[1425,275] and game.trade_vessel.bucket.visible, "confirmed local frame never changes hands/equipment/cargo")
	if modern:
		_check(game.postcard_hud._toast.text.contains("Кадр принят") and game.postcard_hud._receipt_subtitle.text=="Сломанный причал",
			"acknowledged local frame owns short readable receipt")

	var stand_b: Vector2 = Postcard.STANDS[1]
	var aim := (Vector2(Postcard.SUBJECTS[1])-stand_b).normalized()
	var observer := stand_b - aim*2.35 + aim.orthogonal()*2.75
	var camera_target := stand_b + aim.orthogonal()*0.66
	var towards := Vector3(camera_target.x-observer.x,Map.foot_y(camera_target)-Map.foot_y(observer)-0.58,camera_target.y-observer.y).normalized()
	host.positions[remote_id]=stand_b
	host.directions[remote_id]=Vector2(aim.x,aim.y)
	_place(game,host,observer,towards)
	# Relax the existing interpolation before shooting frame 2.
	await create_timer(.43).timeout
	await _snap("04_partner_before")
	for i in 16:
		guest.postcard_sample_local(1,_direction(1))
		await create_timer(.098).timeout
		if host.postcard_mask()==3:
			break
	_check(host.postcard_mask()==3 and host.tokens==6*Session.TradeRules.SUBUNITS_PER_TOKEN,
		"partner actually completes the postcard, no visual test injection")
	await _snap("05_partner_confirmed")
	_check(host.cargo==[1425,275] and game.trade_vessel.bucket.visible, "co-op shot preserves player's existing tools and volume")
	if modern:
		_check(game.postcard_hud._flash_until==0 or game.postcard_hud._flash_until<Time.get_ticks_msec(), "partner taking distant frame never flashes local screen")
		_check(game.postcard_markers._last_mask==3 and game.postcard_markers._plates[1].text=="КАДР ПРИНЯТ","partner sees authoritative physical plate")
		await create_timer(.48).timeout
		_check(not game.postcard_markers._glints[1].visible, "physical optical click ends quickly")
		game.postcard_markers.apply_state(false,3)
		game.postcard_markers.apply_state(true,3)
		_check(not game.postcard_markers._glints[1].visible, "saved or rejoined postcard never replays shutter")
	guest.close("")
	host.close("")
	if failures.is_empty():
		print("PHOTO VISUAL ", args[1], " PASS: focus / confirmed local / real partner / unchanged tools")
	else:
		printerr("PHOTO VISUAL ",args[1]," FAIL: ",failures)
	quit(0 if failures.is_empty() else 1)

func _direction(site: int) -> Vector3:
	var at: Vector2 = Postcard.STANDS[site]
	return (Postcard.target(site)-Postcard.player_eye(at,Map.foot_y(at))).normalized()

func _place(game: Node, session: Session, at: Vector2, d: Vector3) -> void:
	session.positions[1]=at
	game.view_camera.global_position=Postcard.player_eye(at,Map.foot_y(at))
	game.yaw=atan2(-d.x,-d.z)
	game.pitch=asin(d.y)
	game.view_camera.rotation=Vector3(game.pitch,game.yaw,0)
	session.changed.emit()
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _press(down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode=KEY_C
	event.keycode=KEY_C
	event.pressed=down
	root.push_input(event)

func _snap(name: String) -> void:
	await process_frame
	RenderingServer.force_draw(false,0.0)
	var bitmap := root.get_texture().get_image()
	if bitmap == null or bitmap.is_empty():
		_check(false,"has real viewport image " + name)
		return
	var result := bitmap.save_png(folder.path_join(name+".png"))
	_check(result==OK,"writes real viewport image "+name)
	print(name," ",bitmap.get_width(),"×",bitmap.get_height())

func _wait_until(condition: Callable) -> bool:
	for i in 95:
		if condition.call():
			return true
		await create_timer(0.018).timeout
	return false

func _check(success: bool, label: String) -> void:
	if not success:
		failures.append(label)
