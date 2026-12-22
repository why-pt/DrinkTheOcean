extends SceneTree

const Session = preload("res://network/session.gd")
const Odd = preload("res://economy/odd_orders.gd")
const Rules = preload("res://economy/trade_rules.gd")
const Map = preload("res://gameplay/open_map.gd")
const Balance = Session.Balance
const Port := 35533
const MigrationPort := 35534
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
	var store := Session.WorldStore.new("user://isle_odd_orders_%d" % OS.get_process_id())
	var legacy := Session.WorldStore.new("user://isle_odd_orders_legacy_%d" % OS.get_process_id())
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
	_route_probe()
	for storage in [store, legacy]:
		for i in 2:
			if FileAccess.file_exists(storage._path(i)):
				DirAccess.remove_absolute(storage._path(i))
	if failures.is_empty():
		print("ISLE ODD ORDERS HOST/GUEST PASS")
	else:
		printerr("ISLE ODD ORDERS FAIL: ", failures)
	quit(0 if failures.is_empty() else 1)

func _state(s: Session) -> Dictionary:
	return s.get("odd_orders")

func _remaining(s: Session) -> int:
	return int(s.get("odd_remaining_ms"))

func _nonce(s: Session) -> int:
	return int(s.get("odd_attempt"))

func _action(s: Session, kind: String, expected: int) -> void:
	s.call("odd_order_local",kind,expected)

func _snapshot(s: Session) -> Array:
	return [s.cargo.duplicate(), s.ocean_used_km3, s.ocean_used_ml, s.tank_units, s.served_count,
		s.register_tokens, s.courier_done, s.courier_remaining_ms]

func _resume(host: Session, guest: Session, store: Session.WorldStore) -> void:
	guest.close("")
	await _wait_until(func(): return host.positions.size() == 1)
	host.close("")
	host.open(true, "127.0.0.1", Port, store, true)
	_require(host.peer != null,"host successfully reopened")
	guest.open(false,"127.0.0.1",Port)
	_require(await _wait_until(func(): return not guest.connecting and host.positions.size() == 2 and guest.trade_mode),"same guest reconnects")

func _fill(host: Session, guest: Session, seat: int) -> void:
	await _near(host,guest,Session.DRINK_AT)
	var prior := int(host.cargo[seat])
	var capacity := host.trade_carry_capacity(seat)
	var ocean := host.ocean_used_ml
	var actor := host if seat == 0 else guest
	actor.interact_local()
	_require(await _wait_until(func(): return guest.cargo[seat] == capacity and guest.ocean_used_ml == ocean+capacity-prior),"ordinary ocean draw reaches capacity over ENet seat %d" % seat)
	_require(host.ocean_used_ml == ocean+capacity-prior,"ocean debit matches cargo gain")

