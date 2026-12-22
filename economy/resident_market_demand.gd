extends RefCounted
## Host-only scheduling of *settled* residents. Never creates water or currency.
## Session remains the only source of authoritative routes, positions and sales.
## Existing visitor and tutorial lane stays intact; this lane also works when empty.
enum Stage { HOME, SEEKING, WALKING, READY, QUEUED, RETURNING }
enum Venue { SPICY_KIOSK = 1, CAFE = 2, RESTAURANT = 3 }
const MAX_RESIDENTS := 30
const MAX_IN_FLIGHT := 7
const MAX_QUEUE := 3
const MAX_TICK_MS := 60000
const BASE_THIRST_MS := 105000
const THIRST_JITTER_MS := 20000
const HEAT_BONUS := 25
const PRICE_PER_ML := 20 # Diagnostics only. The existing TradeRules owns real quotes.
const MIN_LOT_MS := 4000
const MIN_MEAL_GAP_MS := 55000
const MIN_REQUEST_GAP_MS := 4200
const MIN_BOOTSTRAP_ID := 4
const WALK_TOLERANCE_MS := 1200
const WALK_GRACE_MS := 25000
const READY_TTL_MS := 55000
const RETURN_TIMEOUT_MS := 120000
const MARKET_ARRIVAL_RADIUS := 0.72
const MEAL_RADIUS := 1.15
const MAX_ORDER := 9223372036854775803
const CARRY_WATER := [500,1000,2000,3000,4000,1500,750,2500,500,5000] # Diagnostics only.

static func initial(base_thirst_ms: int = BASE_THIRST_MS) -> Dictionary:
	return {"version":1,"clock":0,"residents":{},"orders":{},"last_offer_ms":-MIN_REQUEST_GAP_MS,
		"base_ms":clampi(base_thirst_ms,70000,180000)}

static func _threshold(state: Dictionary, resident_id: int, sequence: int) -> int:
	var odd := posmod((resident_id % 4099)*63 + (sequence % 4099)*229 + 139, 1021)
	return (int(state.base_ms) + roundi(float(odd)/1020.0*float(THIRST_JITTER_MS)*2.0) - THIRST_JITTER_MS)*100

## Migration wrapper for old append-only resident style arrays. A future stable
## settlement ticket ID can be passed explicitly as add_settled(state,id,style).
static func sync_settled_styles(state: Dictionary, styles: Array) -> void:
	for i in mini(styles.size(),MAX_RESIDENTS):
		var style: Variant = styles[i]
		if typeof(style) == TYPE_INT:
			add_settled(state,i,int(style))

static func add_settled(state: Dictionary, resident_id: int, style: int) -> bool:
	if resident_id < 0 or style < 0 or style >= CARRY_WATER.size() or state.residents.has(resident_id) or state.residents.size() >= MAX_RESIDENTS:
		return false
	var jitter := posmod((resident_id % 4099)*37+99, 67)
	var value := _threshold(state,resident_id,0)
	@warning_ignore("integer_division")
	var warm := value*(12+jitter)/100
	state.residents[resident_id] = {"id":resident_id,"style":style,"stage":Stage.HOME,"seq":0,
		"work":warm,"threshold":value,"since":int(state.clock),"travel_ms":0,
		"order":-1,"last_meal_ms":-MIN_MEAL_GAP_MS,"meal_id":-1}
	return true

static func advance(state: Dictionary, elapsed_ms: int, is_heat: bool) -> void:
	var elapsed := clampi(elapsed_ms,0,MAX_TICK_MS)
	if elapsed <= 0:
		return
	state.clock = int(state.clock) + mini(elapsed, MAX_ORDER - int(state.clock))
	var now := int(state.clock)
	for r: Dictionary in state.residents.values():
		var spent := now - int(r.since)
		match int(r.stage):
			Stage.HOME:
				r.work = mini(int(r.threshold),int(r.work)+elapsed*(100+HEAT_BONUS if is_heat else 100))
				if r.work >= r.threshold:
					r.stage = Stage.SEEKING
					r.since = now
					r.seq = mini(MAX_ORDER,int(r.seq)+1)
			Stage.WALKING:
				if spent > int(r.travel_ms)+WALK_GRACE_MS:
					_retry(r,now)
			Stage.READY:
				if spent > READY_TTL_MS:
					_retry(r,now)
			Stage.RETURNING:
				if spent >= RETURN_TIMEOUT_MS:
					_home(state,r,now)

