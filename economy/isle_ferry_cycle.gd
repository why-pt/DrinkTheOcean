extends RefCounted
## Pure authority-owned itinerary. Stay aboard until a berth is reached,
## then join the check-in queue. Housing and buyers act on that queue separately.
const Ferry = preload("res://economy/isle_resident_ferry.gd")
const Rules = preload("res://economy/trade_rules.gd")
const IDLE := 0
const APPROACH := 1
const AT_BERTH := 2
const RETURN := 3
const TURNAROUND := 4
const UNLOADING := 5
const ALONGSIDE_MS := 2300
const UNLOAD_MS := 6200
const STAGGER_MS := 350
const UNLOAD_ANIMATION_BASE_MS := 2500
const WALK_TO_CHECKIN_MS := 7500
const ACCEPT_MS := 2000
const OUTBOUND_MIN_MS := 4200
const TURNAROUND_MS := 2400
const APPROACH_MIN_MS := 4200
const APPROACH_MAX_MS := Ferry.BASE_VOYAGE_MS - ALONGSIDE_MS - UNLOAD_MS - OUTBOUND_MIN_MS - TURNAROUND_MS
const SAVE_FORMAT := 1
const MAX_TRIP := 2147483647
const BOAT_STRIDE := 3
const CHECKIN_STRIDE := 5
const CORE_KEYS := ["phase", "left_ms", "total_ms", "trip", "serial", "checkin_ms"]

static func start() -> Dictionary:
	return {"phase": IDLE, "left_ms": 0, "total_ms": 0, "trip": 0,
		"serial": 0, "boat": [], "checkin": [], "checkin_ms": ACCEPT_MS}

static func _set_phase(s: Dictionary, phase: int, duration: int) -> void:
	s.phase = phase
	s.total_ms = duration
	s.left_ms = duration

static func _unload_duration(passengers: int) -> int:
	return maxi(UNLOAD_MS, UNLOAD_ANIMATION_BASE_MS + STAGGER_MS * maxi(0, passengers - 1))

static func _dispatch(s: Dictionary, occupied: int, tourism: Dictionary, ship: int,
		seed: int, events: Array[Dictionary]) -> void:
	s.trip = mini(int(s.trip) + 1, MAX_TRIP)
	var free := maxi(0, Ferry.resident_capacity(tourism) - occupied - s.checkin.size())
	var count := mini(free, Ferry.seats(ship, tourism))
	for number in count:
		var ticket: int = s.serial
		s.serial += 1
		s.boat.append({"id": ticket, "slot": number, "style": posmod(seed + 7 * ticket, Rules.BUYER_VOLUMES_ML.size())})
	var travel := Ferry.voyage_ms(ship, tourism) - ALONGSIDE_MS - UNLOAD_MS - OUTBOUND_MIN_MS - TURNAROUND_MS
	_set_phase(s, APPROACH, maxi(APPROACH_MIN_MS, travel))
	events.append({"type": &"departed", "trip": s.trip, "boarding": s.boat.duplicate(true)})

static func _next(s: Dictionary, occupied: int, tourism: Dictionary, ship: int,
		seed: int, events: Array[Dictionary]) -> void:
	match int(s.phase):
		APPROACH:
			_set_phase(s, AT_BERTH, ALONGSIDE_MS)
			events.append({"type": &"berthed", "trip": s.trip, "boarding": s.boat.duplicate(true)})
		AT_BERTH:
			for i in s.boat.size():
				var ticket: Dictionary = s.boat[i]
				ticket.walk_total_ms = WALK_TO_CHECKIN_MS
				ticket.walk_ms = WALK_TO_CHECKIN_MS + STAGGER_MS * mini(i, 20)
				s.checkin.append(ticket)
				events.append({"type": &"ashore", "trip": s.trip, "ticket": ticket.duplicate(true)})
			var unload_ms := _unload_duration(s.boat.size())
			s.boat.clear()
			_set_phase(s, UNLOADING, unload_ms)
		UNLOADING:
			_set_phase(s, RETURN, OUTBOUND_MIN_MS)
		RETURN:
			_set_phase(s, TURNAROUND, TURNAROUND_MS)
		TURNAROUND:
			_dispatch(s, occupied, tourism, ship, seed, events)

