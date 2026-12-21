extends SceneTree

const Session = preload("res://network/session.gd")
const Rules = Session.ScientistRules
const Balance = Session.Balance
const PORT := 35491
const SCIENTIST := 10
const GUEST_ID := 123
const TILL := 240000
var failures := PackedStringArray()
var successes := 0

func _initialize() -> void:
	call_deferred("_run")

func _require(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)

func _seed(present: bool) -> int:
	for i in range(1, 2000):
		if (Rules.target_ml(i, SCIENTIST) != 0) == present:
			return i
	return 0

func _fixture(s: Session, seed_value: int, ticket := SCIENTIST) -> void:
	s.event_seed = seed_value
	s._last_scientist_effect_order = -1 # Independent synthetic scenario; real tickets only advance.
	s.served_count = ticket
	s.intro_grant_paid = ticket >= 4
	s.buckets = [true, false]
	s.arrival_snapshot = Session.BuyerArrivalRules.initial(ticket)
	s.arrival_snapshot["version"] = 1
	s._refresh_queue_preview()
	s.tank_units = 12000
	s.register_tokens = 0
	s.tokens = 0
	s.positions[1] = Balance.TRADE_REGISTER

func _state(s: Session) -> Array:
	return [s.served_count, s.tank_units, s.register_tokens, s.tokens, s.ocean_used_km3, s.ocean_used_ml, s.arrival_snapshot.duplicate(), successes]

func _run() -> void:
	var s := Session.new()
	s.name = "Session"
	root.add_child(s)
	var store := Session.WorldStore.new("user://scientist_test_%d" % OS.get_process_id())
	s.open(true, "127.0.0.1", PORT, store, false, true)
	if not s.peer:
		printerr("SCIENTIST POUR FAIL: cannot open local host")
		quit(1)
		return
	s.scientist_pour_resolved.connect(func(_target: int, _poured: int, _payout: int): successes += 1)
	var selected := _seed(true)
	var unselected := _seed(false)
	var target := Rules.target_ml(selected, SCIENTIST)
	_require(target >= 701 and target <= 799 and selected != 0 and unselected != 0, "valid deterministic seed samples")
	# Deterministic reference probe, not a statistically flaky exact-frequency check.
	var offered := 0
	for i in range(1, 1001):
		var candidate := Rules.target_ml(i, SCIENTIST)
		_require(candidate == Rules.target_ml(i, SCIENTIST), "roll changed on the same input")
		if candidate != 0:
			offered += 1
			_require(candidate >= 701 and candidate <= 799, "target outside specified interval")
	_require(offered >= 150 and offered <= 250, "seed sample not near 20%")

	_fixture(s, selected, SCIENTIST - 1)
	_require(s.trade_scientist_target_ml() == 0, "non-Scientist cannot trigger experiment")
	_fixture(s, unselected)
	_require(s.trade_scientist_target_ml() == 0, "unselected ticket cannot trigger experiment")
	_fixture(s, selected)
	s.buckets = [false, false]
	_require(s.trade_scientist_target_ml() == 0, "pre-bucket gate")
	s.buckets = [true, false]
	_require(s.trade_scientist_target_ml() == target, "active eligible Scientist target")
	s.close("")
	s.open(true, "127.0.0.1", PORT, store, true)
	_require(s.peer != null and s.trade_scientist_target_ml() == target, "active target after reopen is identical")
	if not s.peer:
		quit(1)
		return

	var cases := {0:10, 1:10, 2:5, 5:5, 6:2, 10:2, 11:1}
	for delta in cases:
		for direction in [-1, 1]:
			_fixture(s, selected)
			var poured: int = target + direction * delta
			var payout: int = mini(target, poured) * 20 * int(cases[delta])
			var before := successes
			_require(Rules.payout_units(target, poured) == payout, "pure payout mismatch delta %+d" % (direction * delta))
			s.scientist_pour_local(SCIENTIST, poured)
			_require(s.served_count == SCIENTIST + 1 and s.register_tokens == payout and s.tank_units == 12000 - poured and successes == before + 1, "runtime payout/water mismatch delta %+d" % (direction * delta))

	_fixture(s, selected)
	s.tank_units = target - 1
	var before := _state(s)
	s.scientist_pour_local(SCIENTIST, target)
	_require(_state(s) == before, "insufficient tank must be atomic")
	_fixture(s, selected)
	var exact := Rules.payout_units(target, target)
	s.register_tokens = TILL - exact + 1
	before = _state(s)
	s.scientist_pour_local(SCIENTIST, target)
	_require(_state(s) == before, "till overflow by one subunit must be atomic")
	s.register_tokens -= 1
	s.scientist_pour_local(SCIENTIST, target)
	_require(s.register_tokens == TILL and s.served_count == SCIENTIST + 1, "till exactly 24 must accept")
	before = _state(s)
	s.positions[GUEST_ID] = Balance.TRADE_REGISTER
	s._scientist_pour(GUEST_ID, SCIENTIST, target)
	s.scientist_pour_local(SCIENTIST, target)
	s.positions.erase(GUEST_ID)
	_require(_state(s) == before, "stale/duplicate seats cannot award again")

	_fixture(s, selected)
	before = _state(s)
	s.positions[1] = Session.DRINK_AT
	s.scientist_pour_local(SCIENTIST, target)
	s.positions[1] = Balance.TRADE_REGISTER
	s.scientist_pour_local(SCIENTIST, target + 51)
	s.scientist_pour_local(SCIENTIST, target - 51)
	s.scientist_pour_local(SCIENTIST + 1, target)
	_require(_state(s) == before, "reject distance, invalid pours and mismatched order")
	var old_successes := successes
	s.interact_local()
	_require(s.served_count == SCIENTIST + 1 and s.tank_units == 11250 and s.register_tokens == 15000 and successes == old_successes, "fallback E remains a regular 750mL sale with no multiplier")

	s.close("")
	for i in 2:
		DirAccess.remove_absolute(store._path(i))
	if failures.is_empty():
		print("SCIENTIST POUR PASS")
	else:
		printerr("SCIENTIST POUR FAIL: ", failures)
	quit(0 if failures.is_empty() else 1)
