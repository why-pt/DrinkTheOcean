extends SceneTree

const Session = preload("res://network/session.gd")
const Balance = Session.Balance
const PORT := 35476
const T := 10000
const START_GRANT_TOTAL := 16 * T
const FUNDED := 120 * T
const AFTER_BUCKET := FUNDED - 16 * T
const AFTER_TANK := AFTER_BUCKET - 24 * T
const AFTER_REGISTER := AFTER_TANK - 12 * T
var session := Session.new()
var storage := Session.WorldStore.new("user://trade_market_%d" % OS.get_process_id())
var host := false
var phase := 0
var age := 0.0
var elapsed := 0.0
var guest_id := 0
var initial_water := 0
var issued := false

func _initialize() -> void:
	host = "--host" in OS.get_cmdline_user_args()
	call_deferred("_start")

func _start() -> void:
	session.name = "Session"
	root.add_child(session)
	session.open(host, "127.0.0.1", PORT, storage if host else null, false, host)

func _at(location: Vector2) -> bool:
	var id := 1 if host else session.multiplayer.get_unique_id()
	return session.positions.has(id) and Vector2(session.positions[id]).distance_to(location) < 0.1

func _place(id: int, location: Vector2) -> void:
	session.positions[id] = location
	session.directions[id] = Vector2.ZERO

func _step(next: int) -> void:
	phase = next
	issued = false
	elapsed = 0.0

func _fail(reason: String) -> void:
	printerr("TRADE MARKET ", "HOST" if host else "GUEST", " phase ", phase, ": ", reason)
	quit(1)

func _process(delta: float) -> bool:
	age += delta
	elapsed += delta
	if age > 17.0:
		_fail("timeout; tank=%s level=%s register=%s served=%s wallet=%s cargo=%s" % [session.tank_units, session.tank_level, session.register_tokens, session.served_count, session.tokens, session.cargo])
		return false
	if phase == 8:
		if host and session.positions.size() == 1:
			session.close("")
			session.open(true, "127.0.0.1", PORT, storage, true, false)
			if not session.trade_mode or session.tank_level != 1 or session.tank_units != 0 or session.served_count != 4 or session.register_tokens != 0 or session.tokens != AFTER_REGISTER or session.buckets != [false, true] or session.cargo != [0, 0] or session.ocean_used_km3 != 0 or session.ocean_used_ml != 4000 or not session.intro_grant_paid or session.trade_quota_ml != 120000 or session.register_level != 1:
				_fail("unexpected persisted trade state")
				return false
			session.close("")
			print("TRADE MARKET HOST PASS")
			quit()
		return false
	if session.positions.size() != 2 or not session.trade_mode:
		return false
	if host and guest_id == 0:
		for id in session.positions:
			if id != 1:
				guest_id = id
		initial_water = session.water
		_place(1, Session.DRINK_AT)
		_place(guest_id, Session.DRINK_AT)
	match phase:
		0:
			if _at(Session.DRINK_AT) and not issued:
				issued = true
				session.interact_local()
			if session.cargo == [500, 500]:
				_step(1)
				if host:
					_place(1, Balance.TRADE_TANK)
		1:
			if host and not issued:
				issued = true
				session.interact_local()
			if session.tank_units == 500 and session.cargo == [0, 500]:
				_step(2)
				if host:
					_place(1, Balance.TRADE_REGISTER)
					_place(guest_id, Balance.TRADE_REGISTER)
		2:
			if _at(Balance.TRADE_REGISTER) and not issued and (not host or elapsed >= 0.25):
				issued = true
				if host:
					session._interact(1, false, 0)
				else:
					session.interact_local()
			if issued and session.tank_units == 0 and (session.register_tokens == T or session.tokens == T) and session.served_count == 1:
				_step(3)
		3:
			if not issued and (not host or elapsed >= 0.25):
				issued = true
				session.interact_local(true)
			if issued and session.register_tokens == 0 and session.tokens == T:
				_step(4)
				if host:
					_place(guest_id, Balance.TRADE_TANK)
		4:
			if not host and _at(Balance.TRADE_TANK) and not issued:
				issued = true
				session.interact_local()
			if host and session.tank_units == 500 and session.cargo == [0, 0]:
				if not _intro_tail():
					_fail("intro grants, cash capacity or scientist price incorrect")
					return false
				session.tokens = FUNDED
				session._send_world()
				_place(1, Balance.SHOP)
				_place(guest_id, Balance.SHOP)
			if session.served_count == 4 and session.tokens == FUNDED:
				_step(5)
		5:
			if not host and _at(Balance.SHOP) and not issued:
				issued = true
				session.purchase_local("bucket")
			if session.buckets == [false, true] and session.tokens == AFTER_BUCKET:
				_step(6)
		6:
			if _at(Balance.SHOP) and session.tokens >= AFTER_TANK and not issued and (not host or elapsed >= 0.25):
				issued = true
				session.purchase_local("tank", 0)
			if issued and session.tank_level == 1 and session.tokens == AFTER_TANK and session.tank_capacity() == 24000:
				_step(7)
		7:
			if host and not issued:
				issued = true
				session.purchase_local("register", 0)
			if session.register_level == 1 and session.tokens == AFTER_REGISTER and session.trade_till_capacity() == 640000:
				_step(8)
				if not host:
					print("TRADE MARKET GUEST PASS")
					session.close("")
					quit()
	return false

func _intro_tail() -> bool:
	# Two peers already hauled the first two 500mL portions and sold the first.
	# Top up through host state for deterministic testing, not as a gameplay action.
	_place(1, Balance.TRADE_REGISTER)
	session.tank_units += 3000
	session.ocean_used_ml += 3000
	session._sync_trade_ocean_preview()
	var old_till: int = session.register_tokens
	var expected_ticket: int = session.served_count
	session.register_tokens = session.trade_till_capacity()
	session.interact_local()
	if session.served_count != expected_ticket or session.tank_units != 3500:
		return false
	session.register_tokens = old_till
	# Ticket 1 (kid) uses the already-hauled second half-litre.
	for quote in [500, 1000, 2000]:
		if session.trade_quote_ml() != quote:
			return false
		session.interact_local()
	if session.served_count != 4 or not session.intro_grant_paid or session.tank_units != 0 or session.register_tokens != START_GRANT_TOTAL - T:
		return false
	session._interact(1, false, 3)
	if session.register_tokens != START_GRANT_TOTAL - T:
		return false
	session.interact_local(true)
	if session.tokens != START_GRANT_TOTAL or session.register_tokens != 0:
		return false
	var found_scientist := false
	for ticket in range(4, 24):
		session.served_count = ticket
		if session.trade_buyer_index() == 6:
			found_scientist = session.trade_quote_ml() == 750 and session.trade_price_units() == 15000
			break
	session.served_count = 4
	return found_scientist
