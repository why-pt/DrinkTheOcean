extends SceneTree
# Automated Main/UI integration test; all world files stay in a unique fixture directory.
const Catalog = preload("res://saves/world_catalog.gd")
const Session = preload("res://network/session.gd")
var failures := 0
var checks := 0
var path: String

func _require(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(960,640)
	path = "user://world_lobby_fixture_%s_%s" % [OS.get_process_id(), Time.get_ticks_usec()]
	_require(DirAccess.make_dir_recursive_absolute(path) == OK, "create isolated save fixture")
	var catalog := Catalog.new(path)
	var main = load("res://Main.tscn").instantiate()
	main._world_catalog = catalog
	root.add_child(main)
	var session = main.session
	for id in 3:
		session.open(true, "", 32000 + (OS.get_process_id() % 16000) + id,
			Session.WorldStore.new(catalog.prefix(id)), false, false)
		_require(session.peer != null, "seed legacy world_%d" % (id + 1))
		session.water = 899 - id
		session.close("Сеанс закрыт.")
	var original_files := {}
	for id in 3:
		var file := Session.WorldStore.new(catalog.prefix(id))._path(0)
		original_files[file] = FileAccess.get_sha256(file)
	_require(catalog.scan(Session.START_WATER).next_id == 3, "world_4 is offered with all legacy slots occupied")
	# Show the real menu entry and use exactly the same submission callback as Enter.
	main._refresh_lobby_slots()
	main.lobby._tabs.current_tab = 0
	await process_frame
	await process_frame
	_require(root.get_visible_rect().size == Vector2(960,640), "960×640 layout fixture")
	_require(main.lobby._new_title.has_focus(), "create chooses input keyboard focus")
	_require(not main.lobby._create.disabled, "create remains enabled after world_1..3")
	_require(main.lobby._new_title.placeholder_text == "Остров №4", "next world has a descriptive placeholder")
	main.lobby._new_title.text = "  Солнечная бухта  "
	main.lobby._new_title.text_submitted.emit(main.lobby._new_title.text)
	_require(session.peer != null and session.trade_mode and session.store.prefix == catalog.prefix(3), "Main opens named world_4")
	_require(catalog.title(3) == "Солнечная бухта", "persistent normalized Cyrillic name")
	session.tank_units = 500
	session.close("Сеанс закрыт.")
	main._refresh_lobby_slots()
	for file: String in original_files:
		_require(FileAccess.get_sha256(file) == original_files[file], "legacy save untouched " + file.get_file())
	var fourth: int = main.lobby._old_slot.get_item_index(3)
	_require(fourth >= 0 and "Солнечная бухта" in main.lobby._old_slot.get_item_text(fourth), "real save appears in Continue")
	main.lobby._tabs.current_tab = 1
	main.lobby._old_slot.select(fourth)
	main.lobby._resume.pressed.emit()
	_require(session.peer != null and session.trade_mode and session.tank_units == 500, "resume loads saved gameplay state")
	session.close("Сеанс закрыт.")
	main.lobby._old_slot.select(main.lobby._old_slot.get_item_index(1))
	main.lobby._resume.pressed.emit()
	_require(session.peer != null and not session.trade_mode and session.water == 898, "world_2 is preserved and still resumable")
	session.close("Сеанс закрыт.")
	main._refresh_lobby_slots()
	var interrupted := catalog.prefix(4) + ".0.save.tmp"
	var corrupt := catalog.prefix(5) + ".1.save"
	FileAccess.open(interrupted,FileAccess.WRITE).store_string("interrupted")
	FileAccess.open(corrupt,FileAccess.WRITE).store_string("not a save")
	main.lobby.pending_world_name = "Попытка с устаревшим списком"
	main.lobby.create_requested.emit(4,1,24567)
	_require(session.peer == null and FileAccess.get_file_as_string(interrupted) == "interrupted", "stale create cannot overwrite an interrupted save")
	_require(main.lobby._next_id == 6, "skips both interrupted and damaged paths")
	_require(main.lobby._old_slot.is_item_disabled(main.lobby._old_slot.get_item_index(5)), "damaged world is shown but cannot be resumed")
	main.lobby.set_room_available(true)
	for tab in range(4):
		main.lobby._tabs.current_tab = tab
		await process_frame
		await process_frame
		_check_bounds(main.lobby, get_root().get_visible_rect())
	_require(main.lobby._room_title.visible and not main.lobby._room_go.disabled, "room create still accepts new named world after legacy slots fill")
	main.lobby._room_choice.select(1)
	main.lobby._room_choice.item_selected.emit(1)
	_require(main.lobby._room_slot.visible and main.lobby._room_slot.get_item_index(3) >= 0, "room resume can select named save")
	main.lobby._room_choice.select(2)
	main.lobby._room_choice.item_selected.emit(2)
	main.lobby._room_input.text = "ABCD-EFGH"
	main.lobby._room_input.text_changed.emit(main.lobby._room_input.text)
	_require(not main.lobby._room_go.disabled and main.lobby._room_input.visible, "room guest input still works")
	print("NAMED_ISLAND_LOBBY checks=%d failures=%d" % [checks,failures])
	quit(1 if failures else 0)

func _check_bounds(node: Node, bounds: Rect2) -> void:
	if node is Control and node.is_visible_in_tree() and node.size.x > 0 and node.size.y > 0:
		_require(bounds.grow(2).encloses(node.get_global_rect()), "visible control inside window: %s %s vs %s" % [node.name,node.get_global_rect(),bounds])
	for child in node.get_children():
		_check_bounds(child, bounds)
