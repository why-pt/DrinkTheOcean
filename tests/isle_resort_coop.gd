extends SceneTree

const Session = preload("res://network/session.gd")
const Tourism = preload("res://economy/island_tourism.gd")
const Map = preload("res://gameplay/open_map.gd")
const Infra = preload("res://economy/isle_infrastructure.gd")
const Rules = preload("res://economy/trade_rules.gd")
const Balance = Session.Balance
const Port := 35528
const MigrationPort := 35529
const Token := 10000
const Funding := 100000 * Token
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

func _run() -> void:
	_require(Session.PROTOCOL == 24 and Session.WorldStore.CURRENT_VERSION == 21, "protocol 24/schema 21")
	var host := Session.new()
	host.name = "Session"
	root.add_child(host)
	var store := Session.WorldStore.new("user://isle_resort_%d" % OS.get_process_id())
	var legacy := Session.WorldStore.new("user://isle_resort_legacy_%d" % OS.get_process_id())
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
		print("ISLE RESORT HOST/GUEST PASS")
	else:
		printerr("ISLE RESORT FAIL: ", failures)
	quit(0 if failures.is_empty() else 1)

func _state(s: Session) -> Dictionary:
	return s.get("resort")

func _credits(s: Session) -> int:
	return int(s.get("resort_credits"))

func _buy_tourism(host: Session, guest: Session, line: String, expected: int) -> void:
	var wallet := host.tokens
	var price := Tourism.price(line, expected) * Token
	guest.purchase_local("tourism_" + line, expected)
	_require(await _wait_until(func(): return int(guest.tourism[line]) == expected+1 and guest.tokens == wallet-price), "purchase required tourism %s level %d" % [line, expected+1])

func _sale(host: Session, guest: Session, credits: int) -> void:
	await _near(host, guest, Balance.TRADE_REGISTER)
	var before := host.served_count
	var wallet := host.tokens
	var till := host.register_tokens
	var credit_before := _credits(host)
	# Top up test tank and clear dock transit with real host rules, not a bypass of purchase/sale authority.
	host.tank_units = 3000
	host._tick_market(5.5)
	var quote := host.trade_quote_ml()
	var price := host.trade_price_units()
	guest.interact_local()
	guest.interact_local() # same observed ticket over ENet.
	_require(await _wait_until(func(): return guest.served_count == before+1 and _credits(guest) == credit_before+credits), "one valid paid sale gives exact credits and replicates")
	_require(host.served_count == before+1 and _credits(host) == credit_before+credits and host.tank_units == 3000-quote and host.register_tokens == till+price and host.tokens == wallet, "sale changes exact authoritative ledgers only once")
	guest.interact_local(true)
	_require(await _wait_until(func(): return guest.register_tokens == 0), "collection changes only existing token ledger")
	_require(_credits(host) == credit_before+credits, "receipt collection never adds credits again")

