extends SceneTree
# Test uses two actual ENet peers and a temporary XDG_DATA_HOME. Set
# EVREI_TEST_PORT when another local fixture already occupies the default.
const Session = preload("res://network/session.gd")
const Lots = preload("res://economy/isle_build_lots.gd")
const Map = preload("res://gameplay/open_map.gd")
const ActorContact = preload("res://gameplay/actor_contact.gd")
const Store = preload("res://saves/world_store.gd")
const Token := Session.TradeRules.SUBUNITS_PER_TOKEN
var failures := PackedStringArray()
var host_ack := []
var client_ack := []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_expect(Session.PROTOCOL == 24 and Store.CURRENT_VERSION == 21, "expected wire 24 and saves 21")
	_check_sites()
	var port := int(OS.get_environment("EVREI_TEST_PORT"))
	if port <= 0:
		port = 43393
	var store := Store.new("user://mainland_lot_fixture_%d" % OS.get_process_id())
	var host := Session.new()
	host.name = "Session"
	root.add_child(host)
	host.lot_result.connect(func(id: int, ok: bool, message: String): host_ack.append([id, ok, message]))
	host.open(true, "127.0.0.1", port, store, false, true, true)
	var scope := Node.new()
	scope.name = "Remote"
	root.add_child(scope)
	set_multiplayer(SceneMultiplayer.new(), scope.get_path())
	var guest := Session.new()
	guest.name = "Session"
	scope.add_child(guest)
	guest.lot_result.connect(func(id: int, ok: bool, message: String):
		client_ack.append([id, ok, message, guest.plot_lots.duplicate(), guest.tokens]))
	guest.open(false, "127.0.0.1", port)
	var joined := await _wait_until(func(): return host.positions.size() == 2 and guest.trade_mode and not guest.connecting)
	_expect(joined, "real ENet guest admission and world snapshot")
	if joined:
		host.set_physics_process(false)
		guest.set_physics_process(false)
		await _exercise(host, guest, store)
	guest.close("")
	host.close("")
	if joined:
		_check_save_copies(store)
		host.open(true, "127.0.0.1", port + 1, store, true, false, true)
		_expect(host.peer != null and host.plot_lots == [3, 0, 0], "restart restores café, without changing other lots")
		host.close("")
	if failures.is_empty():
		print("MAINLAND LOTS PASS: surveyed action, ENet races, stale revisions, range, rollback, v19 migration, stateful collision")
	else:
		printerr("MAINLAND LOTS FAIL: ", failures)
	quit(0 if failures.is_empty() else 1)

func _check_sites() -> void:
	for id in Lots.PLOT_COUNT:
		var region := Lots.footprint(id)
		for p in [region.position, region.end, Vector2(region.position.x, region.end.y), Vector2(region.end.x, region.position.y)]:
			_expect(Map.walkable(p, Map.TIDE_FULL + 0.12), "plot %d corners stay dry" % id)
		var center: Vector2 = Lots.CENTERS[id]
		var sign: Vector2 = Lots.STATIONS[id]
		_expect(center.y > 24.0 and Lots.near(sign) == id and Map.walkable(sign), "plot %d visible gate on mainland" % id)
		_expect(not region.has_point(sign) and not Lots.blocks_new_build(id, Lots.RESTAURANT, sign), "plot %d station stands outside all building collision" % id)
	_expect(Lots.near(Vector2.ZERO) == -1 and Lots.near(Vector2.INF) == -1,
		"no plots in starter harbor or at nonfinite coordinates")

