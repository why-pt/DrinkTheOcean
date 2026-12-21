extends SceneTree

const Session = preload("res://network/session.gd")
const Store = preload("res://saves/world_store.gd")
const Rules = preload("res://economy/buyer_event_rules.gd")
const ORDER := 12
const PORT := 35489
var failures := PackedStringArray()
var results: Array[int] = []

func _initialize() -> void:
	call_deferred("_run")

func _require(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)

func _seed() -> int:
	for candidate in range(1, 2000):
		if Rules.event_for_order(candidate, ORDER, 8, true) == Rules.EventKind.KID_GIFT and Rules.kid_gift_outcome(candidate, ORDER) == Rules.GiftOutcome.FOUND_TOKEN:
			return candidate
	return 0

func _set_fixture_order(session: Node, order: int) -> void:
	session.served_count = order
	session.arrival_snapshot = Session.BuyerArrivalRules.initial(order)
	session.arrival_snapshot["version"] = 1
	session._refresh_queue_preview()

func _run() -> void:
	var store := Store.new("user://buyer_gift_test_%d" % OS.get_process_id())
	var s := Session.new()
	root.add_child(s)
	s.buyer_gift_resolved.connect(func(outcome: int) -> void: results.append(outcome))
	s.open(true, "127.0.0.1", PORT, store, false, true)
	if not s.peer:
		printerr("BUYER GIFT FAIL: could not open host UDP ", PORT)
		quit(1)
		return

	var seed := _seed()
	_require(seed > 0, "positive deterministic offer with FOUND_TOKEN")
	s.event_seed = seed
	s.buckets = [true, false]
	s.positions[1] = Session.Balance.TRADE_REGISTER

	_set_fixture_order(s, 1)
	s.tank_units = 1000
	s.interact_local()
	_require(s.served_count == 2 and s.event_kind == Rules.EventKind.NONE, "tutorial child pays normally, never offers gift")

	_set_fixture_order(s, ORDER)
	s.intro_grant_paid = true
	s.ocean_used_km3 = Session.OceanVolume.TOTAL_KM3
	s.ocean_used_ml = 0
	s._sync_trade_ocean_preview()
	s.tank_units = 500
	s.register_tokens = 0
	s.interact_local()
	_require(s.served_count == ORDER + 1 and s.event_kind == Rules.EventKind.NONE and s.tank_units == 0, "final order never offers gift")

	_set_fixture_order(s, ORDER)
	s.ocean_used_km3 = 0
	s.ocean_used_ml = 25000
	s._sync_trade_ocean_preview()
	s.tank_units = 999
	var token := Session.TradeRules.SUBUNITS_PER_TOKEN
	var till_max: int = s.trade_till_capacity()
	s.register_tokens = till_max - token
	s.interact_local()
	_require(s.served_count == ORDER + 1 and s.event_kind == Rules.EventKind.KID_GIFT and s.event_order_id == ORDER and s.event_remaining_ms > 0, "regular Kid sale creates optional offer")
	_require(s.tank_units == 499 and s.register_tokens == till_max and results.is_empty(), "ordinary sale never takes gift water")
	s.positions[1] = Session.DRINK_AT
	s.gift_local(ORDER)
	s.positions[1] = Session.Balance.TRADE_REGISTER
	s.gift_local(ORDER + 1)
	s.gift_local(ORDER)
	_require(s.tank_units == 499 and s.register_tokens == till_max and results.is_empty() and s.event_order_id == ORDER, "wrong station and stale ID harmless; insufficient tank rejects gift")

	s.tank_units = 1000
	s.gift_local(ORDER)
	_require(s.tank_units == 1000 and s.register_tokens == till_max and results.is_empty() and s.event_order_id == ORDER, "found-token gift rejects full till without consuming water or rerolling")
	s.close("")
	s.open(true, "127.0.0.1", PORT, store, true)
	_require(s.peer != null and s.event_seed == seed and s.event_order_id == ORDER and s.event_kind == Rules.EventKind.KID_GIFT and s.event_remaining_ms > 0, "occupied save reopens same pending offer")
	if s.peer:
		s.positions[1] = Session.Balance.TRADE_REGISTER
		s.interact_local(true)
		_require(s.register_tokens == 0 and s.tokens == till_max, "collecting till frees room while gift is pending")
		s.gift_local(ORDER)
		s.gift_local(ORDER)
		_require(s.served_count == ORDER + 1 and s.tank_units == 500 and s.register_tokens == token and results == [Rules.GiftOutcome.FOUND_TOKEN], "exact 500 ml and only one token/result after double G")
		s.close("")
		s.open(true, "127.0.0.1", PORT, store, true)
		if s.peer:
			s.positions[1] = Session.Balance.TRADE_REGISTER
			s.gift_local(ORDER)
			_require(s.tank_units == 500 and s.register_tokens == token and results.size() == 1, "resolved event remains non-repeatable after save/reopen")
			s.close("")
		else:
			_require(false, "second reopen succeeded")

	# The choice never owns the queue: explicit decline and expiration must preserve resources.
	s.open(true, "127.0.0.1", PORT, null, false, true)
	if s.peer:
		s.event_seed = seed
		s.buckets = [true, false]
		s.intro_grant_paid = true
		s.positions[1] = Session.Balance.TRADE_REGISTER
		for cancel_mode in ["decline", "expire"]:
			_set_fixture_order(s, ORDER)
			s.tank_units = 1500
			s.register_tokens = 0
			s.interact_local()
			_require(s.event_order_id == ORDER, "offer exists before " + cancel_mode)
			if cancel_mode == "decline":
				s.decline_gift_local(ORDER)
			else:
				s._tick_gift(10.1)
			s.gift_local(ORDER)
			_require(s.event_kind == Rules.EventKind.NONE and s.tank_units == 1000 and s.register_tokens == token and results.size() == 1, cancel_mode + " leaves the paid sale and rejects later G")
		s.close("")
	else:
		_require(false, "decline/expiry host opened")

	for i in 2:
		DirAccess.remove_absolute(store._path(i))
	if failures.is_empty():
		print("BUYER GIFT EVENT PASS")
	else:
		printerr("BUYER GIFT EVENT FAIL: ", failures)
	quit(0 if failures.is_empty() else 1)
