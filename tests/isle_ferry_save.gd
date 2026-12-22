extends SceneTree
# Actual WorldStore files and authority Session resume. Run with a fresh
# XDG_DATA_HOME and set EVREI_TEST_PORT if the default is already occupied.
const Cycle = preload("res://economy/isle_ferry_cycle.gd")
const Ferry = preload("res://economy/isle_resident_ferry.gd")
const Store = preload("res://saves/world_store.gd")
const Session = preload("res://network/session.gd")
const CITY := {"port":10, "beach":10, "cabins":10}
const SHIP := 10
var issues := PackedStringArray()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var prefix := "user://ferry_save_fixture_%d" % OS.get_process_id()
	var port := int(OS.get_environment("EVREI_TEST_PORT"))
	if port <= 0:
		port = 43397
	var host := Session.new()
	host.name = "Session"
	root.add_child(host)
	host.set_physics_process(false)
	var store := Store.new(prefix)
	host.open(true, "127.0.0.1", port, store, false, true, true)
	if host.peer == null:
		printerr("Cannot open fixture game")
		quit(2)
		return
	host.tourism = CITY.duplicate()
	host.resident_ship_level = SHIP
	host.survey_mask = 15
	host.plot_lots = [2,3,4]
	host.tokens = 87501
	host._tick_resident_ferry(1.0)
	_check(host.ferry_cycle.phase == Cycle.APPROACH and host.ferry_cycle.boat.size() == 20,
		"first real departure brought the maximum twenty riders")
	_check(store.save_world(host), "save underway")
	_expect_equal(store, host, "exact approach remaining, serial, manifest and clock")
	var till_berth := int(host.ferry_cycle.left_ms)
	host._tick_resident_ferry((till_berth + 570) / 1000.0)
	_check(host.ferry_cycle.phase == Cycle.AT_BERTH and host.residents.is_empty(),
		"berth saves riders before disembark")
	var berthed := host.ferry_cycle.duplicate(true)
	host.close("")
	host.open(true, "127.0.0.1", port + 1, store, true, false, true)
	_check(host.peer != null and host.ferry_cycle == berthed, "host resumes same berth phase and ages no clocks offline")
	if host.ferry_cycle != berthed:
		_finish()
		return
	host._tick_resident_ferry((int(berthed.left_ms) + 1630) / 1000.0)
	_check(host.ferry_cycle.phase == Cycle.UNLOADING and host.ferry_cycle.boat.is_empty()
		and host.ferry_cycle.checkin.size() == 20 and host.residents.is_empty(),
		"same manifest disembarks exactly once and joins check-in")
	var unloading := host.ferry_cycle.duplicate(true)
	_check(unloading.checkin[0].walk_ms == Cycle.WALK_TO_CHECKIN_MS - 1630,
		"walk remaining survives as game milliseconds, not a cosmetic timer")
	host.close("")
	host.open(true, "127.0.0.1", port + 2, store, true, false, true)
	_check(host.peer != null and host.ferry_cycle == unloading, "host restores unloading and all walk_ms")
	# After one admission, close once more to test commit coupling: the
	# resident already placed must not also survive as a pending ticket.
	host._tick_resident_ferry((int(unloading.checkin[0].walk_ms) + Cycle.ACCEPT_MS + 75) / 1000.0)
	_check(host.residents.size() == 1 and host.ferry_cycle.checkin.size() == 19
		and host.ferry_cycle.checkin[0].id == 1, "first ticket consumed exactly once on settlement")
	var enrolling := host.ferry_cycle.duplicate(true)
	var first_style := int(host.residents[0]) if not host.residents.is_empty() else -1
	host.close("")
	host.open(true, "127.0.0.1", port + 3, store, true, false, true)
	_check(host.peer != null and host.residents == [first_style] and host.ferry_cycle == enrolling,
		"already settled person and remaining queue restore atomically")
	for i in 4:
		host._tick_resident_ferry(60.0)
	_check(host.residents.size() == Ferry.MAX_RESIDENTS and host.ferry_cycle.checkin.is_empty()
		and host.ferry_cycle.boat.is_empty() and host.ferry_cycle.serial == 30,
		"eventual exactly 30 residents, no duplicates, no lost passengers")
	var settled := store.load_latest(Session.START_WATER)
	_check(settled.residents.size() == 30 and settled.plot_lots == [2,3,4] and settled.tokens == 87501,
		"real check-in commit kept settled residents, lots and fractional funds")
	_check_corruption(store, host)
	_check_legacy(settled, prefix)
	_check_max(_save_fixture_state(), host, prefix)
	host.close("")
	_finish()

func _expect_equal(store: Store, host: Session, label: String) -> void:
	var state := store.load_latest(Session.START_WATER)
	var restored := Cycle.recover(state.get("ferry_state"), host.residents.size(), host.tourism, host.resident_ship_level)
	_check(restored == host.ferry_cycle, label)

