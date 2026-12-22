extends SceneTree

var playing_host := false

func _initialize() -> void:
	call_deferred("_run")

func _require(condition: bool, label: String) -> bool:
	if not condition:
		printerr("ROOM E2E FAIL: ", label)
		quit(1)
	return condition

func _wait_until(check: Callable, count: int = 480) -> bool:
	for i in count:
		if check.call():
			return true
		await create_timer(0.025).timeout
	return false

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not _require(not args.is_empty(), "host or guest/code mode"):
		return
	playing_host = args[0] == "host"
	ProjectSettings.set_setting("network/rooms/local_port", 44165)
	var main = load("res://Main.tscn").instantiate()
	root.add_child(main)
	main.room_tunnel.room_created.connect(func(code: String): print("ROOM_CODE=", code))
	if playing_host:
		main.lobby.room_host_requested.emit(0, true, false)
	else:
		main.lobby.room_join_requested.emit(args[1])
	var s = main.session
	if not _require(await _wait_until(func(): return s.trade_mode and s.positions.size() == 2 and not s.connecting), "both players admitted to one trade world"):
		return
	if not _require(main.trade_active and not main.lobby.visible, "playing trade or waiting unexpectedly"):
		return
	print("ROOM_PLAYING ", "host" if playing_host else "guest")
	if playing_host:
		s.tank_units = 500
		s._send_world()
		if not _require(await _wait_until(func(): return not s.peer and main.lobby.visible), "room closes to lobby when guest leaves"):
			return
	else:
		if not _require(await _wait_until(func(): return s.tank_units == 500), "host state replicated"):
			return
		main._cancel_code_room()
	print("ROOM_E2E_PASS")
	quit()
