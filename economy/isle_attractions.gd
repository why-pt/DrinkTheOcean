extends RefCounted
## Pure attraction levels. The host owns the resort-credit ledger and awards;
## rendering and visitor movement read these same world-local anchor positions.
const KEYS := ["statue", "tower", "fountain"]
const MAX_RANK := 10
const ARRIVAL_BONUS_PER_RANK := 2
const MAX_ARRIVAL_BONUS_PERCENT := 60
const STATUE_AT := Vector2(-3.1, 8.55)
const TOWER_AT := Vector2(-6.4, 40.5)
const FOUNTAIN_AT := Vector2(14.75, 2.1)
const ANCHORS := {"statue": STATUE_AT, "tower": TOWER_AT, "fountain": FOUNTAIN_AT}
const NAMES := {"statue": "Статуя", "tower": "Смотровая башня", "fountain": "Фонтан"}
const PRICES := {
	"statue": [4, 9, 15, 24, 37, 53, 74, 100, 133, 170],
	"tower": [6, 12, 19, 30, 45, 63, 85, 114, 148, 187],
	"fountain": [5, 10, 17, 26, 40, 57, 79, 106, 140, 180]
}

static func initial() -> Dictionary:
	return {"statue": 0, "tower": 0, "fountain": 0}

static func normalize(state: Dictionary) -> Dictionary:
	return {"statue": _rank(state, "statue"), "tower": _rank(state, "tower"), "fountain": _rank(state, "fountain")}

static func price(kind: String, current: int) -> int:
	if not PRICES.has(kind) or current < 0 or current >= MAX_RANK:
		return -1
	return PRICES[kind][current]

## Next level N needs themed tourism N-1 and infrastructure N-2 (min 1).
## Other branches need only level 1 to open the island tourist economy.
static func requirements(kind: String, current: int) -> Dictionary:
	if price(kind, current) < 0:
		return {}
	var tourism := {"port": 1, "beach": 1, "cabins": 1}
	var infra := {}
	var tourism_rank := maxi(1, current)
	var infra_rank := maxi(1, current - 1)
	match kind:
		"statue":
			tourism["cabins"] = tourism_rank
			infra["services"] = infra_rank
		"tower":
			tourism["port"] = tourism_rank
			infra["roads"] = infra_rank
		"fountain":
			tourism["beach"] = tourism_rank
			infra["power"] = infra_rank
	return {"tourism": tourism, "infra": infra}

static func can_upgrade(tourism: Dictionary, resort: Dictionary, state: Dictionary, kind: String) -> bool:
	var needs := requirements(kind, _rank(state, kind))
	if needs.is_empty():
		return false
	for key: String in needs.tourism:
		if _rank(tourism, key) < int(needs.tourism[key]):
			return false
	for key: String in needs.infra:
		if _rank(resort, key) < int(needs.infra[key]):
			return false
	return true

static func arrival_bonus_percent(state: Dictionary) -> int:
	return ARRIVAL_BONUS_PER_RANK * (_rank(state, "statue") + _rank(state, "tower") + _rank(state, "fountain"))

static func _rank(state: Dictionary, key: String) -> int:
	var value: Variant = state.get(key, 0)
	if value is int:
		return clampi(value, 0, MAX_RANK)
	if value is float and is_finite(value):
		return int(clampf(value, 0.0, float(MAX_RANK)))
	return 0