func _exercise(host: Session, guest: Session, store: Session.WorldStore) -> void:
	_require(_state(host) == Odd.initial() and _state(guest) == Odd.initial() and _remaining(host) == 0,"fresh special order state")
	host.tokens = Funding
	host._send_world()
	await _near(host,guest,Odd.BOARD_AT)
	_action(guest,"timed",_nonce(guest))
	_action(guest,"bulk",0)
	await create_timer(0.13).timeout
	_require(_state(host) == Odd.initial() and _remaining(host) == 0 and host.tokens == Funding,"both orders locked before bucket")
	await _near(host,guest,Balance.SHOP)
	host.purchase_local("bucket")
	guest.purchase_local("bucket")
	_require(await _wait_until(func(): return guest.buckets == [true,true]),"both seats buy ordinary buckets")
	host.purchase_local("tool",1)
	guest.purchase_local("tool",1)
	_require(await _wait_until(func(): return guest.trade_tool_tier(0) == 2 and guest.trade_tool_tier(1) == 2),"both seats purchase 8L canisters")
	await _fill(host,guest,0)
	await _fill(host,guest,1)
	var before := _snapshot(host)
	var wallet := host.tokens
	_action(guest,"bulk",0)
	await create_timer(0.13).timeout
	_require(_snapshot(host) == before and _state(host) == Odd.initial() and host.tokens == wallet,"wrong-position bulk never consumes cargo or pays")
	await _near(host,guest,Odd.BOARD_AT)
	_action(guest,"bulk",0)
	_action(guest,"bulk",0)
	_require(await _wait_until(func(): return int(_state(guest).bulk_ml) == 8000 and guest.cargo == [8000,0]),"guest contributes 8L once")
	_require(_state(host).bulk_ml == 8000 and host.tokens == wallet and host.ocean_used_ml == before[2],"unfinished bulk never pays and does not drain ocean twice")
	_action(guest,"timed",_nonce(guest))
	_require(await _wait_until(func(): return _remaining(guest) > 0),"actual guest starts shared 55-second order")
	var attempt := _nonce(host)
	_require(_remaining(host) <= Odd.TIMED_LIMIT_MS and _remaining(host) > Odd.TIMED_LIMIT_MS - 300,"timer uses actual configured deadline")
	var cargo_now := _snapshot(host)
	_action(host,"timed",attempt)
	await create_timer(0.13).timeout
	_require(_snapshot(host) == cargo_now and host.tokens == wallet and _nonce(host) == attempt,"wrong-position delivery cannot finish or restart")
	await _near(host,guest,Odd.DELIVERY_AT)
	_action(guest,"timed",attempt)
	await create_timer(0.13).timeout
	_require(_snapshot(host) == cargo_now and host.tokens == wallet and _remaining(host) > 0,"empty guest cargo cannot fulfill")
	_force_expire(host)
	_require(await _wait_until(func(): return _remaining(guest) == 0),"expired delivery is replicated")
	_action(host,"timed",attempt)
	await create_timer(0.13).timeout
	_require(_snapshot(host) == cargo_now and host.tokens == wallet and not _state(host).timed_done,"expired deep-inland handoff doesn't debit or pay")
	await _near(host,guest,Odd.BOARD_AT)
	_action(host,"timed",_nonce(host))
	_require(await _wait_until(func(): return _remaining(guest) > 0),"fresh attempt after expire")
	await _resume(host,guest,store)
	_require(_state(host) == {"bulk_ml":8000,"timed_done":false} and _state(guest) == _state(host) and _remaining(host) == 0 and _remaining(guest) == 0 and host.cargo == [8000,0] and host.tokens == wallet,"v18 resumes partial bulk/cargo, clears transient active deadline")
	await _near(host,guest,Odd.BOARD_AT)
	_action(host,"bulk",8000)
	_action(host,"bulk",8000)
	_require(await _wait_until(func(): return int(_state(guest).bulk_ml) == 12000 and guest.cargo == [4000,0] and guest.tokens == wallet+32*Token),"host adds only last 4L, grants bulk reward once")
	_action(guest,"bulk",12000)
	await create_timer(0.12).timeout
	_require(host.tokens == wallet+32*Token and host.cargo == [4000,0] and host.ocean_used_ml == 16000,"completed bulk can't pay or charge again")
	await _fill(host,guest,1)
	await _near(host,guest,Odd.BOARD_AT)
	_action(host,"timed",_nonce(host))
	_require(await _wait_until(func(): return _remaining(guest) > 0),"host starts final handoff order")
	var final_nonce := _nonce(guest)
	await _near(host,guest,Odd.DELIVERY_AT)
	_action(guest,"timed",final_nonce-1)
	await create_timer(0.13).timeout
	_require(host.cargo == [4000,8000] and host.tokens == wallet+32*Token and not _state(host).timed_done,"stale nonce denies otherwise valid timed delivery")
	_action(guest,"timed",final_nonce)
	_action(guest,"timed",final_nonce)
	_require(await _wait_until(func(): return bool(_state(guest).timed_done) and guest.cargo == [4000,5000] and guest.tokens == wallet+46*Token),"other seat completes timed delivery from own cargo once")
	_require(_state(host) == {"bulk_ml":12000,"timed_done":true} and _remaining(host) == 0,"completed flag and consumed timer authoritative")
	_require(host.ocean_used_ml == int(host.cargo[0])+int(host.cargo[1])+12000+3000 and host.ocean_used_km3 == 0,"whole observed ocean volume conserved in two deliveries and cargo")
	_require(host.served_count == before[4] and host.register_tokens == before[5] and host.courier_done == before[6] and host.courier_remaining_ms == before[7] and host.tank_units == before[3],"regular checkout, tank and courier unaffected")
	await _near(host,guest,Odd.BOARD_AT)
	_action(guest,"timed",_nonce(guest))
	await create_timer(0.12).timeout
	_require(_remaining(host) == 0 and host.tokens == wallet+46*Token,"timed order is a one-time reward")
	await _resume(host,guest,store)
	_require(_state(host) == {"bulk_ml":12000,"timed_done":true} and _state(guest) == _state(host) and _remaining(guest) == 0 and guest.cargo == [4000,5000] and guest.tokens == wallet+46*Token,"completed bulk and timed reward persist across rejoin")

