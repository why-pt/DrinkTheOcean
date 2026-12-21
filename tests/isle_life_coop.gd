extends SceneTree

const Session = preload("res://network/session.gd")
const Map = preload("res://gameplay/open_map.gd")
const Balance = Session.Balance
const PORT := 35516
const TOKEN := 10000
const FUNDING := 20 * TOKEN
const BASE_WALLET := 4 * TOKEN
const SURVEY_TOTAL := 16 * TOKEN
const BOARD := Vector2(-1.65, 2.55)
const LANDMARKS := [Vector2(-32,48), Vector2(0,49), Vector2(36,46), Vector2(-8,100)]
const DESTINATIONS := [0,2,3]
const DURATIONS := [48,56,85]
const REWARDS := [8,10,14]
var errors := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func _require(ok: bool, label: String) -> void:
	if not ok:
		errors.append(label)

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
	_require(await _wait_until(func(): return guest.positions.has(id) and Vector2(guest.positions[id]).distance_to(point) < 0.1), "peer reached test anchor %s" % point)

func _reopen(s: Session, guest: Session, store: Session.WorldStore, wallet: int, done: int) -> void:
	guest.close("")
	await _wait_until(func(): return s.positions.size() == 1)
	s.close("")
	s.open(true, "127.0.0.1", PORT, store, true)
	_require(s.peer != null and s.survey_mask == 15 and s.courier_done == done and s.courier_remaining_ms == 0 and s.tokens == wallet, "resume preserves counters and drops active timer")
	guest.open(false, "127.0.0.1", PORT)
	_require(await _wait_until(func(): return s.positions.size() == 2 and guest.trade_mode and guest.survey_mask == 15 and guest.courier_done == done and guest.courier_remaining_ms == 0 and guest.tokens == wallet), "rejoin replicates both counters and wallet")

func _courier_route_seconds(destination: Vector2) -> float:
	var route: Array[Vector2] = [BOARD, Vector2.ZERO, Vector2(-1,5), Vector2(-2,10.8), Vector2(-8,14), Vector2(-8.6,19), Vector2(-8,25), Vector2(-7,34), destination]
	var seconds := 0.0
	for i in range(1, route.size()):
		var p := route[i - 1]
		var finish := route[i]
		var n := ceili(p.distance_to(finish) / 0.10)
		for j in range(1, n + 1):
			var q := route[i - 1].lerp(finish, float(j) / n)
			if not Map.walk(p, q).is_equal_approx(q):
				return -1.0
			seconds += p.distance_to(q) / (3.5 * Map.walk_speed(p, Map.TIDE_FULL))
			p = q
	return seconds

func _run() -> void:
	for landmark: Vector2 in LANDMARKS:
		_require(Map.walkable(landmark) and Map.walkable(landmark + Vector2(0.25, 0.25)), "landmark has walkable approach %s" % landmark)
	_require(Map.walkable(BOARD), "courier board reachable")
	for i in DESTINATIONS.size():
		var route_time := _courier_route_seconds(LANDMARKS[DESTINATIONS[i]])
		_require(route_time > 0.0 and route_time < DURATIONS[i], "courier %d route remains below its deadline" % i)
		print("COURIER ROUTE %d %.1f / %ds" % [i + 1, route_time, DURATIONS[i]])
	var host := Session.new()
	host.name = "Session"
	root.add_child(host)
	var store := Session.WorldStore.new("user://isle_life_test_%d" % OS.get_process_id())
	host.open(true, "127.0.0.1", PORT, store, false, true)
	var sub := Node.new()
	sub.name = "Client"
	root.add_child(sub)
	set_multiplayer(SceneMultiplayer.new(), sub.get_path())
	var guest := Session.new()
	guest.name = "Session"
	sub.add_child(guest)
	guest.open(false, "127.0.0.1", PORT)
	var connected := await _wait_until(func(): return host.positions.size() == 2 and guest.trade_mode and not guest.connecting)
	_require(connected, "real ENet guest admission")
	if connected:
		await _exercise(host, guest, store)
	guest.close("")
	host.close("")
	for i in 2:
		if FileAccess.file_exists(store._path(i)):
			DirAccess.remove_absolute(store._path(i))
	if errors.is_empty():
		print("ISLE LIFE HOST/GUEST PASS")
	else:
		printerr("ISLE LIFE FAIL: ", errors)
	quit(0 if errors.is_empty() else 1)