func _exercise(host: Session, guest: Session, store: Session.WorldStore) -> void:
	_require(_state(host) == Infra.initial() and _state(guest) == Infra.initial() and _credits(host) == 0 and _credits(guest) == 0, "fresh resort locked at zero")
	host.tokens = Funding
	host._send_world()
	await _near(host, guest, Balance.SHOP)
	guest.purchase_local("bucket")
	_require(await _wait_until(func(): return guest.buckets.has(true) and host.buckets.has(true)), "guest purchases real bucket")
	await _sale(host, guest, 0)
	await _near(host, guest, Balance.SHOP)
	await _buy_tourism(host, guest, "port", 0)
	await _buy_tourism(host, guest, "beach", 0)
	_require(not Infra.is_open(host.tourism), "two facilities are not enough")
	await _buy_tourism(host, guest, "cabins", 0)
	_require(Infra.is_open(host.tourism) and _credits(host) == 0, "tourism eligibility does not mint credits")
	host.set_physics_process(false)
	host.arrival_snapshot.visible = 0
	host.arrival_snapshot.work = 0
	host._arrival_fraction_ms = 0.0
	host._refresh_queue_preview()
	var order := host.served_count
	host._tick_trade_arrival(12.0)
	host._tick_market(5.5)
	_require(host.trade_queue_visible == 3 and host.served_count == order and _credits(host) == 0, "time, dock transit and full queue grant no resort credits")
	host.set_physics_process(true)
	await _near(host, guest, Balance.TRADE_REGISTER)
	var rejected_order := host.served_count
	host.tank_units = 3000
	host.register_tokens = host.trade_till_capacity()
	host._tick_market(5.5)
	guest.interact_local()
	await create_timer(0.13).timeout
	_require(host.served_count == rejected_order and _credits(host) == 0 and host.tank_units == 3000, "full till rejects sale and never credits resort")
	host.register_tokens = 0
	host._send_world()
	await _sale(host, guest, 1)
	await _near(host, guest, Balance.SHOP)
	var wallet := host.tokens
	guest.purchase_local("resort_roads",0)
	await create_timer(0.13).timeout
	_require(_state(host) == Infra.initial() and _credits(host) == 1 and host.tokens == wallet, "tokens cannot cover insufficient credits")
	# Fixture funding lets every high-rank price execute without thousands of identical sales.
	host.set("resort_credits",10000)
	host._send_world()
	await _near(host, guest, Session.DRINK_AT)
	guest.purchase_local("resort_roads",0)
	await create_timer(0.13).timeout
	_require(_state(host) == Infra.initial() and _credits(host) == 10000 and host.tokens == wallet, "remote purchase denied")
	await _near(host, guest, Balance.SHOP)
	guest.purchase_local("resort_roads",1)
	guest.purchase_local("resort_fake",0)
	await create_timer(0.13).timeout
	_require(_state(host) == Infra.initial() and _credits(host) == 10000, "skip rank and unknown kind denied")
	for level in range(1,9):
		await _buy_tourism(host, guest, "port",level)
		await _buy_tourism(host, guest, "beach",level)
		await _buy_tourism(host, guest, "cabins",level)
	wallet = host.tokens
	for rank in range(Infra.MAX_RANK):
		var sorted: Array = ["services","power","roads"] if rank == 0 else Infra.KEYS
		for line: String in sorted:
			var price := Infra.price(line,rank)
			var before := _credits(host)
			if line == "roads":
				host.purchase_local("resort_" + line,rank)
			guest.purchase_local("resort_" + line,rank)
			guest.purchase_local("resort_" + line,rank)
			_require(await _wait_until(func(): return int(_state(guest)[line]) == rank+1 and _credits(guest) == before-price), "shared %s Lv%d paid once with credits" % [line,rank+1])
			_require(int(_state(host)[line]) == rank+1 and _credits(host) == before-price and host.tokens == wallet and guest.tokens == wallet, "credits only debit for %s Lv%d" % [line,rank+1])
			if rank == 0 and line != "roads":
				guest.purchase_local("resort_" + line,1)
				await create_timer(0.13).timeout
				_require(int(_state(host)[line]) == 1 and _credits(host) == before-price, "missing cross-line infrastructure rejects %s Lv2" % line)
	var expected := {"roads":10,"power":10,"services":10}
	var credits := _credits(host)
	for line: String in Infra.KEYS:
		guest.purchase_local("resort_" + line,Infra.MAX_RANK)
		guest.purchase_local("resort_" + line,Infra.MAX_RANK-1)
	await create_timer(0.15).timeout
	_require(_state(host) == expected and _credits(host) == credits, "cap and stale upgrades never charge")
	_require(host._visitor_arrival_percent() == 100 + Tourism.bonus_percent(host.tourism) + 30, "Lv10 roads add exactly 30 points to tourism arrival rate")
	_require(Infra.credits_per_sale(host.tourism, expected, false) == 6 and Infra.credits_per_sale(host.tourism, expected, true) == 10, "qualified utility and clean-sale service incentives are exact")
	await _sale(host, guest, 10)
	host.set("resort_credits", Infra.MAX_CREDITS-2)
	host._send_world()
	await _sale(host, guest, 2)
	credits = _credits(host)
	wallet = host.tokens
	_require(credits == Infra.MAX_CREDITS, "paid credit levy saturates without integer overflow")
	var tourism: Dictionary = host.tourism.duplicate()
	guest.close("")
	await _wait_until(func(): return host.positions.size() == 1)
	host.close("")
	host.open(true, "127.0.0.1", Port, store, true)
	_require(host.peer != null and _state(host) == expected and _credits(host) == credits and host.tourism == tourism and host.tokens == wallet, "v16 reopens both economies and tourism")
	guest.open(false, "127.0.0.1", Port)
	_require(await _wait_until(func(): return not guest.connecting and _state(guest) == expected and _credits(guest) == credits and guest.tourism == tourism), "v16 resumed guest receives same complete state")

func _compat_load(host: Session, old_store: Session.WorldStore, baseline: Dictionary) -> void:
	var raw := baseline.duplicate(true)
	raw.erase("resort")
	raw.erase("resort_credits")
	raw.merge({"version":15, "revision":7, "tokens":37*Token, "tank_units":9750, "survey_mask":5, "courier_done":2,
		"tourism":{"port":4,"beach":3,"cabins":2}}, true)
	var file := FileAccess.open(old_store._legacy_path(1), FileAccess.WRITE)
	_require(file != null, "write v15 fixture")
	if file == null:
		return
	file.store_var(raw)
	file.close()
	host.open(true, "127.0.0.1", MigrationPort, old_store, true)
	_require(host.peer != null and _state(host) == Infra.initial() and _credits(host) == 0 and host.tourism == raw.tourism and host.tokens == 37*Token and host.tank_units == 9750 and host.survey_mask == 5 and host.courier_done == 2, "v15 zeroes resort and preserves prior progress")
	host.close("")
	var rewritten := old_store.load_latest(Session.START_WATER)
	_require(rewritten.get("version") == 19 and int(rewritten.get("revision", 0)) > 7 and rewritten.get("resort") == Infra.initial() and rewritten.get("resort_credits") == 0 and rewritten.get("tourism") == raw.tourism, "migration rewrites revision as v19")