static func _retry(r: Dictionary, now: int) -> void:
	r.stage = Stage.HOME
	r.since = now
	r.travel_ms = 0
	r.work = maxi(0,int(r.threshold)-800000)

static func _home(state: Dictionary, r: Dictionary, now: int) -> void:
	r.stage = Stage.HOME
	r.since = now
	r.travel_ms = 0
	r.work = 0
	r.threshold = _threshold(state,int(r.id),int(r.seq))

## Only a completed authority-validated meal interaction is eligible. A nearby
## decorative actor, a plot upgrade, and pausing next to a kiosk yield nothing.
static func record_meal(state: Dictionary, resident_id: int, meal_id: int, venue: int, venue_rank: int, at: Vector2, station: Vector2) -> bool:
	var r: Dictionary = state.residents.get(resident_id,{})
	if r.is_empty() or int(r.stage) != Stage.HOME or meal_id < 0 or meal_id <= int(r.meal_id) or venue_rank <= 0:
		return false
	if not at.is_finite() or not station.is_finite() or at.distance_squared_to(station) > MEAL_RADIUS*MEAL_RADIUS:
		return false
	var now := int(state.clock)
	if now-int(r.last_meal_ms) < MIN_MEAL_GAP_MS:
		return false
	var rank := clampi(venue_rank,1,10)
	var bump_ms := 0
	match venue:
		Venue.SPICY_KIOSK:
			bump_ms = 10000+1400*rank
		Venue.CAFE:
			bump_ms = 5600+900*rank
		Venue.RESTAURANT:
			bump_ms = 7600+1100*rank
		_:
			return false
	r.last_meal_ms = now
	r.meal_id = meal_id
	r.work = mini(int(r.threshold),int(r.work)+bump_ms*100)
	return true

static func _earlier(a: Dictionary,b: Dictionary) -> bool:
	return a.since < b.since or (a.since == b.since and a.id < b.id)

static func _in_flight(state: Dictionary) -> int:
	var active := 0
	for r: Dictionary in state.residents.values():
		if int(r.stage) in [Stage.WALKING,Stage.READY,Stage.QUEUED]:
			active += 1
	return active

static func route_requests(state: Dictionary, max_count: int = 2) -> Array[Dictionary]:
	var pending: Array[Dictionary] = []
	var slots := clampi(MAX_IN_FLIGHT-_in_flight(state),0,maxi(0,max_count))
	if slots == 0:
		return pending
	for r: Dictionary in state.residents.values():
		if int(r.stage) == Stage.SEEKING:
			pending.append({"id":int(r.id),"seq":int(r.seq),"style":int(r.style),"since":int(r.since)})
	pending.sort_custom(_earlier)
	if pending.size() > slots:
		pending.resize(slots)
	return pending

## Set only after the actual route is found and a resident actor has been assigned.
## Host supplies time from that validated path length and movement speed.
static func start_route(state: Dictionary, resident_id: int, seq: int, travel_ms: int) -> bool:
	var r: Dictionary = state.residents.get(resident_id,{})
	if r.is_empty() or int(r.stage) != Stage.SEEKING or seq != int(r.seq) or _in_flight(state) >= MAX_IN_FLIGHT:
		return false
	if travel_ms < MIN_LOT_MS or travel_ms > 180000:
		return false
	r.stage = Stage.WALKING
	r.since = int(state.clock)
	r.travel_ms = travel_ms
	return true