func _exercise(host: Session, guest: Session, store: Store) -> void:
	var guest_id := guest.multiplayer.get_unique_id()
	var sign_pos: Vector2 = Lots.STATIONS[0]
	host.buckets = [true, false]
	host.trade_tool_tiers[0] = 1
	host.tokens = 260 * Token + 2500
	host.positions[1] = sign_pos
	host.positions[guest_id] = Vector2.ZERO
	host._send_world()
	var before := host.tokens
	var near_locked := host.lot_quote(0)
	_expect(not near_locked.surveyed and not near_locked.clear_available and not near_locked.options[0].available,
		"unsurveyed plot quote is locked")
	host.lot_action_local(0, Lots.NONE, Lots.RAW)
	_expect(host.tokens == before and not host_ack.back()[1], "unsurveyed native E action does not spend")
	guest.lot_action_local(0, Lots.NONE, Lots.RAW)
	_expect(await _wait_until(func(): return client_ack.size() == 1), "offsite request acknowledged to guest")
	_expect(client_ack.size() == 1 and not client_ack[0][1] and host.tokens == before, "guest offsite request rejected")
	host.positions[1] = Lots.survey_point(0)
	host.isle_interact_local("survey", Lots.SURVEY_IDS[0])
	_expect(Lots.surveyed(0, host.survey_mask), "real survey interaction unlocks its designated plot")
	host.positions[1] = sign_pos
	host.positions[guest_id] = sign_pos + Vector2(0.35, 0)
	before = host.tokens
	guest.lot_action_local(0, Lots.NONE, Lots.RAW)
	host.lot_action_local(0, Lots.NONE, Lots.RAW)
	_expect(await _wait_until(func(): return client_ack.size() == 2), "simultaneous clear acknowledgment")
	_expect(host.plot_lots == [1, 0, 0] and guest.plot_lots == [1, 0, 0]
		and host.tokens == before - 8*Token and guest.tokens == host.tokens, "two clear requests spend exactly eight tokens")
	var saved := store.load_latest(Session.START_WATER)
	_expect(saved.get("plot_lots") == [1,0,0] and saved.tokens == host.tokens, "cleared state and fee commit atomically")
	_expect(client_ack.size() == 2 and not client_ack[1][1] and client_ack[1][3] == [1,0,0],
		"guest receives stale reply after authoritative clear snapshot")
	var offers := host.lot_quote(0).options as Array
	_expect(offers.size() == 3 and offers[1].available and offers[1].cost == 45, "choose three quoted options after clearing")
	before = host.tokens
	host.lot_action_local(0, Lots.COTTAGE, Lots.RAW)
	host.lot_action_local(0, 99, Lots.CLEARED)
	host.lot_action_local(1, Lots.CAFE, Lots.CLEARED)
	_expect(host.plot_lots == [1,0,0] and host.tokens == before, "stale, invalid type and wrong plot do nothing")
	host.positions[guest_id] = Lots.CENTERS[0]
	host.lot_action_local(0, Lots.CAFE, Lots.CLEARED)
	_expect(host.plot_lots[0] == 1 and host.tokens == before and not host_ack.back()[1], "cannot build around another player")
	host.positions[guest_id] = sign_pos + Vector2(0.35, 0)
	host.store = Store.new("user://fixture_missing_parent_%d/world" % OS.get_process_id())
	host.lot_action_local(0, Lots.CAFE, Lots.CLEARED)
	_expect(host.plot_lots[0] == 1 and host.tokens == before and not host_ack.back()[1], "failed save rolls back stage and exact wallet")
	host.store = store
	var previous_rate := host._visitor_arrival_percent()
	guest.lot_action_local(0, Lots.RESTAURANT, Lots.CLEARED)
	host.lot_action_local(0, Lots.CAFE, Lots.CLEARED)
	_expect(await _wait_until(func(): return client_ack.size() == 3), "competing construction acknowledgment")
	_expect(host.plot_lots == [3,0,0] and guest.plot_lots == [3,0,0] and guest.tokens == host.tokens
		and host.tokens == before - 45*Token, "two competing buildings pay for only café")
	_expect(host._visitor_arrival_percent() == previous_rate + 8, "built café gives eight points of buyer arrival rate")
	_expect(not Lots.blocks_new_build(0, Lots.CAFE, Lots.STATIONS[0])
		and Lots.blocks_new_build(0, Lots.CAFE, Lots.CENTERS[0])
		and host._trade_obstacles().size() == guest._trade_obstacles().size(), "built body collision updates on both machines")
	host.lot_action_local(0, Lots.RESTAURANT, 3)
	_expect(host.plot_lots == [3,0,0] and host.tokens == before - 45*Token, "finished lots cannot be overwritten by a duplicate")
	host.positions[guest_id] = Lots.survey_point(1)
	host._isle_interact(guest_id, "survey", Lots.SURVEY_IDS[1])
	host.positions[guest_id] = Lots.STATIONS[1]
	var regular_wallet := host.tokens
	host.tokens = 7 * Token + 9999
	guest.lot_action_local(1, Lots.NONE, Lots.RAW)
	_expect(await _wait_until(func(): return client_ack.size() == 4), "insufficient guest funds acknowledgment")
	_expect(host.plot_lots[1] == 0 and host.tokens == 7 * Token + 9999 and not client_ack.back()[1], "fractional balance cannot round up a purchase")
	host.tokens = regular_wallet
	host._send_world()
	saved = store.load_latest(Session.START_WATER)
	_expect(saved.get("plot_lots") == [3,0,0] and saved.tokens == regular_wallet, "v21 preserves final progression and wallet")

func _check_save_copies(store: Store) -> void:
	var final := store.load_latest(Session.START_WATER)
	var old_store := Store.new("user://mainland_lot_old_fixture_%d" % OS.get_process_id())
	var old := final.duplicate(true)
	old.version = 19
	old.erase("plot_lots")
	_write(old_store, 0, old)
	var loaded := old_store.load_latest(Session.START_WATER)
	_expect(loaded.get("plot_lots") == [0,0,0] and loaded.get("tokens") == old.tokens
		and loaded.get("survey_mask") == old.survey_mask and loaded.get("version") == 19,
		"existing preview.5 v19 save keeps economy and surveys while adding raw lots")
	# A migrated slot recovers from its other v21 copy, not a stale
	# world that could have been continued independently in preview.6.
	_write(old_store, 0, final)
	var corrupt := final.duplicate(true)
	corrupt.revision = int(final.revision) + 1
	corrupt.plot_lots = [3,-2,99]
	_write(old_store, 1, corrupt)
	_expect(old_store.load_latest(Session.START_WATER).get("revision") == old.revision, "invalid new lot stages rejected without overriding valid legacy save")
	corrupt.plot_lots = [3, 0, 4]
	_write(old_store, 1, corrupt)
	_expect(old_store.load_latest(Session.START_WATER).get("revision") == old.revision, "impossible unsurveyed build rejected")
	_expect(Lots.valid_state([0,0,0], false) and not Lots.valid_state([1,0,0], false),
		"classic mode saves cannot contain island development")

func _write(store: Store, copy: int, state: Dictionary) -> void:
	var file := FileAccess.open(store._legacy_path(copy) if int(state.version) < 21 else store._path(copy), FileAccess.WRITE)
	file.store_var(state)
	file.close()

func _wait_until(check: Callable) -> bool:
	for i in 120:
		if check.call():
			return true
		await create_timer(0.015).timeout
	return false

func _expect(condition: bool, description: String) -> void:
	if not condition:
		failures.append(description)
