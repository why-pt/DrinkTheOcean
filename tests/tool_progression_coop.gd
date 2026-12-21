extends SceneTree

const Session = preload("res://network/session.gd")
const Balance = Session.Balance
const Port := 35512
const Token := 10000
const Funding := 200 * Token
const CarryPoint := 1000000000000000
var failures := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func _require(condition: bool, label: String) -> void:
	if not condition:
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

func _funded_state(s: Session) -> Array:
	return [s.tokens, s.trade_tool_tiers.duplicate(), s.tank_level, s.cargo.duplicate()]

func _run() -> void:
	var host := Session.new()
	host.name = "Session"
	root.add_child(host)
	var store := Session.WorldStore.new("user://tool_progression_test_%d" % OS.get_process_id())
	host.open(true, "127.0.0.1", Port, store, false, true)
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
	for i in 2:
		if FileAccess.file_exists(store._path(i)):
			DirAccess.remove_absolute(store._path(i))
	if failures.is_empty():
		print("TOOL PROGRESSION HOST/GUEST PASS")
	else:
		printerr("TOOL PROGRESSION FAIL: ", failures)
	quit(0 if failures.is_empty() else 1)

func _exercise(host: Session, guest: Session, store: Session.WorldStore) -> void:
	var id := guest.multiplayer.get_unique_id()
	host.tokens = Funding
	host._send_world()
	_place(host, 1, Balance.SHOP)
	_place(host, id, Session.DRINK_AT)
	await _wait_until(func(): return guest.tokens == Funding and guest.positions.get(id) == Session.DRINK_AT)
	var untouched := _funded_state(host)
	guest.purchase_local("tool", 0)
	await create_timer(0.15).timeout
	_require(_funded_state(host) == untouched, "tool purchase outside shop rejected without charge")
	_place(host, id, Balance.SHOP)
	await _wait_until(func(): return guest.positions.get(id) == Balance.SHOP)
	guest.purchase_local("tool", 1)
	guest.purchase_local("tool", -1)
	await create_timer(0.15).timeout
	_require(_funded_state(host) == untouched, "wrong or skipped expected tier rejected")

	guest.purchase_local("bucket")
	_require(await _wait_until(func(): return guest.trade_tool_tier(1) == 1 and guest.tokens == Funding - 16 * Token), "legacy guest bucket path")
	_require(host.trade_tool_tier(0) == 0 and guest.trade_carry_capacity(0) == 500 and guest.trade_carry_capacity(1) == 3000, "bucket capacity and personal slot distinction")
	guest.purchase_local("tool", 1)
	guest.purchase_local("tool", 1)
	_require(await _wait_until(func(): return guest.trade_tool_tier(1) == 2 and guest.tokens == Funding - 48 * Token), "duplicate tier request buys one canister for 32 only")
	_require(host.trade_tool_tiers == [0, 2] and host.trade_carry_capacity(1) == 8000, "canister belongs to guest only")
	untouched = _funded_state(host)
	guest.purchase_local("tool", 2)
	guest.purchase_local("tool", 1)
	await create_timer(0.15).timeout
	_require(_funded_state(host) == untouched, "expedition tier blocked until shared tank upgrade, stale tier harmless")

	# Synthetic near carry boundary and tank fullness; actual guest uses E RPC at each anchor.
	host.ocean_used_km3 = 7
	host.ocean_used_ml = CarryPoint - 5000
	host._sync_trade_ocean_preview()
	host.tank_units = 11500
	host._send_world()
	_place(host, id, Session.DRINK_AT)
	await _wait_until(func(): return guest.positions.get(id) == Session.DRINK_AT and guest.tank_units == 11500)
	guest.interact_local()
	_require(await _wait_until(func(): return guest.cargo == [0, 8000] and guest.ocean_used_km3 == 8 and guest.ocean_used_ml == 3000), "canister fill debits 8000mL across paired ocean carry")
	_place(host, id, Balance.TRADE_TANK)
	await _wait_until(func(): return guest.positions.get(id) == Balance.TRADE_TANK)
	guest.interact_local()
	_require(await _wait_until(func(): return guest.tank_units == 12000 and guest.cargo == [0, 7500]), "only 500mL fits in the shared tank")
	_require(host.ocean_used_km3 == 8 and host.ocean_used_ml == 3000, "deposit does not debit ocean twice")
	_place(host, id, Session.DRINK_AT)
	await _wait_until(func(): return guest.positions.get(id) == Session.DRINK_AT)
	guest.interact_local()
	guest.interact_local()
	_require(await _wait_until(func(): return guest.cargo == [0, 8000] and guest.ocean_used_km3 == 8 and guest.ocean_used_ml == 3500), "top-up debits missing 500mL only; full repeat is no-op")

	_place(host, id, Balance.SHOP)
	await _wait_until(func(): return guest.positions.get(id) == Balance.SHOP)
	host.purchase_local("tank", 0)
	_require(await _wait_until(func(): return guest.tank_level == 1 and guest.tokens == Funding - 72 * Token), "shared tank upgrade synchronizes")
	# Empty the existing cargo through a real deposit before buying next tier.
	_place(host, id, Balance.TRADE_TANK)
	await _wait_until(func(): return guest.positions.get(id) == Balance.TRADE_TANK)
	guest.interact_local()
	_require(await _wait_until(func(): return guest.cargo == [0, 0] and guest.tank_units == 20000), "larger shared tank accepts the canister remainder")
	_place(host, id, Balance.SHOP)
	await _wait_until(func(): return guest.positions.get(id) == Balance.SHOP)
	guest.purchase_local("tool", 2)
	guest.purchase_local("tool", 2)
	_require(await _wait_until(func(): return guest.trade_tool_tier(1) == 3 and guest.tokens == Funding - 144 * Token), "expedition tank costs 72 once with valid shared prerequisite")
	_require(host.trade_tool_tiers == [0, 3] and guest.trade_carry_capacity(1) == 18000 and host.trade_carry_capacity(0) == 500, "independent tier and capacities on host and guest")
	untouched = _funded_state(host)
	guest.purchase_local("tool", 3)
	await create_timer(0.15).timeout
	_require(_funded_state(host) == untouched, "max tier repeat does not spend")
	guest.close("")
	await _wait_until(func(): return host.positions.size() == 1)
	host.close("")
	host.open(true, "127.0.0.1", Port, store, true)
	_require(host.peer != null and host.trade_tool_tiers == [0, 3] and host.tank_level == 1 and host.tank_units == 20000 and host.tokens == Funding - 144 * Token and host.ocean_used_km3 == 8 and host.ocean_used_ml == 3500, "reopen preserves progression, cash, tank and paired ocean")
	if host.peer:
		guest.open(false, "127.0.0.1", Port)
		_require(await _wait_until(func(): return host.positions.size() == 2 and guest.trade_tool_tier(1) == 3 and guest.trade_carry_capacity(1) == 18000), "late rejoin restores personal expedition tier")
