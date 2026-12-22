extends SceneTree

const Session = preload("res://network/session.gd")
const Gear = preload("res://economy/isle_scoop_gear.gd")
const Rules = preload("res://economy/trade_rules.gd")
const Map = preload("res://gameplay/open_map.gd")
const Balance = Session.Balance
const Port := 35531
const MigrationPort := 35532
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
	var store := Session.WorldStore.new("user://isle_scoop_gear_%d" % OS.get_process_id())
	var legacy := Session.WorldStore.new("user://isle_scoop_gear_legacy_%d" % OS.get_process_id())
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
		print("ISLE SCOOP GEAR HOST/GUEST PASS")
	else:
		printerr("ISLE SCOOP GEAR FAIL: ", failures)
	quit(0 if failures.is_empty() else 1)

func _mask(s: Session) -> Array:
	return s.get("scoop_masks")

func _equipped(s: Session) -> Array:
	return s.get("scoop_equipped")

func _request_gear(guest: Session, prefix: String, gear: int, expected: int) -> void:
	guest.purchase_local(prefix + str(gear), expected)

func _buy_gear(host: Session, guest: Session, gear: int, expected: int) -> void:
	var target := int(_mask(host)[1]) | Gear.bit(gear)
	var wallet := host.tokens
	var price := Gear.price(gear) * Token
	_request_gear(guest, "scoop_buy_", gear, expected)
	_request_gear(guest, "scoop_buy_", gear, expected)
	_require(await _wait_until(func(): return _mask(guest)[1] == target and guest.tokens == wallet-price), "purchase %d owned once and replicates" % gear)
	await create_timer(0.08).timeout
	_require(_mask(host) == [0,target] and host.tokens == wallet-price and _equipped(host)[1] == expected, "gear %d charge is exact and ownership personal; not auto-equipped" % gear)

func _equip(host: Session, guest: Session, gear: int, expected: int) -> void:
	var wallet := host.tokens
	_request_gear(guest, "scoop_equip_", gear, expected)
	_require(await _wait_until(func(): return _equipped(guest) == [0,gear]), "guest equips own gear %d" % gear)
	_require(_equipped(host) == [0,gear] and host.tokens == wallet, "equipping is personal and free")

func _fill(host: Session, guest: Session, at: Vector2, gain: int) -> void:
	await _near(host, guest, at)
	var before := int(host.cargo[1])
	var prior_ml := host.ocean_used_ml
	var prior_km := host.ocean_used_km3
	guest.interact_local()
	if gain > 0:
		_require(await _wait_until(func(): return guest.cargo[1] == before+gain and guest.ocean_used_ml == prior_ml+gain), "actual guest draws exact +%d at %s" % [gain, at])
	else:
		await create_timer(0.12).timeout
	_require(host.cargo == [0,before+gain] and host.ocean_used_ml == prior_ml+gain and host.ocean_used_km3 == prior_km, "ocean and private cargo agree exactly for draw %d" % gain)

func _deposit(host: Session, guest: Session, expected: int, at := Balance.TRADE_TANK) -> void:
	await _near(host, guest, at)
	var before := int(host.cargo[1])
	var tank := host.tank_units
	var prior := host.ocean_used_ml
	guest.interact_local()
	_require(await _wait_until(func(): return guest.cargo[1] == before-expected and guest.tank_units == tank+expected), "exact tank transfer %d" % expected)
	_require(host.cargo == [0,before-expected] and host.tank_units == tank+expected and host.ocean_used_ml == prior, "deposit conserves total, ocean unchanged")

func _last_tier(host: Session, guest: Session, item: String, level: int, next: int) -> void:
	guest.purchase_local(item, level)
	_require(await _wait_until(func(): return (guest.tank_level if item == "tank" else guest.trade_tool_tier(1)) == next), "real %s progression %d to %d" % [item,level,next])
	_require((host.tank_level if item == "tank" else host.trade_tool_tier(1)) == next, "host %s level %d" % [item,next])

