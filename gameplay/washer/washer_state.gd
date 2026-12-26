extends RefCounted
## Only the host calls consider_gull(), tick_host() or pay_pulse().
const SAVE := "wash_station_v1"
const WIRE := "_wash_station_v1"
const Base = preload("res://gameplay/trade_base_layout.gd")
const Clock = preload("res://gameplay/isle_day_clock.gd")
const STATION := Base.CHECKOUT_FRAME + Vector2(-0.88, 0.63)
const REACH := 1.65
const DOSE_ML := 30
const LAYERS_PER_MARK := 3
const MAX_LAYERS := 9
const GAP := 0.32
const FX_TIME := 0.42
const FLY_TIME := 5.0
const LAND_LEFT := 2.45
const START_GRACE := 180.0
const REST := 300.0

var layers := 0
var serial := 0
var owner := -1
var target := -1
var fx_left := 0.0
var gap_left := 0.0
var fly_left := 0.0
var rest_left := START_GRACE
var last_gull := -1
var offered := false

static func valid_save(v: Variant) -> bool:
	return v is Array and v.size() == 2 and v[0] is int and v[0] >= 0 and v[0] <= MAX_LAYERS and v[1] is int and v[1] >= 0 and v[1] <= int(REST * 1000)

## Only the working side of the stall is reachable. Looking through the rear wall
## must not permit spraying (host and prompt share this same bound).
static func at_station(at: Vector2) -> bool:
	var relative := at - Base.CHECKOUT_FRAME
	return at.is_finite() and at.distance_squared_to(STATION) <= REACH * REACH and (relative.y >= 0.60 or (relative.x <= -0.75 and relative.y >= 0.0))

func restore(v: Variant) -> void:
	layers = int(v[0]) if valid_save(v) else 0
	rest_left = float(v[1]) / 1000.0 if valid_save(v) else START_GRACE
	last_gull = -1
	serial = 0
	target = -1
	owner = -1
	fly_left = 0.0
	fx_left = 0.0
	gap_left = 0.0
	offered = false

func persist() -> Array:
	return [layers, clampi(roundi(rest_left * 1000.0), 0, int(REST * 1000))]

func wire() -> Array:
	return [layers, serial, owner, target, ceili(fx_left * 1000), ceili(fly_left * 1000)]

func accept(v: Variant) -> void:
	if v == null: # Older host offering no feature, not a malformed delta.
		restore(null)
		return
	if not (v is Array and v.size() == 6): return
	for x in v:
		if not x is int: return
	if v[0] < 0 or v[0] > MAX_LAYERS or v[1] < serial or v[2] < -1 or v[2] > 1 or v[3] < -1 or v[3] > 2 or v[4] < 0 or v[4] > 421 or v[5] < 0 or v[5] > 5001:
		return
	layers = v[0]
	serial = v[1]
	owner = v[2]
	target = v[3]
	fx_left = v[4] / 1000.0
	fly_left = v[5] / 1000.0
	offered = true

static func legal_operator(seat: int, is_busy: bool, load_ml: int, in_air: bool) -> bool:
	return seat >= 0 and seat <= 1 and not is_busy and load_ml == 0 and not in_air

func buyer_rate() -> float:
	return 1.0 - 0.04 * float(layers) / float(MAX_LAYERS)

func consider_gull(id: int, served: int, day_ms: float) -> bool:
	if id < 0 or id == last_gull: return false
	last_gull = id
	if rest_left > 0.0 or fly_left > 0.0 or layers >= MAX_LAYERS or served < 5 or Clock.sun_direction(day_ms).y < 0.18: return false
	rest_left = REST
	fly_left = FLY_TIME
	return true

func visual_tick(dt: float) -> void:
	fly_left = maxf(0.0, fly_left - dt)
	fx_left = maxf(0.0, fx_left - dt)

func tick_host(dt: float) -> bool:
	var prev := fly_left
	visual_tick(dt)
	rest_left = maxf(0.0, rest_left - dt)
	gap_left = maxf(0.0, gap_left - dt)
	if prev > LAND_LEFT and fly_left <= LAND_LEFT and layers < MAX_LAYERS:
		layers = mini(MAX_LAYERS, layers + LAYERS_PER_MARK)
		serial += 1
		return true
	return false

## Debit is committed with the layer mutation by Session in the same physics callback.
## Strict observed serial prevents both players (or an old packet) buying the same layer.
func pay_pulse(seat: int, expected: int, tank: int, reserve: int) -> int:
	if expected != serial or (seat < 0 or seat > 1) or layers == 0 or tank - maxi(0, reserve) < DOSE_ML:
		return 0
	if gap_left > 0.0 or (fx_left > 0.0 and seat != owner):
		return 0
	owner = seat
	@warning_ignore("integer_division")
	target = (layers - 1) / LAYERS_PER_MARK
	gap_left = GAP
	fx_left = FX_TIME
	layers -= 1
	serial += 1
	return DOSE_ML
