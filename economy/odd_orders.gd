extends RefCounted
## Pure shared board rules. The host owns held cargo, water transfer, deadlines
## and rewards. Completion persists; the absolute monotonic deadline does not.
const BOARD_AT := Vector2(-3.15, 3.8)
const DELIVERY_AT := Vector2(40.8, 46.6)
const BOARD_RADIUS := 1.55
const DELIVERY_RADIUS := 1.65
const REQUIRED_TOOL_TIER := 1
const BULK_ID := "ocean_tea"
const TIMED_ID := "fishless_soup"
const BULK_TITLE := "Чай из океана"
const TIMED_TITLE := "Уха без рыбы"
const BULK_TARGET_ML := 12000
const TIMED_TARGET_ML := 3000
const BULK_REWARD_TOKENS := 32
const TIMED_REWARD_TOKENS := 14
const TIMED_LIMIT_MS := 55000

static func initial() -> Dictionary:
	return {"bulk_ml": 0, "timed_done": false}

static func normalize(saved: Dictionary) -> Dictionary:
	var raw_bulk: Variant = saved.get("bulk_ml", 0)
	var bulk := 0
	if raw_bulk is int:
		bulk = clampi(raw_bulk, 0, BULK_TARGET_ML)
	elif raw_bulk is float and is_finite(raw_bulk):
		bulk = int(clampf(raw_bulk, 0.0, float(BULK_TARGET_ML)))
	var done: Variant = saved.get("timed_done", false)
	return {"bulk_ml": bulk, "timed_done": done is bool and done}

static func has_bucket(tier: int) -> bool:
	return tier >= REQUIRED_TOOL_TIER

static func bulk_remaining_ml(already_ml: int) -> int:
	return BULK_TARGET_ML - clampi(already_ml, 0, BULK_TARGET_ML)

static func bulk_take_ml(already_ml: int, held_ml: int) -> int:
	return mini(bulk_remaining_ml(already_ml), maxi(held_ml, 0))

static func bulk_complete(already_ml: int) -> bool:
	return bulk_remaining_ml(already_ml) == 0

static func deadline_from(now_ms: int) -> int:
	return now_ms + TIMED_LIMIT_MS

static func remaining_ms(deadline_ms: int, now_ms: int) -> int:
	if deadline_ms <= 0 or now_ms >= deadline_ms:
		return 0
	return deadline_ms - now_ms

static func can_start_timed(tier: int, deadline_ms: int, now_ms: int, already_done := false) -> bool:
	return has_bucket(tier) and not already_done and remaining_ms(deadline_ms, now_ms) == 0

static func can_deliver(held_ml: int, deadline_ms: int, now_ms: int, already_done := false) -> bool:
	return not already_done and held_ml >= TIMED_TARGET_ML and remaining_ms(deadline_ms, now_ms) > 0

static func timed_take_ml(held_ml: int, deadline_ms: int, now_ms: int, already_done := false) -> int:
	return TIMED_TARGET_ML if can_deliver(held_ml, deadline_ms, now_ms, already_done) else 0

static func format_litres(ml: int) -> String:
	var amount := maxi(0, ml)
	var fraction := amount % 1000
	if fraction == 0:
		return "%d л" % (amount / 1000)
	var decimals := ("%03d" % fraction).rstrip("0")
	return "%d,%s л" % [amount / 1000, decimals]

static func format_time(ms: int) -> String:
	var seconds := ceili(float(maxi(ms, 0)) / 1000.0)
	return "%d:%02d" % [seconds / 60, seconds % 60]
