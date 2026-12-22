extends SceneTree
# Main.tscn, real C input, native window capture. Run without --headless.
const Session = preload("res://network/session.gd")
const Postcard = preload("res://economy/isle_photo_postcard.gd")
const Map = preload("res://gameplay/open_map.gd")
const Token := Session.TradeRules.SUBUNITS_PER_TOKEN
var errors := PackedStringArray()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP photo Main: OS capture required")
		quit(0)
		return
	RenderingServer.render_loop_enabled = false
	var game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	var session: Session = game.session
	session.set_physics_process(false)
	var port := int(OS.get_environment("EVREI_TEST_PORT"))
	if port <= 0:
		port = 43752
	var store := Session.WorldStore.new("user://postcard_main_%s" % OS.get_process_id())
	session.open(true, "127.0.0.1", port, store, false, true, true)
	if session.peer == null:
		quit(2)
		return
	await process_frame
	_place(game,session,0,false)
	await process_frame
	_press(true)
	await create_timer(1.24).timeout
	_press(false)
	_check(session.postcard_mask()==0 and game.postcard_hud.visible, "wrong aim at actual marked station explains focus and earns nothing")
	_place(game,session,0,true)
	await process_frame
	_press(true)
	await create_timer(0.43).timeout
	_press(false)
	_check(session.postcard_mask()==0, "C release breaks partial real exposure")
	_press(true)
	await create_timer(1.42).timeout
	_press(false)
	_check(session.postcard_mask()==1 and session.tokens==0, "real Main C/C release takes first solo photo without payout")
	_check(game.postcard_markers.visible and game.postcard_hud.visible, "actual markers and HUD shown")
	session.close("")
	session.open(true,"127.0.0.1",int(OS.get_environment("EVREI_TEST_SECOND_PORT")),store,true,false,true)
	_check(session.peer != null and session.postcard_mask()==1 and session.tokens==0, "first solo frame restored on resume")
	_place(game,session,1,true)
	await process_frame
	_press(true)
	await create_timer(1.42).timeout
	_press(false)
	_check(session.postcard_mask()==3 and session.tokens==6*Token and game.postcard_hud._toast.text.contains("+6"),
		"second photo shows completed postcard and whole reward")
	_check(store.load_latest(Session.START_WATER).postcard_mask==3, "completed photo state persisted")
	session.close("")
	if errors.is_empty():
		print("PHOTO MAIN PASS: actual C, incorrect aim, release, sole player, save/reload and +6")
	else:
		printerr("PHOTO MAIN FAIL: ",errors)
	quit(0 if errors.is_empty() else 1)

func _place(game: Node, session: Session, site: int, aimed: bool) -> void:
	var at: Vector2 = Postcard.STANDS[site]
	var eye := Postcard.player_eye(at,Map.foot_y(at))
	var look := (Postcard.target(site)-eye).normalized()
	if not aimed:
		look = -look
	session.positions[1] = at
	game.view_camera.global_position = eye
	game.yaw = atan2(-look.x,-look.z)
	game.pitch = asin(look.y)
	game.view_camera.rotation = Vector3(game.pitch,game.yaw,0)
	session.changed.emit()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _press(down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_C
	event.keycode = KEY_C
	event.pressed = down
	root.push_input(event)

func _check(condition: bool, label: String) -> void:
	if not condition:
		errors.append(label)
