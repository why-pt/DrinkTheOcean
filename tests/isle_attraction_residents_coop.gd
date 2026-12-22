extends SceneTree

const Session = preload("res://network/session.gd")
const Attractions = preload("res://economy/isle_attractions.gd")
const Ferry = preload("res://economy/isle_resident_ferry.gd")
const Spicy = preload("res://economy/isle_spicy_food.gd")
const Rules = preload("res://economy/trade_rules.gd")
const Map = preload("res://gameplay/open_map.gd")
const Balance = Session.Balance
const Port := 35535
const MigrationPort := 35536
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
	var store := Session.WorldStore.new("user://isle_attraction_residents_%d" % OS.get_process_id())
	var legacy := Session.WorldStore.new("user://isle_attraction_residents_legacy_%d" % OS.get_process_id())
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
		print("ISLE ATTRACTION RESIDENTS HOST/GUEST PASS")
	else:
		printerr("ISLE ATTRACTION RESIDENTS FAIL: ", failures)
	quit(0 if failures.is_empty() else 1)

func _state(s: Session) -> Dictionary:
	return s.get("attractions")

func _residents(s: Session) -> Array:
	return s.get("residents")

func _economic(s: Session) -> Array:
	return [s.cargo.duplicate(),s.ocean_used_km3,s.ocean_used_ml,s.tank_units,s.served_count,
		s.register_tokens,s.courier_done,s.odd_orders.duplicate(),s.tokens,s.resort_credits]

func _clear_queue_fixture(s: Session) -> void:
	s.arrival_snapshot.visible = 0
	s.arrival_snapshot.work = 0
	s.arrival_snapshot.photo_rate = 100
	s.arrival_snapshot.photo_remaining_ms = 0
	s._arrival_fraction_ms = 0.0
	s._refresh_queue_preview()

func _buy(host: Session, guest: Session, line: String, expected: int) -> void:
	var funds := host.resort_credits
	var wallet := host.tokens
	var price := Attractions.price(line,expected)
	if line == "statue":
		host.purchase_local("attraction_" + line,expected)
	guest.purchase_local("attraction_" + line,expected)
	guest.purchase_local("attraction_" + line,expected)
	_require(await _wait_until(func(): return int(_state(guest)[line]) == expected+1 and guest.resort_credits == funds-price),"shared %s rank %d buys once" % [line,expected+1])
	_require(int(_state(host)[line]) == expected+1 and host.resort_credits == funds-price and host.tokens == wallet and guest.tokens == wallet,"exact resort credit debit without touching token wallet")

func _buy_ship(host: Session,guest: Session,expected: int) -> void:
	var funds := host.resort_credits
	var wallet := host.tokens
	var price := Ferry.price(expected)
	guest.purchase_local("resident_ship",expected)
	guest.purchase_local("resident_ship",expected)
	_require(await _wait_until(func(): return guest.resident_ship_level == expected+1 and guest.resort_credits == funds-price),"ship rank %d buys once" % [expected+1])
	_require(host.resident_ship_level == expected+1 and host.resort_credits == funds-price and host.tokens == wallet,"ship spends exact resort credits")

func _tour_ferry(host: Session) -> void:
	host._tick_resident_ferry(0.001)

func _finish_voyage(host: Session) -> void:
	if host.resident_voyage_ms == 0:
		_tour_ferry(host)
	host._tick_resident_ferry(float(host.resident_voyage_ms)/1000.0 + 0.001)

func _restore(host: Session, guest: Session, store: Session.WorldStore) -> void:
	guest.close("")
	await _wait_until(func(): return host.positions.size() == 1)
	host.close("")
	host.open(true,"127.0.0.1",Port,store,true)
	_require(host.peer != null,"host world reopens")
	guest.open(false,"127.0.0.1",Port)
	_require(await _wait_until(func(): return not guest.connecting and host.positions.size() == 2 and guest.trade_mode),"same guest reconnects")

