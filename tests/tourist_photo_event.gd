extends SceneTree

const Session = preload("res://network/session.gd")
const Store = preload("res://saves/world_store.gd")
const EventRules = preload("res://economy/buyer_event_rules.gd")
const PORT := 35489
const TOURIST := 4
var failures := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func _require(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)

func _seed(ticket: int) -> int:
	for candidate in range(1, 2000):
		if EventRules.event_for_order(candidate, ticket, 0, true) == EventRules.EventKind.TOURIST_PHOTO:
			return candidate
	return 0

func _fixture(s: Session, ticket: int, bucket: bool) -> void:
	s.event_seed = _seed(ticket)
	s.served_count = ticket
	s.intro_grant_paid = ticket >= 4
	s.buckets = [bucket, false]
	s.arrival_snapshot = Session.BuyerArrivalRules.initial(ticket)
	s.arrival_snapshot["version"] = 1
	s._refresh_queue_preview()
	s.tank_units = 12000
	s.register_tokens = 0
	s.tokens = 0
	s.positions[1] = Session.Balance.TRADE_REGISTER

func _run() -> void:
	var store := Store.new("user://photo_test_%d" % OS.get_process_id())
	var s := Session.new()
	s.name = "Session"
	root.add_child(s)
	s.open(true, "127.0.0.1", PORT, store, false, true)
	if not s.peer:
		printerr("TOURIST PHOTO FAIL: could not open host UDP ", PORT)
		quit(1)
		return

	_fixture(s, 0, true)
	s.interact_local()
	_require(s.served_count == 1 and s.event_order_id == -1, "tutorial sale cannot trigger photo even with bucket")
	_fixture(s, TOURIST, false)
	s.interact_local()
	_require(s.served_count == TOURIST + 1 and s.event_order_id == -1, "eligible tourist seed cannot trigger without bucket")

	_fixture(s, TOURIST, true)
	s.interact_local()
	_require(s.served_count == TOURIST + 1 and s.event_order_id == TOURIST and s.event_remaining_ms == 8000, "paid tourist opens eight-second optional photo")
	s.interact_local()
	s.interact_local(true)
	_require(s.served_count == TOURIST + 2 and s.tokens == 30000 and s.register_tokens == 0 and s.photo_participants_mask == 0, "E sells and F collects independently of photo")
	s._tick_gift(8.0)
	_require(s.event_order_id == -1 and s.arrival_snapshot.photo_rate == 100, "zero participants leave regular rate")

	_fixture(s, TOURIST, true)
	s.interact_local()
	s.photo_local(TOURIST + 1)
	_require(s.photo_participants_mask == 0, "stale/wrong photo ticket ignored")
	s.photo_local(TOURIST)
	s.photo_local(TOURIST)
	_require(s.photo_participants_mask == 1, "same seat twice counts once")
	s._tick_gift(3.0)
	s.close("")
	s.open(true, "127.0.0.1", PORT, store, true)
	_require(s.peer != null and s.event_order_id == TOURIST and s.photo_participants_mask == 1 and s.event_remaining_ms == 5000, "saved window restores exact remaining time and host participation")
	if s.peer:
		s._tick_gift(5.0)
		_require(s.arrival_snapshot.photo_rate == 130 and s.arrival_snapshot.photo_remaining_ms == 60000, "solo photo boosts +30% for 60 active seconds")
		s._tick_trade_arrival(3.076)
		_require(s.trade_queue_visible == 2, "solo arrival not before 3077 ms")
		s._tick_trade_arrival(0.001)
		_require(s.trade_queue_visible == 3, "solo arrival at 3077 ms")
		s._tick_trade_arrival(60.0)
		_require(s.arrival_snapshot.photo_rate == 100 and s.arrival_snapshot.photo_remaining_ms == 0 and s.arrival_snapshot.work == 0 and s.trade_queue_visible == 3, "boost expires when full without banking progress")
		s.close("")

	await _coop(s)
	for i in 2:
		DirAccess.remove_absolute(store._path(i))
	if failures.is_empty():
		print("TOURIST PHOTO EVENT PASS")
	else:
		printerr("TOURIST PHOTO EVENT FAIL: ", failures)
	quit(0 if failures.is_empty() else 1)

func _coop(s: Session) -> void:
	var scope := Node.new()
	scope.name = "GuestScope"
	root.add_child(scope)
	set_multiplayer(SceneMultiplayer.new(), scope.get_path())
	var guest := Session.new()
	guest.name = s.name
	scope.add_child(guest)
	s.open(true, "127.0.0.1", PORT, null, false, true)
	guest.open(false, "127.0.0.1", PORT)
	for i in 100:
		if s.positions.size() == 2 and guest.trade_mode and not guest.connecting:
			break
		await create_timer(0.02).timeout
	if s.positions.size() != 2:
		_require(false, "real loopback guest admitted")
	else:
		var id := guest.multiplayer.get_unique_id()
		s.positions[id] = Session.Balance.TRADE_REGISTER
		_fixture(s, TOURIST, true)
		s.interact_local()
		s.photo_local(TOURIST)
		guest.photo_local(TOURIST)
		for i in 100:
			if s.photo_participants_mask == 3:
				break
			await create_timer(0.02).timeout
		_require(s.photo_participants_mask == 3, "two distinct ENet seats count with real guest RPC")
		s._tick_gift(8.0)
		_require(s.arrival_snapshot.photo_rate == 150, "two seats boost +50%")
		# Network admission takes some wall time. Reset only accumulated vacancy work
		# to verify exact interval under the already-active cooperative boost.
		s.arrival_snapshot.work = 0
		s._arrival_fraction_ms = 0.0
		s._tick_trade_arrival(2.666)
		_require(s.trade_queue_visible == 2, "co-op arrival not before 2667 ms")
		s._tick_trade_arrival(0.001)
		_require(s.trade_queue_visible == 3, "co-op arrival at 2667 ms")
	guest.close("")
	s.close("")
	scope.queue_free()