func _check_corruption(store: Store, host: Session) -> void:
	var good := store.load_latest(Session.START_WATER)
	var alternate := Store.new("user://ferry_corruption_fixture_%d" % OS.get_process_id())
	_write(alternate, 0, good)
	var bad := good.duplicate(true)
	bad.revision = int(good.revision) + 1
	bad.ferry_state["phase"] = 99
	_write(alternate, 1, bad)
	_check(alternate.load_latest(Session.START_WATER).get("revision") == good.revision,
		"malformed latest phase falls back to prior valid alternating save")
	for corruption in ["slot", "duplicate", "style", "walk", "clock", "size", "strides", "serial", "order"]:
		var raw := _save_fixture_state()
		var packed := Cycle.encode_state(raw, 0, CITY, SHIP)
		var row: PackedInt32Array = packed.checkin
		match corruption:
			"slot": row[1] = 20
			"duplicate": row[5] = row[0]
			"style": row[2] = 10
			"walk": row[4] = Cycle.WALK_TO_CHECKIN_MS + 9000
			"clock": packed.left_ms = 0
			"size": packed.total_ms = 7
			"strides": row.resize(row.size()-1)
			"serial": packed.serial = 2147483647
			"order": row[0] = 3
		packed.checkin = row
		_check(Cycle.decode_state(packed, 0, CITY, SHIP).is_empty(), "reject corrupted %s" % corruption)
	var capacity_record := Cycle.encode_state(_save_fixture_state(), 0, CITY, SHIP)
	_check(Cycle.decode_state(capacity_record, 1, CITY, SHIP).is_empty(), "cannot retain more pending plus occupied than beds")
	var wrong_types := capacity_record.duplicate(true)
	wrong_types.checkin = Array(capacity_record.checkin)
	_check(Cycle.decode_state(wrong_types, 0, CITY, SHIP).is_empty(), "ordinary array cannot substitute for packed ticket schema")
	# Duplicate across both containers while keeping all IDs otherwise in range.
	var both := Cycle.start()
	both.phase = Cycle.APPROACH
	both.total_ms = Cycle.APPROACH_MIN_MS
	both.left_ms = Cycle.APPROACH_MIN_MS
	both.trip = 2
	both.serial = 2
	both.boat = [{"id":1,"slot":0,"style":4}]
	both.checkin = [{"id":0,"slot":0,"style":5,"walk_total_ms":Cycle.WALK_TO_CHECKIN_MS,"walk_ms":305}]
	var both_packed := Cycle.encode_state(both, 0, CITY, SHIP)
	_check(not both_packed.is_empty(), "separate boat and check-in identities round-trip")
	both_packed.boat = PackedInt32Array([0,0,4])
	_check(Cycle.decode_state(both_packed, 0, CITY, SHIP).is_empty(), "reject ID duplication across manifests")
	_check(Cycle.encode_state(host.ferry_cycle, host.residents.size(), host.tourism, host.resident_ship_level) != {},
		"live empty-return cycle remains a valid save")

func _check_legacy(good: Dictionary, prefix: String) -> void:
	for version in [19,20]:
		var data := good.duplicate(true)
		data.version = version
		data.erase("ferry_state")
		if version == 19:
			data.erase("plot_lots")
		var legacy := Store.new(prefix + "_legacy" + str(version))
		_write(legacy, 0, data)
		var recovered := legacy.load_latest(Session.START_WATER)
		_check(not recovered.is_empty() and recovered.residents == good.residents and recovered.tokens == good.tokens
			and Cycle.recover(recovered.get("ferry_state"), recovered.residents.size(), recovered.tourism, recovered.resident_ship_level) == Cycle.start(),
			"schema %d fallback starts an empty journey only and preserves existing residents" % version)
		if version == 19:
			# Even an extension field from an unofficial legacy writer is
			# not trusted where the schema never supported an actual voyage.
			data.ferry_state = good.ferry_state
			_write(legacy, 0, data)
			_check(not legacy.load_latest(Session.START_WATER).has("ferry_state"),
				"legacy v19 cannot resurrect an unsupported manifest")

func _save_fixture_state() -> Dictionary:
	# Bounded worst-size record: all 30 reservations queued, no residents yet.
	# This intentionally exceeds typical check-in backlog during normal cycles.
	var state := Cycle.start()
	state.phase = Cycle.RETURN
	state.total_ms = Cycle.OUTBOUND_MIN_MS
	state.left_ms = Cycle.OUTBOUND_MIN_MS
	state.trip = 2
	state.serial = 30
	for i in 30:
		var slot := i % 20
		state.checkin.append({"id":i,"slot":slot,"style":i%10,"walk_total_ms":Cycle.WALK_TO_CHECKIN_MS,
			"walk_ms":Cycle.WALK_TO_CHECKIN_MS+Cycle.STAGGER_MS*slot})
	return state

func _check_max(candidate: Dictionary, host: Session, prefix: String) -> void:
	var bounded := Store.new(prefix + "_packed_limit")
	var old := host.ferry_cycle
	var old_residents := host.residents.duplicate()
	host.residents.clear()
	host.ferry_cycle = candidate
	_check(bounded.save_world(host), "maximum queue still fits original world file format")
	_expect_equal(bounded, host, "all 30 ticket rows load without truncation")
	var file := FileAccess.open(bounded._path(bounded.revision % 2), FileAccess.READ)
	_check(file != null and file.get_length() <= 4096, "retains existing 4 KiB cap")
	if file:
		print("Maximum 30-ticket checkpoint: ", file.get_length(), " bytes.")
	host.residents.assign(old_residents)
	host.ferry_cycle = old

func _write(store: Store, copy: int, state: Dictionary) -> void:
	var file := FileAccess.open(store._legacy_path(copy) if int(state.version) < 21 else store._path(copy), FileAccess.WRITE)
	file.store_var(state)
	file.close()

func _check(condition: bool, label: String) -> void:
	if not condition:
		issues.append(label)

func _finish() -> void:
	if issues.is_empty():
		print("FERRY SAVE PASS: exact resume before/after berth, single settlement, v19/v20 migration and corrupted fallback")
	else:
		printerr("FERRY SAVE FAIL: ", issues)
	quit(0 if issues.is_empty() else 1)