func _exercise(host: Session, guest: Session, store: Session.WorldStore) -> void:
	_require(_state(host) == Attractions.initial() and _state(guest) == Attractions.initial() and _residents(host).is_empty() and _residents(guest).is_empty(),"base island starts empty and unchanged")
	host.tokens = Funding
	host.resort_credits = 100
	host._send_world()
	await _near(host,guest,Balance.SHOP)
	guest.purchase_local("bucket")
	_require(await _wait_until(func(): return guest.buckets[1]),"real guest bucket starts queue timing")
	guest.purchase_local("attraction_statue",0)
	await create_timer(0.13).timeout
	_require(_state(host) == Attractions.initial() and host.resort_credits == 100,"attractions locked without their dependencies")
	guest.purchase_local("resident_ship",0)
	await create_timer(0.13).timeout
	_require(host.resident_ship_level == 0 and host.resort_credits == 100,"ship purchase needs established port")
	guest.purchase_local("spicy_stall",0)
	await create_timer(0.13).timeout
	_require(host.spicy_stall_level == 0 and host.resort_credits == 100,"spicy stall cannot open before first beach")
	var old_funds := host.resort_credits
	var wallet := host.tokens
	host.set_physics_process(false)
	_clear_queue_fixture(host)
	var before := _economic(host)
	host._tick_trade_arrival(12.0)
	_require(host.trade_queue_visible == 3 and _residents(host).is_empty() and _economic(host) == before,"old queue fills normally, no port or residents")
	host.tourism = {"port":2,"beach":2,"cabins":1}
	host.resort = {"roads":1,"power":1,"services":1}
	_clear_queue_fixture(host)
	host._tick_trade_arrival(12.0)
	host._tick_resident_ferry(60.0)
	_require(host.trade_queue_visible == 3 and _residents(host).is_empty() and host.resident_voyage_ms == 0,"port without completed hut cannot launch a ferry or settle a resident")
	host.set_physics_process(true)
	# Test fixture seeds prerequisites; all attraction purchases and queue generation are real.
	host.tourism.cabins = 2
	host.odd_orders = {"bulk_ml":1234,"timed_done":false}
	host.odd_remaining_ms = 45000
	host.courier_remaining_ms = 50000
	host._send_world()
	await _near(host,guest,Session.DRINK_AT)
	guest.purchase_local("attraction_statue",0)
	await create_timer(0.13).timeout
	_require(_state(host) == Attractions.initial() and host.resort_credits == old_funds,"out-of-range attraction purchase denied")
	await _near(host,guest,Balance.SHOP)
	guest.purchase_local("attraction_statue",1)
	guest.purchase_local("attraction_unknown",0)
	await create_timer(0.13).timeout
	_require(_state(host) == Attractions.initial() and host.resort_credits == old_funds,"wrong rank and ID deny without debit")
	var rate := host._visitor_arrival_percent()
	for line: String in Attractions.KEYS:
		await _buy(host,guest,line,0)
	_require(host._visitor_arrival_percent() == rate+6 and guest._visitor_arrival_percent() == rate+6,"three attractions add +6 points to existing arrival rate")
	_require(host.resort_credits == old_funds-15 and host.tokens == wallet and _residents(host).is_empty(),"purchase spends only exact credits and full queue never settles a fictitious resident")
	_require(host.odd_orders.bulk_ml == 1234 and host.odd_remaining_ms > 30000 and guest.odd_remaining_ms > 30000 and host.courier_remaining_ms > 35000,"purchases preserve unrelated in-progress odd order and courier")
	var spicy_funds := host.resort_credits
	host.resort_credits = 0
	host._send_world()
	guest.purchase_local("spicy_stall",0)
	await create_timer(0.13).timeout
	_require(host.spicy_stall_level == 0 and host.resort_credits == 0 and host.tokens == wallet,"spicy stall cannot use ordinary tokens when resort credits insufficient")
	host.resort_credits = spicy_funds
	host._send_world()
	guest.purchase_local("spicy_stall",0)
	guest.purchase_local("spicy_stall",0)
	_require(await _wait_until(func(): return guest.spicy_stall_level == 1 and guest.resort_credits == spicy_funds-4),"actual shared spicy stall buys once with exactly four credits")
	_require(host.spicy_stall_level == 1 and host.resort_credits == spicy_funds-4 and host.tokens == wallet and host._visitor_arrival_percent() == rate+6,"spicy stalls do not change buyer arrival when island has no residents")
	host._island_seconds = Spicy.OPENING_SECONDS
	host._tick_island(0.0)
	_require(await _wait_until(func(): return guest.thirst_weather == Spicy.HEAT),"host heat replicates to guest")
	_require(host._visitor_arrival_percent() == rate+6 and guest._visitor_arrival_percent() == rate+6,"heat does not affect demand without residents")
	host.set_physics_process(false)
	_clear_queue_fixture(host)
	var wait_ms := host.trade_queue_wait_ms
	_require(wait_ms == ceili(400000.0/float(rate+6)) and wait_ms < ceili(400000.0/float(rate)),"attractions shorten host ETA formula")
	before = _economic(host)
	host._tick_trade_arrival(float(wait_ms-1)/1000.0)
	_require(host.trade_queue_visible == 0 and _residents(host).is_empty(),"no resident prematurely before a real arrived slot")
	host._tick_trade_arrival(0.001)
	_require(await _wait_until(func(): return guest.trade_queue_visible == 1),"actual tourist arrival replicates independent of residents")
	host._tick_trade_arrival(12.0)
	_require(host.trade_queue_visible == 3 and _residents(host).is_empty() and _residents(guest).is_empty() and _economic(host) == before,"buyer queue never grants permanent settlers")
	_require(host.resident_capacity() == 5 and guest.resident_capacity() == 5,"first completed huts have five beds")
	host.resident_voyage_ms = 0 # start an uncontended timer for exact fixture
	_tour_ferry(host)
	var start_ms := host.resident_voyage_ms
	_require(start_ms > 0 and start_ms <= Ferry.voyage_ms(0,host.tourism),"base ferry arms without immediately delivering")
	host._tick_resident_ferry(float(start_ms-1)/1000.0)
	_require(_residents(host).is_empty() and host.resident_voyage_ms > 0,"ferry has not landed one millisecond early")
	host._tick_resident_ferry(0.001)
	_require(await _wait_until(func(): return _residents(guest).size() == 1),"base ferry brings one resident at landing")
	_require(host.trade_queue_visible == 3 and _economic(host) == before,"ferry is independent of buyer queue and economy")
	var quote := host.trade_quote_ml()
	var quote_price := host.trade_price_units()
	_require(host._visitor_arrival_percent() == rate+6+25+4 and guest._visitor_arrival_percent() == rate+6+25+4,"resident heat and spicy level one add exactly +29 to future arrival pace")
	host._island_seconds = Spicy.OPENING_SECONDS + Spicy.PHASE_SECONDS[0]
	host._tick_island(0.0)
	_require(await _wait_until(func(): return guest.thirst_weather == Spicy.CALM),"host quiet weather replicates")
	_require(host._visitor_arrival_percent() == rate+6+4 and host.trade_quote_ml() == quote and host.trade_price_units() == quote_price and _economic(host) == before,"weather changes wait only; quote, price, cargo, water and posted economy unchanged")
	_tour_ferry(host) # depart on the next host step before measuring the in-flight upgrade
	host.set_physics_process(true)
	await _near(host,guest,Balance.SHOP)
	var trip_progress := host.resident_voyage_ms
	await _buy_ship(host,guest,0)
	_require(trip_progress > 0 and host.resident_voyage_ms <= trip_progress,"upgrading while underway never resets the trip")
	host.set_physics_process(false)
	var one := _residents(host).duplicate()
	before = _economic(host)
	host.resident_voyage_ms = 0
	_finish_voyage(host)
	_require(await _wait_until(func(): return _residents(guest).size() == 3),"upgraded ship brings two independently of full buyer queue")
	_finish_voyage(host)
	_require(await _wait_until(func(): return _residents(guest).size() == 5),"ship fills first completed housing capacity")
	host._tick_resident_ferry(60.0)
	_require(_residents(host).slice(0,1) == one and _residents(host).size() == 5 and host.resident_voyage_ms == 0 and _economic(host) == before,"full housing stops voyages, no displacement or side effects")
	# With all prerequisites met, exercise each actual paid upgrade through its cap.
	host.set_physics_process(true)
	host.tourism = {"port":10,"beach":10,"cabins":10}
	host.resort = {"roads":10,"power":10,"services":10}
	host.resort_credits = 10000
	host._send_world()
	await _near(host,guest,Balance.SHOP)
	for rank in range(1,Attractions.MAX_RANK):
		for line: String in Attractions.KEYS:
			await _buy(host,guest,line,rank)
	var max_funds := host.resort_credits
	for line: String in Attractions.KEYS:
		guest.purchase_local("attraction_" + line,Attractions.MAX_RANK)
		guest.purchase_local("attraction_" + line,Attractions.MAX_RANK-1)
	await create_timer(0.15).timeout
	_require(_state(host) == {"statue":10,"tower":10,"fountain":10} and host.resort_credits == max_funds and Attractions.arrival_bonus_percent(_state(host)) == 60,"Lv10 has exactly +60 and stale/out-of-range repeated purchases never charge")
	host.set_physics_process(false)
	host.set_physics_process(true)
	for rank in range(1,Ferry.MAX_RANK):
		await _buy_ship(host,guest,rank)
	var ship_funds := host.resort_credits
	guest.purchase_local("resident_ship",Ferry.MAX_RANK)
	guest.purchase_local("resident_ship",Ferry.MAX_RANK-1)
	await create_timer(0.13).timeout
	_require(host.resident_ship_level == 10 and host.resort_credits == ship_funds,"max ship and stale level never charge")
	host.set_physics_process(false)
	var five := _residents(host).duplicate()
	before = _economic(host)
	host.resident_voyage_ms = 0
	_finish_voyage(host)
	_require(await _wait_until(func(): return _residents(guest).size() == 25),"max ferry capacity exactly twenty")
	_finish_voyage(host)
	_require(await _wait_until(func(): return _residents(guest).size() == Ferry.MAX_RESIDENTS),"vacant beds limit final ferry to hard cap thirty")
	_require(_residents(host).slice(0,5) == five and _residents(host).size() == 30 and _economic(host) == before,"cap doesn't displace old residents or create side effects")
	for style in _residents(host):
		_require(style is int and int(style) >= 0 and int(style) < 10,"resident uses a valid buyer model style")
	var residents := _residents(host).duplicate()
	var attraction := _state(host).duplicate()
	var credits := host.resort_credits
	var jobs := host.odd_orders.duplicate()
	host.set_physics_process(true)
	await _restore(host,guest,store)
	_require(_residents(host) == residents and _residents(guest) == residents and _state(host) == attraction and _state(guest) == attraction and guest.resort_credits == credits and guest.resident_ship_level == 10 and host.resident_ship_level == 10 and guest.spicy_stall_level == 1 and host.spicy_stall_level == 1 and guest.odd_orders == jobs,"permanent residents and attraction ranks persist while prior jobs survive as usual")