static func _check_in(s: Dictionary, elapsed: int, occupied: int, tourism: Dictionary,
		events: Array[Dictionary]) -> int:
	if s.checkin.is_empty():
		s.checkin_ms = ACCEPT_MS
		return occupied
	var service_elapsed := elapsed
	for i in s.checkin.size():
		var entry: Dictionary = s.checkin[i]
		var walk_before := int(entry.get("walk_ms", 0))
		entry.walk_ms = maxi(0, walk_before - elapsed)
		if i == 0:
			service_elapsed = maxi(0, elapsed - walk_before)
	s.checkin_ms -= service_elapsed
	while s.checkin_ms <= 0 and not s.checkin.is_empty() and int(s.checkin[0].walk_ms) == 0 and occupied < Ferry.resident_capacity(tourism):
		var ticket: Dictionary = s.checkin.pop_front()
		events.append({"type": &"settled", "ticket": ticket.duplicate(true)})
		occupied += 1
		s.checkin_ms += ACCEPT_MS
	s.checkin_ms = clampi(s.checkin_ms, 0, ACCEPT_MS)
	return occupied

# Mutates the host's structured state; callers persist accepted settlements and
# replicate the boat/queue, not simulation authorisation, to guests.
static func tick(s: Dictionary, elapsed_ms: int, occupied: int, tourism: Dictionary,
		ship: int, seed: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if elapsed_ms <= 0:
		return events
	var remaining := mini(60000, elapsed_ms)
	if Ferry.seats(ship, tourism) == 0:
		_check_in(s, remaining, occupied, tourism, events)
		return events # New installations with no port don't conjure boats.
	if int(s.phase) == IDLE:
		_dispatch(s, occupied, tourism, ship, seed, events)
	while remaining > 0:
		var n := mini(remaining, int(s.left_ms))
		if n <= 0:
			break
		occupied = _check_in(s, n, occupied, tourism, events)
		s.left_ms -= n
		remaining -= n
		if int(s.left_ms) == 0:
			_next(s, occupied, tourism, ship, seed, events)
	return events

## Canonical runtime invariant. Tickets can only be created in order, move
## from boat to the tail of check-in, and settle from the head. All unsettled
## identities are a contiguous suffix of the host's monotonic serial.
static func valid_state(state: Variant, occupied: int, tourism: Dictionary, ship: int) -> bool:
	if not state is Dictionary or state.size() != CORE_KEYS.size() + 2:
		return false
	for key: String in CORE_KEYS:
		if not state.get(key) is int:
			return false
	if not state.get("boat") is Array or not state.get("checkin") is Array:
		return false
	var capacity := Ferry.resident_capacity(tourism)
	var seats := Ferry.seats(ship, tourism)
	if occupied < 0 or occupied > capacity or not _valid_clock(state, seats):
		return false
	var boat: Array = state.boat
	var checkin: Array = state.checkin
	if state.phase == IDLE:
		return state == start()
	if seats <= 0 or boat.size() > seats or checkin.size() > capacity:
		return false
	if state.phase not in [APPROACH, AT_BERTH] and not boat.is_empty():
		return false
	var pending := boat.size() + checkin.size()
	if occupied + pending > capacity or state.serial < pending or state.serial > occupied + pending:
		return false
	var expected := int(state.serial) - pending
	for entry in checkin:
		if not _valid_ticket(entry, expected, seats, true):
			return false
		expected += 1
	for i in boat.size():
		if not _valid_ticket(boat[i], expected, seats, false) or boat[i].slot != i:
			return false
		expected += 1
	return true

static func _valid_clock(state: Dictionary, seats: int) -> bool:
	if state.trip < 0 or state.trip > MAX_TRIP or state.serial < 0 or state.serial > Ferry.MAX_RESIDENTS:
		return false
	if state.checkin_ms < 0 or state.checkin_ms > ACCEPT_MS:
		return false
	if state.phase == IDLE:
		return state.left_ms == 0 and state.total_ms == 0
	if state.trip == 0 or state.left_ms <= 0 or state.left_ms > state.total_ms:
		return false
	match int(state.phase):
		APPROACH:
			# Upgrading port/ship mid-approach must not invalidate the original trip duration.
			return state.total_ms >= APPROACH_MIN_MS and state.total_ms <= APPROACH_MAX_MS
		AT_BERTH: return state.total_ms == ALONGSIDE_MS
		UNLOADING:
			for count in seats + 1:
				if state.total_ms == _unload_duration(count):
					return true
			return false
		RETURN: return state.total_ms == OUTBOUND_MIN_MS
		TURNAROUND: return state.total_ms == TURNAROUND_MS
		_: return false

static func _valid_ticket(value: Variant, expected: int, seats: int, on_land: bool) -> bool:
	if not value is Dictionary or value.size() != (CHECKIN_STRIDE if on_land else BOAT_STRIDE):
		return false
	for key: String in ["id", "slot", "style"]:
		if not value.get(key) is int:
			return false
	if value.id != expected or value.slot < 0 or value.slot >= seats:
		return false
	if value.style < 0 or value.style >= Rules.BUYER_VOLUMES_ML.size():
		return false
	if on_land:
		if not value.get("walk_ms") is int or not value.get("walk_total_ms") is int:
			return false
		if value.walk_total_ms != WALK_TO_CHECKIN_MS or value.walk_ms < 0 or value.walk_ms > WALK_TO_CHECKIN_MS + STAGGER_MS * int(value.slot):
			return false
	return true

## Keep the alternating save files below their existing 4 KiB limit even
## with every bed reservation held by a pending ticket.
static func encode_state(state: Variant, occupied: int, tourism: Dictionary, ship: int) -> Dictionary:
	if not valid_state(state, occupied, tourism, ship):
		return {}
	var packed := {"format": SAVE_FORMAT}
	for key: String in CORE_KEYS:
		packed[key] = state[key]
	var boat := PackedInt32Array()
	for ticket: Dictionary in state.boat:
		boat.append(ticket.id)
		boat.append(ticket.slot)
		boat.append(ticket.style)
	var checkin := PackedInt32Array()
	for ticket: Dictionary in state.checkin:
		checkin.append(ticket.id)
		checkin.append(ticket.slot)
		checkin.append(ticket.style)
		checkin.append(ticket.walk_total_ms)
		checkin.append(ticket.walk_ms)
	packed["boat"] = boat
	packed["checkin"] = checkin
	return packed

## Returns {} on a malformed present record, allowing WorldStore to reject
## that copy rather than silently discarding real people from a newer save.
static func decode_state(packed: Variant, occupied: int, tourism: Dictionary, ship: int) -> Dictionary:
	if not packed is Dictionary or packed.size() != CORE_KEYS.size() + 3 or not packed.get("format") is int or packed.format != SAVE_FORMAT:
		return {}
	if not packed.get("boat") is PackedInt32Array or not packed.get("checkin") is PackedInt32Array:
		return {}
	var boat: PackedInt32Array = packed.boat
	var checkin: PackedInt32Array = packed.checkin
	if boat.size() % BOAT_STRIDE != 0 or boat.size() > Ferry.MAX_RESIDENTS * BOAT_STRIDE:
		return {}
	if checkin.size() % CHECKIN_STRIDE != 0 or checkin.size() > Ferry.MAX_RESIDENTS * CHECKIN_STRIDE:
		return {}
	var state := start()
	for key: String in CORE_KEYS:
		state[key] = packed.get(key)
	for i in range(0, boat.size(), BOAT_STRIDE):
		state.boat.append({"id": boat[i], "slot": boat[i+1], "style": boat[i+2]})
	for i in range(0, checkin.size(), CHECKIN_STRIDE):
		state.checkin.append({"id": checkin[i], "slot": checkin[i+1], "style": checkin[i+2],
			"walk_total_ms": checkin[i+3], "walk_ms": checkin[i+4]})
	return state if valid_state(state, occupied, tourism, ship) else {}

## Only call on the host after reading a valid world and assigning residents.
## Legacy saves had no live journey. Resume at idle, without synthesizing riders.
static func recover(packed: Variant, occupied: int, tourism: Dictionary, ship: int) -> Dictionary:
	var state := decode_state(packed, occupied, tourism, ship)
	return start() if state.is_empty() else state
