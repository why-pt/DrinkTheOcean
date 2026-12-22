extends SceneTree
# Full scene key/eye smoke. Requires a display (software rendering suffices).
const S = preload("res://network/session.gd")
var errors: Array[String] = []
func _initialize() -> void: call_deferred("_run")
func ck(ok: bool, label: String) -> void:
	if not ok:
		errors.append(label)
		printerr(label)
func key(echo := false) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = KEY_SPACE
	press.pressed = true
	press.echo = echo
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	var release := InputEventKey.new()
	release.physical_keycode = KEY_SPACE
	Input.parse_input_event(release)
	Input.flush_buffered_events()
func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("trade_jump_input requires a display for pointer capture")
		quit(2)
		return
	var main = load("res://Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var host: S = main.session
	var port := int(OS.get_environment("GAME_TEST_PORT"))
	host.open(true, "127.0.0.1", port if port>0 else 35925, null, false, true)
	await process_frame
	ck(main.trade_active and host.peer!=null,"trade scene active")
	if host.peer:
		main.set_physics_process(false)
		host.set_physics_process(false)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		key(true)
		ck(not host.actor_airborne(1),"repeat key ignored")
		main.session_panel_open = true
		key()
		ck(not host.actor_airborne(1),"menu does not jump")
		main.session_panel_open = false
		key()
		ck(host.actor_airborne(1),"Space reached authoritative simulation")
		for i in 25:
			host._physics_process(1./60)
			main._physics_process(1./60)
		var below := S.OpenMap.foot_y(host.positions[1])
		ck(main.view_camera.position.y > below+1.65+.65,"camera follows actual jump")
		for i in 58:
			host._physics_process(1./60)
			main._physics_process(1./60)
		ck(absf(main.view_camera.position.y-below-1.65)<.002,"camera returns to standing eye level")
	host.close("")
	print("SPACE / FPS CAMERA errors=",errors)
	quit(0 if errors.is_empty() else 1)
