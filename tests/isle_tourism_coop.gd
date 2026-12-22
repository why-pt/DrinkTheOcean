extends SceneTree

const Session = preload("res://network/session.gd")
const Tourism = preload("res://economy/island_tourism.gd")
const Map = preload("res://gameplay/open_map.gd")
const BuyerWalk = preload("res://gameplay/buyer_walk_route.gd")
const Rules = preload("res://economy/trade_rules.gd")
const Balance = Session.Balance
const Port := 35525
const MigrationPort := 35526
const Token := 10000
const Funding := 500 * Token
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
	var store := Session.WorldStore.new("user://isle_tourism_%d" % OS.get_process_id())
	var legacy := Session.WorldStore.new("user://isle_tourism_legacy_%d" % OS.get_process_id())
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
	_ingress()
	for storage in [store, legacy]:
		for i in 2:
			if FileAccess.file_exists(storage._path(i)):
				DirAccess.remove_absolute(storage._path(i))
	if failures.is_empty():
		print("ISLE TOURISM HOST/GUEST PASS")
	else:
		printerr("ISLE TOURISM FAIL: ", failures)
	quit(0 if failures.is_empty() else 1)

func _state(s: Session) -> Dictionary:
	return s.get("tourism")

func _buy(host: Session, guest: Session, line: String, expected: int, cost: int) -> void:
	var wallet := host.tokens
	var item := "tourism_" + line
	if line == "port":
		host.purchase_local(item, expected)
	guest.purchase_local(item, expected)
	guest.purchase_local(item, expected)
	_require(await _wait_until(func(): return int(_state(guest).get(line, -1)) == expected+1 and guest.tokens == wallet-cost*Token), "guest replicated %s %d and one exact debit" % [line, expected+1])
	await create_timer(0.08).timeout
	_require(int(_state(host).get(line, -1)) == expected+1 and host.tokens == wallet-cost*Token, "host %s %d and one exact debit" % [line, expected+1])

func _empty_arrival_probe(s: Session) -> void:
	s.arrival_snapshot.visible = 0
	s.arrival_snapshot.work = 0
	s.arrival_snapshot.photo_rate = 100
	s.arrival_snapshot.photo_remaining_ms = 0
	s._arrival_fraction_ms = 0.0
	s._refresh_queue_preview()

