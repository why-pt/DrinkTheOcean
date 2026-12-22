extends SceneTree

const Session = preload("res://network/session.gd")
const Growth = preload("res://economy/market_growth.gd")
const Balance = Session.Balance
const PORT := 35515
const TOKEN := 10000
const FUNDING := 200 * TOKEN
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

func _ledger(s: Session) -> Array:
	return [s.ocean_used_km3, s.ocean_used_ml, s.tank_units, s.cargo.duplicate(), s.served_count, s.register_tokens]

func _near(s: Session, guest: Session, id: int, point: Vector2) -> void:
	_place(s, 1, point)
	_place(s, id, point)
	_require(await _wait_until(func(): return guest.positions.has(id) and Vector2(guest.positions[id]).distance_to(point) < 0.1), "peer arrived at %s" % point)

func _run() -> void:
	var host := Session.new()
	host.name = "Session"
	root.add_child(host)
	var store := Session.WorldStore.new("user://market_growth_test_%d" % OS.get_process_id())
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
		print("MARKET GROWTH HOST/GUEST PASS")
	else:
		printerr("MARKET GROWTH FAIL: ", errors)
	quit(0 if errors.is_empty() else 1)

func _exercise(host: Session, guest: Session, store: Session.WorldStore) -> void:
	var id := guest.multiplayer.get_unique_id()
	_require(host.market == Growth.initial() and guest.market == Growth.initial(), "default shared market replicated")
	host.tokens = FUNDING
	host._send_world()
	await _near(host, guest, id, Session.DRINK_AT)
	guest.purchase_local("stall", 0)
	await create_timer(0.15).timeout
	_require(host.market.stall == 0 and host.tokens == FUNDING, "shop purchases require proximity")
	await _near(host, guest, id, Balance.TRADE_SHOP)
	guest.purchase_local("stall", 0)
	await create_timer(0.10).timeout
	_require(host.market.stall == 0 and host.tokens == FUNDING, "market unlock requires first personal bucket")
	host.buckets[0] = true
	host.trade_tool_tiers[0] = 1
	host._send_world()
	guest.purchase_local("advertising", 0)
	guest.purchase_local("filter", 0)
	guest.purchase_local("stall", 1)
	await create_timer(0.15).timeout
	_require(host.market == Growth.initial() and host.tokens == FUNDING, "reject ad/filter before prerequisites and skipped stall level")
	var ledger := _ledger(host)
	host.purchase_local("stall", 0)
	guest.purchase_local("stall", 0)
	_require(await _wait_until(func(): return guest.market.stall == 1 and guest.tokens == FUNDING - 20 * TOKEN), "shared stall same-level purchase charged once")
	guest.purchase_local("advertising", 0)
	_require(await _wait_until(func(): return guest.market.ad == 1 and guest.tokens == FUNDING - 30 * TOKEN), "stall enables ad and state replicates")
	guest.purchase_local("route_short", -1)
	_require(await _wait_until(func(): return guest.market.route == 0 and guest.tokens == FUNDING - 30 * TOKEN), "route selection is shared and free")
	guest.market_work_local(0)
	await create_timer(0.15).timeout
	_require(host.market.built == 0 and host.tokens == FUNDING - 30 * TOKEN, "construction denied away from route")
	# The authoritative next socket is the end of the not-yet-built segment.
	for segment in 4:
		var point := host.market_work_position()
		await _near(host, guest, id, point)
		var before: int = host.tokens
		var cost := Growth.next_segment_price(0, segment)
		if segment > 0:
			guest.market_work_local(segment - 1)
			await create_timer(0.10).timeout
			_require(host.market.built == segment and host.tokens == before, "stale segment retry has no effect")
		guest.market_work_local(segment)
		host.market_work_local(segment)
		_require(await _wait_until(func(): return guest.market.built == segment + 1 and guest.tokens == before - cost * TOKEN), "segment %d commits once to both peers" % segment)
	_require(host.market.built == 4 and host.tokens == FUNDING - 50 * TOKEN and _ledger(host) == ledger, "completed line charges exact 20 without changing water/orders")
	await _near(host, guest, id, Balance.TRADE_SHOP)
	guest.purchase_local("route_coast", -1)
	guest.purchase_local("filter", 0)
	_require(await _wait_until(func(): return guest.market.filter == 1 and guest.tokens == FUNDING - 62 * TOKEN), "filter becomes available only after construction")
	_require(host.market.route == 0, "route is locked after construction")
	await _verify_pipe(host, guest, id)

	var before_reopen := host.market.duplicate()
	var wallet: int = host.tokens
	var water := _ledger(host)
	guest.close("")
	await _wait_until(func(): return host.positions.size() == 1)
	host.close("")
	host.open(true, "127.0.0.1", PORT, store, true)
	_require(host.peer != null and host.market == before_reopen and host.tokens == wallet and _ledger(host) == water, "save/reopen preserves shared market, paid upgrades and water")
	if host.peer:
		guest.open(false, "127.0.0.1", PORT)
		_require(await _wait_until(func(): return host.positions.size() == 2 and guest.market == before_reopen), "late rejoin restores full market snapshot")

