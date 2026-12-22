extends SceneTree

const Session = preload("res://network/session.gd")
const Growth = preload("res://economy/market_growth.gd")
const Rules = preload("res://economy/trade_rules.gd")
const Balance = Session.Balance
const Port := 35519
const MigrationPort := 35520
const Token := 10000
const Funding := 10000000 * Token
var failures := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func _require(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)

func _wait_until(condition: Callable) -> bool:
	for i in 100:
		if condition.call():
			return true
		await create_timer(0.02).timeout
	return false

func _place(s: Session, id: int, point: Vector2) -> void:
	s.positions[id] = point
	s.directions[id] = Vector2.ZERO

func _near(s: Session, guest: Session, point: Vector2) -> void:
	var id := guest.multiplayer.get_unique_id()
	_place(s, 1, point)
	_place(s, id, point)
	_require(await _wait_until(func(): return guest.positions.has(id) and Vector2(guest.positions[id]).distance_to(point) < 0.1), "peer moved to %s" % point)

func _tier(s: Session, item: String) -> int:
	match item:
		"tool": return s.trade_tool_tier(1)
		"tank": return s.tank_level
		"register": return s.register_level
		"stall": return int(s.market.stall)
		"advertising": return int(s.market.ad)
		"filter": return int(s.market.filter)
	return -1

func _buy_line(host: Session, guest: Session, item: String, prices: Array, first := 0) -> void:
	for expected in range(first, prices.size()):
		var wallet: int = host.tokens
		var cost := int(prices[expected]) * Token
		if expected == first or expected == prices.size() - 1:
			guest.purchase_local(item, expected + 1)
			guest.purchase_local(item, -4)
			await create_timer(0.12).timeout
			_require(_tier(host, item) == expected and host.tokens == wallet, "%s cannot skip tier %d or use invalid expected count" % [item, expected])
		guest.purchase_local(item, expected)
		guest.purchase_local(item, expected)
		if item != "tool" and expected in [first, prices.size() - 1]:
			host.purchase_local(item, expected)
		var advanced := await _wait_until(func(): return _tier(guest, item) == expected + 1 and guest.tokens == wallet - cost)
		_require(advanced and _tier(host, item) == expected + 1 and host.tokens == wallet - cost, "%s tier %d advances once, price %d" % [item, expected + 1, prices[expected]])
		if not advanced:
			return
	var maximum := prices.size()
	var wallet: int = host.tokens
	guest.purchase_local(item, maximum)
	guest.purchase_local(item, maximum - 1)
	guest.purchase_local(item, maximum + 100)
	guest.purchase_local(item, -1)
	if item != "tool":
		host.purchase_local(item, maximum)
	await create_timer(0.12).timeout
	_require(_tier(host, item) == maximum and _tier(guest, item) == maximum and host.tokens == wallet and guest.tokens == wallet, "max/stale/out-of-range %s never charged" % item)

func _compat_load(host: Session, old_store: Session.WorldStore, baseline: Dictionary) -> void:
	var raw := baseline.duplicate(true)
	raw.merge({
		"version": 13, "revision": 7, "guest_profile": "",
		"trade_tool_tiers": [0,3], "buckets": [false,true], "cargo": [0,17750],
		"tank_level": 2, "tank_units": 45000, "register_level": 4,
		"register_tokens": 511 * Token, "tokens": 765 * Token,
		"market": {"stall":2,"ad":3,"route":0,"built":4,"filter":2,"pressure":57}
	}, true)
	var file := FileAccess.open(old_store._legacy_path(1), FileAccess.WRITE)
	if not file:
		_require(false, "write legacy save fixture")
		return
	file.store_var(raw)
	file.close()
	host.open(true, "127.0.0.1", MigrationPort, old_store, true)
	_require(host.peer != null and host.trade_tool_tiers == [0,3] and host.tank_level == 2 and host.register_level == 4 and host.market == raw.market and host.cargo == [0,17750] and host.tokens == 765*Token and host.tank_units == 45000 and host.register_tokens == 511*Token, "old v13 tool and shared upgrade levels/stock retained exactly")
	if host.peer:
		host.close("")
		var rewritten := old_store.load_latest(Session.START_WATER)
		_require(rewritten.get("version") == 19 and rewritten.get("revision") == 8 and rewritten.get("market") == raw.market and rewritten.get("trade_tool_tiers") == [0,3], "legacy save upgrades to v19 without resetting progress")