func _exercise(host: Session, guest: Session, store: Session.WorldStore) -> void:
	_require(_mask(host) == [0,0] and _equipped(host) == [0,0] and _mask(guest) == [0,0], "all new worlds start with standard gear")
	host.tokens = Funding
	host._send_world()
	await _near(host, guest, Balance.SHOP)
	_request_gear(guest, "scoop_buy_", Gear.LADLE, 0)
	await create_timer(0.12).timeout
	_require(_mask(host) == [0,0] and host.tokens == Funding, "tier-locked scoop not charged")
	guest.purchase_local("bucket")
	_require(await _wait_until(func(): return guest.trade_tool_tier(1) == 1), "ordinary bucket unchanged")
	var wallet := host.tokens
	await _near(host, guest, Session.DRINK_AT)
	_request_gear(guest, "scoop_buy_", Gear.LADLE, 0)
	await create_timer(0.12).timeout
	_require(_mask(host) == [0,0] and host.tokens == wallet, "outside purchase denied")
	await _near(host, guest, Balance.SHOP)
	_request_gear(guest, "scoop_buy_", Gear.LADLE, 1)
	_request_gear(guest, "scoop_buy_", Gear.HOSE, 0)
	_request_gear(guest, "scoop_equip_", Gear.LADLE, 0)
	await create_timer(0.12).timeout
	_require(_mask(host) == [0,0] and _equipped(host) == [0,0] and host.tokens == wallet, "stale buy, locked tier and unowned equip reject")
	await _buy_gear(host, guest, Gear.LADLE, 0)
	await _equip(host, guest, Gear.LADLE, 0)
	var ladle := Gear.capacity_for_tier(1,Gear.LADLE)
	_require(ladle == floori(float(Rules.TOOL_CAPACITIES_ML[1])*0.75) and guest.trade_carry_capacity(1) == ladle, "kit capacity real on guest")
	await _fill(host,guest,Session.DRINK_AT,ladle)
	await _near(host,guest,Balance.SHOP)
	_request_gear(guest, "scoop_equip_", Gear.BASE, Gear.LADLE)
	await create_timer(0.12).timeout
	_require(_equipped(host) == [0,Gear.LADLE] and host.cargo[1] == ladle, "non-empty cargo denies equipment swap")
	host.tank_units = host.tank_capacity()-250 # deterministically create a nearly full reservoir
	await _deposit(host,guest,250)
	await _fill(host,guest,Session.DRINK_AT,250)
	host.tank_units = 0 # reset fixture only between tests
	await _deposit(host,guest,ladle)
	await _near(host,guest,Balance.SHOP)
	_request_gear(guest,"scoop_equip_",Gear.BASE,0)
	await create_timer(0.12).timeout
	_require(_equipped(host)[1] == Gear.LADLE,"stale empty equipment swap still denied")
	await _last_tier(host,guest,"tool",1,2)
	await _buy_gear(host,guest,Gear.HOSE,Gear.LADLE)
	await _equip(host,guest,Gear.HOSE,Gear.LADLE)
	var hose := Gear.capacity_for_tier(2,Gear.HOSE)
	var at := Session.DRINK_AT + Vector2(1.60,-1.40)
	_require(Map.walkable(at, Map.TIDE_FULL) and host.trade_can_draw_at(at,1) and not host.trade_can_draw_at(at,0), "extended shore target is walkable at high tide and only the hose reaches it")
	await _fill(host,guest,Session.DRINK_AT + Vector2(0,-2.60),0)
	await _fill(host,guest,at,hose)
	host.tank_units = host.tank_capacity()-500
	var overlap := Session.DRINK_AT + Vector2(-2.10,0)
	_require(not host.trade_can_draw_at(overlap,1), "tank target takes priority over overlapping hose radius")
	await _deposit(host,guest,500,overlap)
	await _fill(host,guest,at,500)
	host.tank_units = 0
	await _deposit(host,guest,hose)
	await _near(host,guest,Balance.SHOP)
	await _last_tier(host,guest,"tank",0,1)
	await _last_tier(host,guest,"tool",2,3)
	await _buy_gear(host,guest,Gear.WATER_BAG,Gear.HOSE)
	await _equip(host,guest,Gear.WATER_BAG,Gear.HOSE)
	var bag := Gear.capacity_for_tier(3,Gear.WATER_BAG)
	await _fill(host,guest,at,0)
	await _fill(host,guest,Session.DRINK_AT,bag)
	host.tank_units = 0
	var capacity := host.tank_capacity()
	await _deposit(host,guest,capacity)
	_require(host.cargo[1] == bag-capacity and host.cargo[1] > 0, "bag surplus remains when tank fills")
	await _fill(host,guest,Session.DRINK_AT,0)
	host.tank_units = 0
	await _deposit(host,guest,bag-capacity)
	await _near(host,guest,Balance.SHOP)
	for level in range(1,7):
		await _last_tier(host,guest,"tank",level,level+1)
	for level in range(3,9):
		await _last_tier(host,guest,"tool",level,level+1)
	var max_bag := Gear.capacity_for_tier(9,Gear.WATER_BAG)
	_require(max_bag == 300000 and guest.trade_carry_capacity(1) == max_bag, "rank 10 maximum bag is exactly 300 L")
	await _fill(host,guest,Session.DRINK_AT,max_bag)
	wallet = host.tokens
	var ocean := host.ocean_used_ml
	guest.close("")
	await _wait_until(func(): return host.positions.size() == 1)
	host.close("")
	host.open(true,"127.0.0.1",Port,store,true)
	_require(host.peer != null and _mask(host) == [0,Gear.MAX_MASK] and _equipped(host) == [0,Gear.WATER_BAG] and host.cargo == [0,max_bag] and host.ocean_used_ml == ocean and host.tokens == wallet, "v17 max bag, ownership, wallet and ledger reopen")
	guest.open(false,"127.0.0.1",Port)
	_require(await _wait_until(func(): return not guest.connecting and _mask(guest) == [0,Gear.MAX_MASK] and _equipped(guest) == [0,Gear.WATER_BAG] and guest.cargo == [0,max_bag]), "v17 same seat resumes full max bag")