func _verify_pipe(host: Session, guest: Session, id: int) -> void:
	# Positive pressure must be restored by P at (only) the installed outlet.
	host.market.pressure = 42
	host._send_world()
	await _near(host, guest, id, Balance.TRADE_SHOP)
	guest.market_work_local(4)
	await create_timer(0.15).timeout
	_require(host.market.pressure == 42, "outlet cleaning rejected from the shop")
	await _near(host, guest, id, Growth.ROUTES[0][4])
	var wallet: int = host.tokens
	guest.market_work_local(4)
	_require(await _wait_until(func(): return guest.market.pressure == 100), "cleaning a fitted outlet restores pressure on both peers")
	_require(host.tokens == wallet and host.market.built == 4, "cleaning is free and does not add a section")

	# Freeze host physics for an exact sequence of quarter-second pipe advances;
	# ENet still polls and the guest receives authoritative snapshots.
	host.set_physics_process(false)
	host.tank_units = 500
	host.market_pipe_ready_ml = 0
	host._pipe_elapsed = 0.0
	host._market_head_wait = 1000.0
	var water := [host.ocean_used_km3, host.ocean_used_ml, host.tank_units, host.cargo.duplicate()]
	var ticket: int = host.served_count
	host._tick_market(0.25)
	_require(host.market_pipe_ready_ml > 0 and host.market_pipe_ready_ml <= host.tank_units and host.served_count == ticket and [host.ocean_used_km3, host.ocean_used_ml, host.tank_units, host.cargo] == water, "pipe ready water is a subset, never a new fill")
	host._market_head_wait = 0.0
	var pending := Session.BuyerEventRules.EventKind.TOURIST_PHOTO
	host.event_kind = pending
	host._tick_market(0.25)
	_require(host.market_pipe_ready_ml == 500 and host.served_count == ticket and host.tank_units == 500 and host.event_kind == pending, "a pending special event pauses automatic sales without being lost")
	host._clear_gift()
	host._tick_market(0.25)
	_require(await _wait_until(func(): return guest.served_count == ticket + 1 and guest.tank_units == 0 and guest.register_tokens == TOKEN), "completed line auto-serves an ordinary order with exact price and water")
	_require(host.ocean_used_km3 == water[0] and host.ocean_used_ml == water[1] and host.market_pipe_ready_ml == 0 and host.market.pressure == 99, "auto-service debits tank once, not ocean; pressure wears normally")
	host.served_count = 10
	host.intro_grant_paid = true
	host.arrival_snapshot = Session.BuyerArrivalRules.initial(10)
	host.arrival_snapshot["version"] = 1
	host._refresh_queue_preview()
	host._market_head_wait = 0.0
	host.tank_units = 1000
	host.market_pipe_ready_ml = 1000
	host._send_world()
	_require(host.trade_buyer_index() == 6, "fixture selected the Scientist")
	host._tick_market(0.25)
	_require(host.served_count == 10 and host.tank_units == 1000, "automatic line never sells a Scientist order")
	host.interact_local()
	_require(await _wait_until(func(): return guest.served_count == 11 and guest.tank_units == 250 and guest.register_tokens == TOKEN + 15000), "manual E still serves the Scientist normally")
	host.set_physics_process(true)