func _run() -> void:
	_require(Session.PROTOCOL == 24 and Session.WorldStore.CURRENT_VERSION == 21, "protocol 24/schema 21")
	for prices: Array in [Rules.TOOL_PRICES, Balance.TRADE_TANK_PRICES, Rules.TILL_PRICES, Growth.STALL_PRICES]:
		_require(prices.size() == 9, "four original Lv1 lines each have 9 paid transitions")
	for prices: Array in [Growth.AD_PRICES, Growth.FILTER_PRICES]:
		_require(prices.size() == 10, "optional line has ten paid transitions")
	for values: Array in [Rules.TOOL_CAPACITIES_ML, Rules.TANK_CAPACITIES_ML, Rules.TILL_CAPACITIES]:
		_require(values.size() == 10, "ten distinct capacity tiers")
		for i in range(1, values.size()):
			_require(int(values[i]) > int(values[i - 1]), "each capacity purchase improves prior tier")
	var host := Session.new()
	host.name = "Session"
	root.add_child(host)
	var store := Session.WorldStore.new("user://full_progression_%d" % OS.get_process_id())
	var legacy := Session.WorldStore.new("user://full_progression_legacy_%d" % OS.get_process_id())
	host.open(true, "127.0.0.1", Port, store, false, true)
	var baseline := store.load_latest(Session.START_WATER)
	var scope := Node.new()
	scope.name = "Client"
	root.add_child(scope)
	set_multiplayer(SceneMultiplayer.new(), scope.get_path())
	var guest := Session.new()
	guest.name = "Session"
	scope.add_child(guest)
	guest.open(false, "127.0.0.1", Port)
	var connected := await _wait_until(func(): return host.positions.size() == 2 and guest.trade_mode and not guest.connecting)
	_require(connected, "real ENet guest admission")
	if connected:
		await _exercise(host, guest, store)
	guest.close("")
	host.close("")
	if not baseline.is_empty():
		_compat_load(host, legacy, baseline)
	else:
		_require(false, "baseline fixture creation failed")
	for storage in [store, legacy]:
		for i in 2:
			if FileAccess.file_exists(storage._path(i)):
				DirAccess.remove_absolute(storage._path(i))
	if failures.is_empty():
		print("FULL PROGRESSION HOST/GUEST PASS")
	else:
		printerr("FULL PROGRESSION FAIL: ", failures)
	quit(0 if failures.is_empty() else 1)

func _exercise(host: Session, guest: Session, store: Session.WorldStore) -> void:
	var order := ["tool","tank","register","stall","advertising","filter"]
	for item in order:
		_require(_tier(host, item) == 0 and _tier(guest, item) == 0, "fresh %s base" % item)
	host.tokens = Funding
	host._send_world()
	await _near(host, guest, Balance.SHOP)
	guest.purchase_local("bucket")
	_require(await _wait_until(func(): return _tier(guest, "tool") == 1 and guest.tokens == Funding - int(Rules.TOOL_PRICES[0]) * Token), "legacy bucket purchase still enters tool Lv2")
	var initial_wallet: int = host.tokens
	guest.purchase_local("advertising", 0)
	guest.purchase_local("filter", 0)
	await create_timer(0.12).timeout
	_require(host.tokens == initial_wallet and host.market.ad == 0 and host.market.filter == 0, "optional lines require stall/finished pipe")
	await _buy_line(host, guest, "tank", Balance.TRADE_TANK_PRICES)
	await _buy_line(host, guest, "register", Rules.TILL_PRICES)
	await _buy_line(host, guest, "stall", Growth.STALL_PRICES)
	await _buy_line(host, guest, "tool", Rules.TOOL_PRICES, 1)
	await _buy_line(host, guest, "advertising", Growth.AD_PRICES)
	host.purchase_local("route_short", -1)
	_require(await _wait_until(func(): return guest.market.route == 0), "shared pipe route selected")
	for segment in Growth.route_length(0):
		await _near(host, guest, host.market_work_position())
		var wallet: int = host.tokens
		var cost := Growth.next_segment_price(0, segment) * Token
		guest.market_work_local(segment)
		_require(await _wait_until(func(): return guest.market.built == segment + 1 and guest.tokens == wallet - cost), "pipe section path allows filter unlock")
	await _near(host, guest, Balance.SHOP)
	await _buy_line(host, guest, "filter", Growth.FILTER_PRICES)
	_require(host.trade_tool_tiers == [0,9] and guest.trade_tool_tier(0) == 0 and guest.trade_carry_capacity(1) == Rules.TOOL_CAPACITIES_ML[9], "personal Lv10 tool capacity replicates only for its owner")
	_require(host.tank_capacity() == Rules.TANK_CAPACITIES_ML[9] and guest.trade_till_capacity() == int(Rules.TILL_CAPACITIES[9]) * Token, "shared Lv10 tank and till capacities exact")
	_require(host.tank_level == 9 and host.register_level == 9 and host.market.stall == 9 and host.market.ad == 10 and host.market.filter == 10, "all six lines end at displayed level 10")
	var wallet: int = host.tokens
	var market := host.market.duplicate()
	guest.close("")
	await _wait_until(func(): return host.positions.size() == 1)
	host.close("")
	host.open(true, "127.0.0.1", Port, store, true)
	_require(host.peer != null and host.market == market and host.trade_tool_tiers == [0,9] and host.tank_level == 9 and host.register_level == 9 and host.tokens == wallet, "v18 reopen persists every maximum")
	if host.peer:
		guest.open(false, "127.0.0.1", Port)
		_require(await _wait_until(func(): return host.positions.size() == 2 and guest.market == market and guest.trade_tool_tier(1) == 9 and guest.tank_level == 9 and guest.register_level == 9 and guest.tokens == wallet), "full progression replicated at guest rejoin")
