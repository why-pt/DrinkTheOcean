extends RefCounted
## Pure second-layer progression. Credits are a separate integer ledger; the
## host receives them only after a paid order is committed and spends them here.
const KEYS := ["roads", "power", "services"]
const MAX_RANK := 10
const MAX_CREDITS := 1_000_000
const ROAD_PERCENT_PER_RANK := 3
const MAX_ARRIVAL_BONUS_PERCENT := MAX_RANK * ROAD_PERCENT_PER_RANK
const ROADS_PRICES := [4, 8, 14, 23, 35, 51, 72, 98, 131, 171]
const POWER_PRICES := [5, 10, 17, 27, 41, 58, 80, 107, 141, 181]
const SERVICES_PRICES := [5, 9, 15, 24, 37, 53, 74, 101, 134, 174]
const TOURISM_KEYS := ["port", "beach", "cabins"]

static func initial() -> Dictionary:
	return {"roads": 0, "power": 0, "services": 0}

static func normalize(state: Dictionary) -> Dictionary:
	return {"roads": _rank(state, "roads"), "power": _rank(state, "power"), "services": _rank(state, "services")}

static func normalize_credits(raw: Variant) -> int:
	if raw is int:
		return clampi(raw, 0, MAX_CREDITS)
	if raw is float and is_finite(raw):
		return int(clampf(raw, 0.0, float(MAX_CREDITS)))
	return 0

static func is_open(tourism: Dictionary) -> bool:
	for kind: String in TOURISM_KEYS:
		if _rank(tourism, kind) < 1:
			return false
	return true

static func price(kind: String, current: int) -> int:
	if current < 0 or current >= MAX_RANK:
		return -1
	match kind:
		"roads": return ROADS_PRICES[current]
		"power": return POWER_PRICES[current]
		"services": return SERVICES_PRICES[current]
		_: return -1

## Every requirement is keyed by the exact corresponding state field.
## An upgrade to N only checks other infrastructure at N-1 or lower, so
## upgrading a whole level in sequence can never form a circular dependency.
static func requirements(kind: String, current: int) -> Dictionary:
	if price(kind, current) < 0:
		return {}
	var next := current + 1
	var tourism := {"port": 1, "beach": 1, "cabins": 1}
	var infra := {}
	var main_facility := maxi(1, next - 1)
	match kind:
		"roads":
			tourism["port"] = main_facility
			infra["power"] = maxi(0, next - 3)
		"power":
			tourism["cabins"] = main_facility
			infra["roads"] = next - 1
		"services":
			tourism["beach"] = main_facility
			infra["power"] = next - 1
	return {"tourism": tourism, "infra": infra}

static func can_upgrade(tourism: Dictionary, infra: Dictionary, kind: String) -> bool:
	var needs := requirements(kind, _rank(infra, kind))
	if needs.is_empty():
		return false
	for key: String in needs.tourism:
		if _rank(tourism, key) < int(needs.tourism[key]):
			return false
	for key: String in needs.infra:
		if _rank(infra, key) < int(needs.infra[key]):
			return false
	return true

static func arrival_bonus_percent(infra: Dictionary) -> int:
	return _rank(infra, "roads") * ROAD_PERCENT_PER_RANK

static func power_levy(tourism: Dictionary, infra: Dictionary) -> int:
	# Utility levy grows only as cabins can actually use the available power.
	var occupied_ranks := mini(_rank(tourism, "cabins"), _rank(infra, "power"))
	return (occupied_ranks + 1) / 2

static func service_levy(infra: Dictionary, clean_sale: bool) -> int:
	var rank := _rank(infra, "services")
	return 0 if rank == 0 or not clean_sale else 1 + (rank - 1) / 3

static func credits_per_sale(tourism: Dictionary, infra: Dictionary, clean_sale := false) -> int:
	if not is_open(tourism):
		return 0
	# Guaranteed base income: even with no utility or clean-water bonus, a
	# fully paid order advances the separate resort progression.
	return 1 + power_levy(tourism, infra) + service_levy(infra, clean_sale)

static func _rank(state: Dictionary, key: String) -> int:
	var value: Variant = state.get(key, 0)
	if value is int:
		return clampi(value, 0, MAX_RANK)
	if value is float and is_finite(value):
		return int(clampf(value, 0.0, float(MAX_RANK)))
	return 0