func _compat_load(host: Session, old_store: Session.WorldStore, baseline: Dictionary) -> void:
	var raw := baseline.duplicate(true)
	raw.erase("scoop_masks")
	raw.erase("scoop_equipped")
	raw.merge({"version":16,"revision":7,"tokens":37*Token,"tank_units":9750,"buckets":[false,true],
		"trade_tool_tiers":[0,3],"tank_level":1,"cargo":[0,16750],"survey_mask":5,"courier_done":2,
		"tourism":{"port":4,"beach":3,"cabins":2},"resort":{"roads":2,"power":1,"services":1},"resort_credits":47},true)
	var file := FileAccess.open(old_store._legacy_path(1), FileAccess.WRITE)
	_require(file != null,"write v16 fixture")
	if file == null:
		return
	file.store_var(raw)
	file.close()
	host.open(true,"127.0.0.1",MigrationPort,old_store,true)
	_require(host.peer != null and _mask(host) == [0,0] and _equipped(host) == [0,0] and host.cargo == raw.cargo and host.tokens == raw.tokens and host.tourism == raw.tourism and host.resort == raw.resort and host.resort_credits == raw.resort_credits, "v16 starts with base scoop without losing past progress")
	host.close("")
	var upgraded := old_store.load_latest(Session.START_WATER)
	_require(upgraded.get("version") == 19 and int(upgraded.get("revision",0)) > 7 and upgraded.get("scoop_masks") == [0,0] and upgraded.get("scoop_equipped") == [0,0], "migration rewritten as v19")
