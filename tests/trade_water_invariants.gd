extends SceneTree

const Session = preload("res://network/session.gd")
const Balance = Session.Balance
const PORT := 35478
const GUEST_ID := 123
const REMAINDER := 317
var failures := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func _require(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)

func _set_remaining(session: Session, ml: int) -> void:
	session.ocean_used_km3 = Session.OceanVolume.TOTAL_KM3 - 1
	session.ocean_used_ml = Session.OceanVolume.ML_PER_KM3 - ml
	session._sync_trade_ocean_preview()

func _run() -> void:
	var session := Session.new()
	root.add_child(session)
	session.open(true, "127.0.0.1", PORT, null, false, true)
	if not session.peer:
		printerr("WATER INVARIANTS FAIL: cannot open local host")
		quit(1)
		return

	# Seed deterministic endgame fixtures; all subsequent moves use actual host interactions.
	session.served_count = 4
	session.intro_grant_paid = true
	session.positions[1] = Session.DRINK_AT
	_set_remaining(session, 5000)
	session.tank_units = 0
	session.cargo = [0, 100]
	_require(not session.trade_can_recover_guest_water(), "normal stock already suffices")
	session.interact_local(true)
	_require(session.trade_ocean_available_bounded_ml() == 5000 and session.cargo == [0, 100], "F does not claim unneeded guest cargo")

	_set_remaining(session, 117)
	session.tank_units = 100
	session.cargo = [0, 100]
	# 200 mL are already out of the ocean but still available: 117 + 100 + 100 = 317.
	var ticket: int = session.served_count
	_require(session.trade_available_ml() == REMAINDER and session.trade_quote_ml() == REMAINDER, "quote includes shore, tank and guest cargo")
	# Model an admitted versus pending versus absent guest without involving extra network processes.
	var wet := Session.ShoreIntake.edge_at_x(Session.ShoreIntake.CENTER_X,session._local_water_surface()) + Vector2(0,.27)
	session.positions[1] = wet
	session.positions[GUEST_ID] = wet
	_require(not session.trade_can_recover_guest_water(), "admitted guest cargo is protected")
	session.interact_local(true)
	session.positions.erase(GUEST_ID)
	session.pending_peer = GUEST_ID
	_require(not session.trade_can_recover_guest_water(), "pending guest cargo is protected")
	session.interact_local(true)
	session.pending_peer = 0
	_require(session.trade_ocean_available_bounded_ml() == 117 and session.cargo == [0, 100], "no recovery while guest admitted or pending")
	_require(session.trade_can_recover_guest_water(), "absent guest cargo blocks final order")
	session.positions[1] = Session.DRINK_AT
	session.interact_local(true)
	_require(session.cargo[1]==100 and session.trade_ocean_available_bounded_ml()==117, "old dry recovery hotspot cannot transfer water")
	session.positions[1] = wet
	session.interact_local(true)
	_require(session.trade_ocean_available_bounded_ml() == 217 and session.tank_units == 100 and session.cargo == [0, 0] and session.trade_available_ml() == REMAINDER, "F returns water to shore once, preserving volume")
	session.interact_local(true)
	_require(session.trade_ocean_available_bounded_ml() == 217 and session.trade_available_ml() == REMAINDER, "repeated F cannot duplicate water")

	session.interact_local()
	_require(session.trade_ocean_available_bounded_ml() == 0 and session.cargo == [217, 0] and session.trade_available_ml() == REMAINDER, "partial fill collects all remaining shore water")
	session.positions[1] = Balance.TRADE_TANK
	session.interact_local()
	_require(session.tank_units == REMAINDER and session.cargo == [0, 0] and session.trade_available_ml() == REMAINDER, "partial pour preserves volume")
	session.positions[1] = Balance.TRADE_REGISTER
	var exact_price: int = session.trade_price_units()
	_require(exact_price == REMAINDER * Session.TradeRules.PRICE_PER_ML, "remainder quote pays exact fractional price")
	session.interact_local()
	_require(session.served_count == ticket + 1 and session.trade_available_ml() == 0 and session.tank_units == 0 and session.register_tokens == exact_price, "final sale returns only exact price and removes exactly 317 mL")
	_require(session.trade_quote_ml() == 0 and session.trade_price_units() == 0, "empty world has no phantom quote")
	session._interact(1, false, ticket)
	session.interact_local()
	session.interact_local(true)
	session.interact_local(true)
	_require(session.served_count == ticket + 1 and session.register_tokens == 0 and session.tokens == exact_price and session.trade_available_ml() == 0, "no duplicate sale, payout or water after depletion")
	session.close("")
	if failures.is_empty():
		print("TRADE WATER INVARIANTS PASS")
	else:
		printerr("TRADE WATER INVARIANTS FAIL: ", failures)
	quit(0 if failures.is_empty() else 1)