func _exercise(host: Session, guest: Session, store: Session.WorldStore) -> void:
	_require(_state(host) == Tourism.initial() and _state(guest) == Tourism.initial() and Tourism.bonus_percent(_state(guest)) == 0, "fresh all-zero tourism, unboosted")
	host.tokens = Funding
	host._send_world()
	await _near(host, guest, Balance.SHOP)
	guest.purchase_local("bucket")
	_require(await _wait_until(func(): return guest.buckets.has(true) and host.buckets.has(true)), "real guest buys ordinary bucket for timing probe")
	host.set_physics_process(false)
	_empty_arrival_probe(host)
	_require(host.trade_queue_wait_ms == 4000, "base arrival unchanged at exactly 4 seconds")
	host._tick_trade_arrival(3.999)
	_require(host.trade_queue_visible == 0, "base no arrival before 4000ms")
	host._tick_trade_arrival(0.001)
	_require(host.trade_queue_visible == 1, "base one arrival at 4000ms")
	host.arrival_snapshot.visible = 3
	host._refresh_queue_preview()
	host.set_physics_process(true)
	var wallet := host.tokens
	guest.purchase_local("tourism_beach", 0)
	guest.purchase_local("tourism_cabins", 0)
	guest.purchase_local("tourism_port", 1)
	await create_timer(0.15).timeout
	_require(_state(host) == Tourism.initial() and host.tokens == wallet, "dependency and stale expected rank reject with no debit")
	await _near(host, guest, Session.DRINK_AT)
	guest.purchase_local("tourism_port", 0)
	await create_timer(0.15).timeout
	_require(_state(host) == Tourism.initial() and host.tokens == wallet, "outside shop rejected without debit")
	await _near(host, guest, Balance.SHOP)
	var order := host.served_count
	var tank := host.tank_units
	var till := host.register_tokens
	var ocean := [host.ocean_used_km3, host.ocean_used_ml]
	var queue := host.trade_queue_visible
	await _buy(host, guest, "port", 0, 8)
	await _buy(host, guest, "beach", 0, 6)
	await _buy(host, guest, "cabins", 0, 12)
	await _buy(host, guest, "port", 1, 24)
	_require(host.served_count == order and host.tank_units == tank and host.register_tokens == till and [host.ocean_used_km3, host.ocean_used_ml] == ocean and host.trade_queue_visible == queue, "purchase never deals instant buyers, water, money or orders")
	_require(Tourism.bonus_percent(_state(guest)) == 24 and Tourism.capacities(_state(guest)).arrivals == 5, "Port 2 shared capacities give exactly 5 and +24%")
	host.set_physics_process(false)
	_empty_arrival_probe(host)
	var wait_ms := host.trade_queue_wait_ms
	_require(wait_ms == 3226, "24% host ETA is 3226ms")
	host._tick_trade_arrival(float(wait_ms - 1) / 1000.0)
	_require(host.trade_queue_visible == 0, "boosted wait never births early")
	host._tick_trade_arrival(0.001)
	_require(host.trade_queue_visible == 1 and host.served_count == order and host.register_tokens == till, "host births exactly one legitimate queue slot without fake sale")
	_require(await _wait_until(func(): return guest.trade_queue_visible == 1 and guest.served_count == order), "queue slot and unchanged sold count replicate")
	_require(not host.trade_head_ready() and not guest.trade_head_ready() and host._dock_eta_ms.get(order) == 5500.0, "fresh tourist is still walking from dock on both seats")
	# Fixture stock isolates the timing boundary; the commit uses the real register action.
	host.tank_units = 3000
	host._tick_market(5.499)
	host._trade_action(0, Balance.TRADE_REGISTER, false, order)
	_require(not host.trade_head_ready() and host.served_count == order and host.tank_units == 3000 and host.register_tokens == till, "last millisecond of dock walk denies service without changing stock or till")
	host._tick_market(0.001)
	_require(host.trade_head_ready(), "5.5 seconds opens the physical arrival gate")
	var quote := host.trade_quote_ml()
	var price := host.trade_price_units()
	host._trade_action(0, Balance.TRADE_REGISTER, false, order)
	host._trade_action(0, Balance.TRADE_REGISTER, false, order)
	_require(host.served_count == order+1 and host.tank_units == 3000-quote and host.register_tokens == till+price, "post-walk sale consumes exact stock once, stale repeat denied")
	_require(await _wait_until(func(): return guest.served_count == order+1 and guest.register_tokens == till+price), "actual paid sale reaches other seat")
	host.set_physics_process(true)
	var final_state := _state(host).duplicate()
	wallet = host.tokens
	guest.close("")
	await _wait_until(func(): return host.positions.size() == 1)
	host.close("")
	host.open(true, "127.0.0.1", Port, store, true)
	_require(host.peer != null and _state(host) == final_state and host.tokens == wallet, "shared tourism and wallet persist on reopen")
	guest.open(false, "127.0.0.1", Port)
	_require(await _wait_until(func(): return not guest.connecting and _state(guest) == final_state and guest.tokens == wallet), "reconnected guest receives saved tourism snapshot")

func _compat_load(host: Session, old_store: Session.WorldStore, baseline: Dictionary) -> void:
	var raw := baseline.duplicate(true)
	raw.erase("tourism")
	raw.merge({"version":14, "revision":7, "tokens":37*Token, "tank_units":9750, "survey_mask":5, "courier_done":2}, true)
	var file := FileAccess.open(old_store._legacy_path(1), FileAccess.WRITE)
	_require(file != null, "write v14 fixture")
	if file == null:
		return
	file.store_var(raw)
	file.close()
	host.open(true, "127.0.0.1", MigrationPort, old_store, true)
	_require(host.peer != null and _state(host) == Tourism.initial() and host.tokens == 37*Token and host.tank_units == 9750 and host.survey_mask == 5 and host.courier_done == 2, "v14 migrates to zero tourism without losing existing state")
	host.close("")
	var rewritten := old_store.load_latest(Session.START_WATER)
	_require(rewritten.get("version") == 19 and int(rewritten.get("revision", 0)) > 7 and rewritten.get("tourism") == Tourism.initial(), "migration rewrites revision as v19")


func _ingress() -> void:
	var route := BuyerWalk.harbor_entrance()
	_require(route.size() >= 5 and not Map.PIER.has_point(route[0]) and route[0].distance_to(Map.EAST_COVE) < 4.5, "ordinary visitor starts on the public East Cove path; only manifest passengers disembark")
	_require(route[-1].distance_to(BuyerWalk.entrance(0)[-1]) < 0.1, "harbor uses unchanged checkout queue entry")
	var max_rise := 0.0
	for i in range(1, route.size()):
		var point := route[i-1]
		var steps := ceili(point.distance_to(route[i]) / 0.08)
		for j in range(1, steps+1):
			var target := route[i-1].lerp(route[i], float(j)/float(steps))
			var surface := Map.TIDE_FULL + 0.12
			_require(Map.walkable(target, surface) and Map.walk(point,target,surface).distance_to(target) < 0.002, "high-tide harbor walk step %s" % target)
			max_rise = maxf(max_rise, absf(Map.foot_y(target) - Map.foot_y(point)))
			point = target
	_require(max_rise < 0.08, "public entrance keeps ground following continuous, maximum step %.3f" % max_rise)
