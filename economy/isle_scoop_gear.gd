extends RefCounted
## Optional personal equipment; upgrades remain in TradeRules' vessel tier.
## Ownership is a bitset; equipping never consumes the item or changes the tier.
const TradeRules = preload("res://economy/trade_rules.gd")
const BASE := 0
const LADLE := 1
const HOSE := 2
const WATER_BAG := 3
const KEYS := [LADLE, HOSE, WATER_BAG]
const MAX_ID := WATER_BAG
const MAX_MASK := (1 << MAX_ID) - 1
const HOSE_REACH := 2.45
const PRICES := [0, 8, 12, 14]
const REQUIRED_TIERS := [0, 1, 2, 3]
const NAMES := ["Штатная ёмкость", "Мерный ковш", "Заборный шланг", "Гидромешок"]
const DETAILS := [
	"Ёмкость и долив по текущему снаряжению.",
	"75% штатного объёма. Можно доливать даже до покупки канистры.",
	"Штатный объём. Черпает воду с расстояния до 2,45 м.",
	"150% штатного объёма. Сначала полностью опустошите мешок, затем черпайте снова.",
]

static func is_valid(id: int) -> bool:
	return id >= BASE and id <= MAX_ID

static func bit(id: int) -> int:
	return (1 << (id - 1)) if id > BASE and is_valid(id) else 0

static func price(id: int) -> int:
	return PRICES[id] if is_valid(id) else -1

static func required_tier(id: int) -> int:
	return REQUIRED_TIERS[id] if is_valid(id) else -1

static func owns(mask: int, id: int) -> bool:
	return id == BASE or (mask >= 0 and (mask & bit(id)) != 0)

static func can_equip(mask: int, tier: int, id: int) -> bool:
	return is_valid(id) and tier >= required_tier(id) and owns(mask, id)

static func can_buy(mask: int, tier: int, id: int) -> bool:
	return id > BASE and is_valid(id) and mask >= 0 and tier >= required_tier(id) and not owns(mask, id)

static func normalize_mask(value: Variant) -> int:
	var integer := _nonnegative_integer(value)
	return (integer & MAX_MASK) if integer >= 0 else 0

static func normalize_equipped(mask: int, tier: int, value: Variant) -> int:
	var id := _nonnegative_integer(value)
	return id if can_equip(mask, tier, id) else BASE

static func capacity_ml(base: int, id: int) -> int:
	var amount := maxi(base, 0)
	match id:
		LADLE: return amount - (amount / 4) - (1 if amount % 4 != 0 else 0)
		WATER_BAG: return amount + amount / 2
		_: return amount

static func capacity_for_tier(tier: int, id := BASE) -> int:
	var rank := clampi(tier, 0, TradeRules.TOOL_CAPACITIES_ML.size() - 1)
	return capacity_ml(TradeRules.TOOL_CAPACITIES_ML[rank], id if rank >= required_tier(id) else BASE)

static func permits_refill(tier: int, id: int) -> bool:
	match id:
		LADLE: return true
		WATER_BAG: return false
		_: return tier >= TradeRules.TOOL_REFILL_TIER

static func reach(id: int, base: float) -> float:
	return maxf(base, HOSE_REACH) if id == HOSE else maxf(0.0, base)

static func _nonnegative_integer(value: Variant) -> int:
	if value is int and value >= 0:
		return value
	# Save JSON represents numbers as floats; reject fractions and overflow,
	# rather than converting arbitrary data into an owned equipment bit.
	if value is float and is_finite(value) and value >= 0.0 and value <= 2147483647.0 and floor(value) == value:
		return int(value)
	return -1