func _compat_load(host: Session, old_store: Session.WorldStore, baseline: Dictionary) -> void:
	var raw := baseline.duplicate(true)
	raw.erase("attractions")
	raw.erase("residents")
	raw.erase("resident_ship_level")
	raw.erase("spicy_stall_level")
	raw.merge({"version":18,"revision":7,"tokens":37*Token,"tank_units":9750,"buckets":[false,true],
		"trade_tool_tiers":[0,3],"tank_level":1,"cargo":[0,26750],"survey_mask":5,"courier_done":2,
		"tourism":{"port":4,"beach":3,"cabins":2},"resort":{"roads":2,"power":1,"services":1},"resort_credits":47,
		"scoop_masks":[0,7],"scoop_equipped":[0,3],"odd_orders":{"bulk_ml":7350,"timed_done":true}},true)
	var file := FileAccess.open(old_store._legacy_path(1),FileAccess.WRITE)
	_require(file != null,"write v18 fixture")
	if file == null:
		return
	file.store_var(raw)
	file.close()
	host.open(true,"127.0.0.1",MigrationPort,old_store,true)
	_require(host.peer != null and _state(host) == Attractions.initial() and _residents(host).is_empty() and host.cargo == raw.cargo and host.tokens == raw.tokens and host.tourism == raw.tourism and host.resort == raw.resort and host.odd_orders == raw.odd_orders,"v18 migrates default new state with existing jobs and progress")
	host.close("")
	var upgraded := old_store.load_latest(Session.START_WATER)
	_require(upgraded.get("version") == 19 and int(upgraded.get("revision",0)) > 7 and upgraded.get("attractions") == Attractions.initial() and upgraded.get("residents") == [] and upgraded.get("resident_ship_level") == 0 and upgraded.get("spicy_stall_level") == 0,"migration rewritten as v19")
