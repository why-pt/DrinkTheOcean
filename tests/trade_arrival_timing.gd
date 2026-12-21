extends SceneTree

const Session = preload("res://network/session.gd")
const Store = preload("res://saves/world_store.gd")
const PORT := 35489
var failures := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func _require(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)

func _run() -> void:
	var store := Store.new("user://arrival_test_%d" % OS.get_process_id())
	var s := Session.new()
	root.add_child(s)
	s.open(true, "127.0.0.1", PORT, store, false, true)
	if not s.peer:
		printerr("TRADE ARRIVAL FAIL: could not open host UDP ", PORT)
		quit(1)
		return

	s.positions[1] = Session.Balance.TRADE_REGISTER
	s.tank_units = 12000
	_require(s.trade_queue_visible == 3, "new queue starts visually full")
	s.interact_local()
	_require(s.served_count == 1 and s.trade_queue_visible == 3, "scripted intro sells without waiting for arrivals")
	# Skip to a valid progressed world: grant already paid, first bucket bought.
	s.served_count = 4
	s.intro_grant_paid = true
	s.tokens = Session.Balance.BUCKET_PRICE * Session.TradeRules.SUBUNITS_PER_TOKEN
	s.positions[1] = Session.Balance.SHOP
	s.purchase_local("bucket")
	s.positions[1] = Session.Balance.TRADE_REGISTER
	_require(s.buckets == [true, false] and s.tokens == 0 and s.trade_queue_visible == 3, "real first bucket purchase starts full timed queue")
	s.tank_units = 6000
	s.register_tokens = 0

	s.interact_local()
	_require(s.served_count == 5 and s.trade_queue_visible == 2 and s.trade_queue_wait_ms == 4000, "paid sale starts four-second vacancy")
	s._tick_trade_arrival(1.0)
	_require(s.trade_queue_wait_ms == 3000 and s.trade_queue_visible == 2, "one active host second deducted")
	s.interact_local()
	s.interact_local()
	_require(s.served_count == 7 and s.trade_queue_visible == 0 and s.trade_queue_wait_ms == 3000, "further sales empty the queue without resetting arrival")
	var pre_block: int = s.tank_units
	var till: int = s.register_tokens
	s._interact(1, false, 6)
	s.interact_local()
	_require(s.served_count == 7 and s.tank_units == pre_block and s.register_tokens == till, "stale and fresh E cannot sell into empty queue")

	s.interact_local(true)
	_require(s.register_tokens == 0 and s.tokens == till, "F collects while queue waits")
	s.positions[1] = Session.DRINK_AT
	s.interact_local()
	_require(s.cargo[0] == 3000 and s.trade_queue_visible == 0, "ocean draw unaffected while queue waits")
	s.positions[1] = Session.Balance.TRADE_TANK
	s.interact_local()
	_require(s.cargo[0] == 0 and s.tank_units == pre_block + 3000 and s.trade_queue_visible == 0, "tank deposit unaffected while queue waits")
	s.close("")
	s.open(true, "127.0.0.1", PORT, store, true)
	_require(s.peer != null and s.trade_queue_visible == 0 and s.trade_queue_wait_ms == 3000, "pending vacancy timer and queue restore exactly on reopen")
	if s.peer:
		s.positions[1] = Session.Balance.TRADE_REGISTER
		s._tick_trade_arrival(2.999)
		_require(s.trade_queue_visible == 0 and s.trade_queue_wait_ms == 1, "no arrival before exact four-second boundary")
		s._tick_trade_arrival(0.001)
		_require(s.trade_queue_visible == 1 and s.trade_queue_wait_ms == 4000, "one buyer arrives exactly at boundary")
		s._interact(1, false, 6)
		_require(s.served_count == 7 and s.trade_queue_visible == 1, "previous ticket remains stale after replenishment")
		s.interact_local()
		_require(s.served_count == 8 and s.trade_queue_visible == 0 and s.tank_units == pre_block, "one replenished slot permits exactly one paid order")
		s.interact_local()
		_require(s.served_count == 8, "repeated E cannot sell until replenishment")
		for count in range(1, 4):
			s._tick_trade_arrival(4.0)
			_require(s.trade_queue_visible == count, "serial replenishment to %d" % count)
		s._tick_trade_arrival(60.0)
		_require(s.trade_queue_visible == 3 and s.trade_queue_wait_ms == 0, "queue never exceeds three, idle timer at capacity")
		s.close("")

	for i in 2:
		DirAccess.remove_absolute(store._path(i))
	if failures.is_empty():
		print("TRADE ARRIVAL TIMING PASS")
	else:
		printerr("TRADE ARRIVAL TIMING FAIL: ", failures)
	quit(0 if failures.is_empty() else 1)
