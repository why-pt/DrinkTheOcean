extends SceneTree

const Session = preload("res://network/session.gd")
var failed := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var prefix := "user://test_world_%s_%s" % [OS.get_process_id(), Time.get_ticks_usec()]
	var session := Session.new()
	root.add_child(session)
	var store := Session.WorldStore.new(prefix)
	session.open(true, "", 35469, store)
	_expect(session.peer != null and store.occupied(), "создание мира")
	if session.peer:
		session.interact_local()
		session.cups[1] = true
		session.fullness[1] = 3
		session.pump_built = true
		session.buckets[1] = true
		session.cargo[1] = 4
		session.close("")
		session.open(true, "", 35469, Session.WorldStore.new(prefix))
		_expect(session.peer == null, "защита занятого слота")
		session.open(true, "", 35469, Session.WorldStore.new(prefix), true)
		_expect(session.water == 999 and session.tokens == 1, "остаток и жетоны")
		_expect(session.pump_built, "построенный насос")
		_expect(session.buckets == [false, true] and session.cargo == [0, 4], "груз гостя")
		_expect(session.fullness == [1, 3] and session.cups == [false, true], "личный прогресс обоих")
		session.close("")
		var saved := store.load_latest(Session.START_WATER)
		var latest := store._path(store.revision % 2)
		var file := FileAccess.open(latest, FileAccess.WRITE)
		file.store_var({"version": 77})
		file.close()
		var backup := store.load_latest(Session.START_WATER)
		_expect(backup.get("revision") == saved.revision - 1 and backup.get("cups") == [false, true], "резервная копия")
	for i in 2:
		if FileAccess.file_exists(store._path(i)):
			DirAccess.remove_absolute(store._path(i))
	if not failed:
		print("WORLD SAVE PASS")
	quit(1 if failed else 0)

func _expect(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		printerr("Ошибка сохранения: ", label)
