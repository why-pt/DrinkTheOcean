extends SceneTree

const Store = preload("res://saves/world_store.gd")
const Session = preload("res://network/session.gd")
var failures := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func _require(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)

func _write(store: RefCounted, copy: int, state: Dictionary) -> void:
	var target: String = store._legacy_path(copy) if int(state.version)<21 else (store._v21_path(copy) if int(state.version)==21 else (store._v22_path(copy) if int(state.version)==22 else store._path(copy)))
	var file := FileAccess.open(target, FileAccess.WRITE)
	file.store_var(state)
	file.close()

func _run() -> void:
	var prefix := "user://trade_migration_%d" % OS.get_process_id()
	var store := Store.new(prefix)
	var classic := {"version":4, "revision":7, "water":999, "tokens":1, "pump_built":true, "guest_profile":"", "fullness":[1,2], "cups":[false,true], "buckets":[false,true], "cargo":[0,4]}
	_write(store, 0, classic)
	var old := classic.duplicate(true)
	old.merge({"version":5, "revision":8, "water":838, "tokens":42, "trade_mode":true, "tank_units":26, "tank_level":1, "register_tokens":40, "served_count":90, "cargo":[1,5]}, true)
	var invalid := old.duplicate(true)
	invalid.revision = 15
	invalid.water = 1001
	_write(store, 1, invalid)
	var loaded := store.load_latest(1000)
	_require(loaded.revision == 7 and loaded.water == 999 and loaded.tokens == 1 and loaded.cargo == [0,4] and loaded.trade_quota_ml == 0, "valid classic fallback remains in native units")
	_write(store, 1, old)
	loaded = store.load_latest(1000)
	_require(loaded.revision == 8 and loaded.water == 419000 and loaded.tokens == 420000 and loaded.tank_units == 13000 and loaded.register_tokens == 400000 and loaded.cargo == [500,2500], "legacy trade quantities")
	_require(loaded.trade_quota_ml == 500000 and loaded.register_level == 0 and loaded.intro_grant_paid and not loaded.trade_intro_enabled, "legacy quota and no replayed grant")
	_require(loaded.ocean_used_km3 == 0 and loaded.ocean_used_ml == 81000, "v5 draw seeds global progress without double-counting tank and cargo")
	var normalized := loaded.duplicate(true)
	for version in [6, 7]:
		var later := normalized.duplicate(true)
		later.version = version
		later.water = 37000
		later.trade_quota_ml = 120000
		later.trade_intro_enabled = true
		later.tank_units = 3000
		later.tank_level = 0
		later.register_tokens = 20000
		later.erase("ocean_used_km3")
		later.erase("ocean_used_ml")
		_write(store, 1, later)
		loaded = store.load_latest(1000)
		_require(loaded.ocean_used_km3 == 0 and loaded.ocean_used_ml == 83000 and loaded.tank_units == 3000, "v%d local draw seeds global progress exactly" % version)
	_write(store, 1, old)
	var session := Session.new()
	root.add_child(session)
	var port := int(OS.get_environment("GAME_TEST_PORT")) if OS.has_environment("GAME_TEST_PORT") else 36000 + OS.get_process_id() % 8000
	session.open(true, "127.0.0.1", port, store, true)
	_require(session.peer != null and session.water == 419000 and session.tokens == 420000 and session.register_tokens == 400000 and session.served_count == 90, "session resumes old trade")
	if session.peer:
		var retreat:=session.trade_sea_drawdown_m()
		_require(absf(retreat-Session.SeaLevel.drawdown_m(0,81000))<.000001 and retreat>0.0, "legacy migrated volume drives coast without new save field")
		session.close("")
		loaded = store.load_latest(1000)
		_require(loaded.version == Store.CURRENT_VERSION and loaded.hand_layout == PackedByteArray([1,1,0,0,0,0,1,1,0,0,0,0]) and loaded.plot_lots == [0,0,0] and loaded.survey_mask == 0 and loaded.courier_done == 0 and loaded.market.stall == 0 and loaded.market.route == -1 and loaded.trade_tool_tiers == [0, 1] and loaded.revision == 9 and loaded.register_tokens == 400000 and loaded.water == 419000 and loaded.ocean_used_ml == 81000, "revision preserved and no double conversion after save")
	for i in 2:
		DirAccess.remove_absolute(store._path(i))
	if failures.is_empty():
		print("TRADE SAVE MIGRATION PASS")
	else:
		printerr("TRADE SAVE MIGRATION FAIL: ", failures)
	quit(0 if failures.is_empty() else 1)
