extends SceneTree
# Drive the same root Window signal as close / Alt+F4. Never reads the player's saves.
const Catalog = preload("res://saves/world_catalog.gd")
const Store = preload("res://saves/world_store.gd")
var failures := 0

func _initialize() -> void:
	test.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func test() -> void:
	var fixture := "user://window_exit_%s_%s" % [OS.get_process_id(), Time.get_ticks_usec()]
	check(DirAccess.make_dir_recursive_absolute(fixture) == OK, "isolated fixture")
	var catalog = Catalog.new(fixture)
	var main = load("res://Main.tscn").instantiate()
	main._world_catalog = catalog
	root.add_child(main)
	var session = main.session
	var scenario := "normal" if OS.get_cmdline_user_args().is_empty() else OS.get_cmdline_user_args()[0]
	if scenario == "lobby":
		root.close_requested.emit()
		root.close_requested.emit()
		check(main._close_accepted and catalog.scan(session.START_WATER).entries.is_empty(), "menu quits without inventing a world")
		print("MENU_EXIT failures=", failures)
		quit(1 if failures else 0)
		return
	main.lobby.create_requested.emit(0, 1, 32500 + (OS.get_process_id() % 16000))
	if session.peer == null:
		printerr("FAIL: real menu did not create an island")
		quit(1)
		return
	var readback = Store.new(catalog.prefix(0))
	var before = readback.load_latest(session.START_WATER)
	# Real continuous state advances between two economy-triggered autosaves.
	# Advancing clock directly avoids waiting or accidentally triggering an economic event.
	session._day_clock.tick_host(3.0, false)
	var wanted: int = session.day_clock_save_ms()
	check(wanted > int(before.day_clock_ms), "clock actually advanced")
	if scenario == "failed_write":
		# Block only the next fixture temp path, not either good on-disk snapshot.
		var temp: String = readback._path((readback.revision + 1) % 2) + ".tmp"
		var previous_hash := FileAccess.get_sha256(readback._path(readback.revision % 2))
		check(DirAccess.make_dir_absolute(temp) == OK, "block next write")
		root.close_requested.emit()
		check(not main._close_accepted and session.peer != null and session.store != null, "failed close keeps world active")
		check(is_instance_valid(main._exit_warning) and main._exit_warning.visible, "offered explicit choice without discarding")
		check(readback.load_latest(session.START_WATER).revision == before.revision, "old revision still readable")
		check(FileAccess.get_sha256(readback._path(readback.revision % 2)) == previous_hash, "alternate snapshot is untouched")
		root.close_requested.emit()
		check(not main._close_accepted, "repeated close not a destructive confirmation")
		if is_instance_valid(main._exit_warning):
			main._exit_warning.hide()
		check(DirAccess.remove_absolute(temp) == OK, "unblock next write")
	root.close_requested.emit()
	root.close_requested.emit()
	var after = readback.load_latest(session.START_WATER)
	print("CLOSE_SAVE before=", before.day_clock_ms, " wanted=", wanted, " after=", after.day_clock_ms, " revisions=", before.revision, "/", after.revision)
	check(int(after.day_clock_ms) == wanted, "clock survives OS window close")
	check(int(after.revision) == int(before.revision) + 1, "exactly one final checkpoint")
	quit(1 if failures else 0)