func _force_expire(host: Session) -> void:
	host.call("_tick_odd_orders",float(_remaining(host))/1000.0 + 0.001)

func _compat_load(host: Session, old_store: Session.WorldStore, baseline: Dictionary) -> void:
	var raw := baseline.duplicate(true)
	raw.erase("odd_orders")
	raw.merge({"version":17, "revision":7,"tokens":37*Token,"tank_units":9750,"buckets":[false,true],
		"trade_tool_tiers":[0,3],"tank_level":1,"cargo":[0,26750],"survey_mask":5,"courier_done":2,
		"tourism":{"port":4,"beach":3,"cabins":2},"resort":{"roads":2,"power":1,"services":1},"resort_credits":47,
		"scoop_masks":[0,7],"scoop_equipped":[0,3]},true)
	var file := FileAccess.open(old_store._legacy_path(1),FileAccess.WRITE)
	_require(file != null,"write v17 fixture")
	if file == null:
		return
	file.store_var(raw)
	file.close()
	host.open(true,"127.0.0.1",MigrationPort,old_store,true)
	_require(host.peer != null and _state(host) == Odd.initial() and _remaining(host) == 0 and host.cargo == raw.cargo and host.tokens == raw.tokens and host.tourism == raw.tourism and host.resort == raw.resort and host.scoop_equipped == raw.scoop_equipped,"v17 migrates with zero odd orders; existing gear, resort, tourism and stock persist")
	host.close("")
	var upgraded := old_store.load_latest(Session.START_WATER)
	_require(upgraded.get("version") == 19 and int(upgraded.get("revision",0)) > 7 and upgraded.get("odd_orders") == Odd.initial(),"migration rewritten as v19")


func _route_probe() -> void:
	var route: Array[Vector2] = [Odd.BOARD_AT, Vector2(-1,5), Vector2(-2,10.8), Vector2(-8,14), Vector2(-8.6,19), Vector2(-8,25), Vector2(-7,34), Vector2(36,46), Odd.DELIVERY_AT]
	var seconds := 0.0
	for i in range(1,route.size()):
		var point := route[i-1]
		var steps := ceili(point.distance_to(route[i]) / 0.12)
		for j in range(1,steps+1):
			var target := route[i-1].lerp(route[i],float(j)/float(steps))
			var surface := Map.TIDE_FULL + 0.12
			if not Map.walkable(target,surface) or Map.walk(point,target,surface).distance_to(target) > 0.002:
				_require(false,"timed route blocked at %s" % target)
				return
			seconds += point.distance_to(target)/(3.5*Map.walk_speed(point,surface))
			point = target
	_require(seconds < float(Odd.TIMED_LIMIT_MS)/1000.0-10.0,"high tide timing leaves meaningful margin")
	print("ODD ORDER HIGH-TIDE ROUTE ",seconds," seconds nominal")