static func cancel_route(state: Dictionary, resident_id: int, seq: int) -> bool:
	var r: Dictionary = state.residents.get(resident_id,{})
	if r.is_empty() or int(r.stage) not in [Stage.SEEKING,Stage.WALKING] or seq != int(r.seq):
		return false
	_retry(r,int(state.clock))
	return true

## Authority calls this with the simulated NPC's position, not a peer's claim.
## Travel elapsed + radius both matter: a timer on its own cannot materialise an order.
static func arrive_at_market(state: Dictionary, resident_id: int, seq: int, at: Vector2, market: Vector2) -> bool:
	var r: Dictionary = state.residents.get(resident_id,{})
	if r.is_empty() or int(r.stage) != Stage.WALKING or seq != int(r.seq):
		return false
	var now := int(state.clock)
	if now-int(r.since)+WALK_TOLERANCE_MS < int(r.travel_ms):
		return false
	if not at.is_finite() or not market.is_finite() or at.distance_squared_to(market) > MARKET_ARRIVAL_RADIUS*MARKET_ARRIVAL_RADIUS:
		return false
	r.stage = Stage.READY
	r.since = now
	return true

## One new tail ticket in the existing single queue; no changes to any old head.
## Call synchronously while appending exactly one slot to buyer_arrival_rules.
static func reserve_next(state: Dictionary, served_count: int, visible: int, intro_enabled: bool, has_bucket: bool, market_open: bool) -> Dictionary:
	if not has_bucket or not market_open or served_count < 0 or served_count > MAX_ORDER or visible < 0 or visible >= MAX_QUEUE:
		return {}
	var order_id := served_count+visible
	if order_id < (MIN_BOOTSTRAP_ID if intro_enabled else 1) or state.orders.has(order_id):
		return {}
	var now := int(state.clock)
	if now-int(state.last_offer_ms) < MIN_REQUEST_GAP_MS:
		return {}
	var eligible: Array[Dictionary] = []
	for r: Dictionary in state.residents.values():
		if int(r.stage) == Stage.READY:
			eligible.append(r)
	eligible.sort_custom(_earlier)
	if eligible.is_empty():
		return {}
	var winner: Dictionary = eligible[0]
	winner.stage = Stage.QUEUED
	winner.order = order_id
	winner.since = now
	var ticket := {"id":int(winner.id),"seq":int(winner.seq),"style":int(winner.style),"order":order_id}
	state.orders[order_id] = ticket
	state.last_offer_ms = now
	return ticket.duplicate()

static func ticket_at(state: Dictionary, order_id: int) -> Dictionary:
	var ticket: Dictionary = state.orders.get(order_id,{})
	return ticket.duplicate()

## Host calls after existing order validation/commit, never on a bare timer.
## Funds, debit, tutorial grant and science outcome remain solely in Session.
static func finish_committed_sale(state: Dictionary, order_id: int, new_served_count: int) -> Dictionary:
	if order_id < 0 or order_id >= MAX_ORDER or new_served_count != order_id+1:
		return {}
	var ticket: Dictionary = state.orders.get(order_id,{})
	if ticket.is_empty():
		return {}
	var r: Dictionary = state.residents.get(int(ticket.id),{})
	if r.is_empty() or int(r.stage) != Stage.QUEUED or int(r.seq) != int(ticket.seq) or int(r.order) != order_id:
		return {}
	state.orders.erase(order_id)
	r.stage = Stage.RETURNING
	r.since = int(state.clock)
	r.order = -1
	return ticket.duplicate()

static func returned_home(state: Dictionary, resident_id: int, seq: int, at: Vector2, home: Vector2) -> bool:
	var r: Dictionary = state.residents.get(resident_id,{})
	if r.is_empty() or int(r.stage) != Stage.RETURNING or int(r.seq) != seq:
		return false
	if not at.is_finite() or not home.is_finite() or at.distance_squared_to(home) > MARKET_ARRIVAL_RADIUS*MARKET_ARRIVAL_RADIUS:
		return false
	_home(state,r,int(state.clock))
	return true