func _exercise(host: Session, guest: Session, store: Session.WorldStore) -> void:
	var ledger := [host.ocean_used_km3, host.ocean_used_ml, host.tank_units, host.cargo.duplicate(), host.served_count, host.register_tokens]
	host.tokens = FUNDING
	host._send_world()
	await _near(host, guest, LANDMARKS[0])
	guest.isle_interact_local("survey", 0)
	await _near(host, guest, BOARD)
	guest.isle_interact_local("courier", 0)
	await create_timer(0.12).timeout
	_require(host.survey_mask == 0 and host.courier_remaining_ms == 0 and host.tokens == FUNDING, "activities locked until the team has a bucket")
	await _near(host, guest, Balance.SHOP)
	guest.purchase_local("bucket")
	_require(await _wait_until(func(): return guest.tokens == BASE_WALLET and guest.buckets[1]), "one player's bucket unlocks team activities")
	guest.isle_interact_local("survey", 0)
	guest.isle_interact_local("courier", 0)
	await create_timer(0.12).timeout
	_require(host.survey_mask == 0 and host.courier_remaining_ms == 0 and host.tokens == BASE_WALLET, "out-of-range survey/courier do not grant reward or start timer")

	for index in LANDMARKS.size():
		await _near(host, guest, LANDMARKS[index])
		var before := BASE_WALLET + (2 * index) * TOKEN
		var expected := before + (2 + (8 if index == 3 else 0)) * TOKEN
		var mask := (1 << (index + 1)) - 1
		guest.isle_interact_local("survey", index + 1)
		guest.isle_interact_local("survey", index)
		host.isle_interact_local("survey", index)
		_require(await _wait_until(func(): return guest.survey_mask == mask and guest.tokens == expected), "survey %d grants one reward; fourth gives final bonus once" % index)
		guest.isle_interact_local("survey", index)
		await create_timer(0.12).timeout
		_require(host.survey_mask == mask and host.tokens == expected, "replaying survey %d is a no-op" % index)

	var wallet := BASE_WALLET + SURVEY_TOTAL
	_require(host.survey_mask == 15 and host.tokens == wallet, "four surveys give 16 tokens total")
	await _near(host, guest, BOARD)
	guest.isle_interact_local("courier", 0)
	_require(await _wait_until(func(): return guest.courier_remaining_ms > 0), "courier starts at board")
	_require(host.courier_remaining_ms > 46500 and host.courier_remaining_ms <= 48000, "first courier timer uses 48 seconds")
	await _near(host, guest, LANDMARKS[DESTINATIONS[0]])
	host._tick_isle_activities(49.0)
	_require(await _wait_until(func(): return guest.courier_remaining_ms == 0), "courier expires on authoritative host timer")
	guest.isle_interact_local("courier", 0)
	await create_timer(0.12).timeout
	_require(host.courier_done == 0 and host.tokens == wallet and host.courier_remaining_ms == 0, "expired courier cannot finish at destination")

	for order in DESTINATIONS.size():
		await _near(host, guest, BOARD)
		guest.isle_interact_local("courier", order)
		_require(await _wait_until(func(): return guest.courier_remaining_ms > 0), "courier %d starts at board" % order)
		_require(host.courier_remaining_ms > (DURATIONS[order] - 2) * 1000 and host.courier_remaining_ms <= DURATIONS[order] * 1000, "configured timer %d" % order)
		if order == 1:
			await _reopen(host, guest, store, wallet, 1)
			await _near(host, guest, BOARD)
			guest.isle_interact_local("courier", order)
			_require(await _wait_until(func(): return guest.courier_remaining_ms > 0), "dropped courier can be restarted after resume")
		if order > 0:
			guest.isle_interact_local("courier", order - 1)
		await _near(host, guest, LANDMARKS[(DESTINATIONS[order] + 1) % LANDMARKS.size()])
		guest.isle_interact_local("courier", order)
		await create_timer(0.12).timeout
		_require(host.courier_done == order and host.tokens == wallet, "wrong destination does not complete courier")
		await _near(host, guest, LANDMARKS[DESTINATIONS[order]])
		guest.isle_interact_local("courier", order)
		host.isle_interact_local("courier", order)
		wallet += int(REWARDS[order]) * TOKEN
		_require(await _wait_until(func(): return guest.courier_done == order + 1 and guest.tokens == wallet and guest.courier_remaining_ms == 0), "courier %d exact shared reward once" % order)
		await _near(host, guest, BOARD)
		guest.isle_interact_local("courier", order)
		await create_timer(0.12).timeout
		_require(host.courier_done == order + 1 and host.courier_remaining_ms == 0 and host.tokens == wallet, "stale expected count cannot start the next courier")

	guest.isle_interact_local("courier", 3)
	await create_timer(0.12).timeout
	_require(host.courier_done == 3 and host.courier_remaining_ms == 0 and host.tokens == (4 + 16 + 32) * TOKEN, "all three courier rewards total 32 tokens, no fourth run")
	_require([host.ocean_used_km3, host.ocean_used_ml, host.tank_units, host.cargo, host.served_count, host.register_tokens] == ledger, "activities do not mint/consume water or sell orders")
	await _reopen(host, guest, store, wallet, 3)
