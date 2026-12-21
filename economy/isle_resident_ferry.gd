extends RefCounted
## Pure permanent-settlement rules. Tourist buyer traffic remains a separate
## system. The authority owns the voyage timer, saves, and population awards.
const Tourism = preload("res://economy/island_tourism.gd")
const MAX_RANK := 10
const MAX_RESIDENTS := 30
const MIN_PORT_RANK := 1
const MIN_CABIN_RANK := 2
const BASE_VOYAGE_MS := 34000
const MIN_VOYAGE_MS := 16000
const PORT_STEP_MS := 1000
const SHIP_STEP_MS := 900
const SEAT_COUNTS := [1, 2, 3, 4, 5, 6, 8, 10, 12, 15, 20]
const PRICES := [4, 9, 16, 25, 38, 53, 70, 95, 124, 159]
const NAMES := [
	"Береговая лодка", "Пассажирская лодка", "Катер", "Малый паром",
	"Двухпалубный катер", "Рейсовый паром", "Прибрежный теплоход",
	"Островной паром", "Межостровный паром", "Пассажирский теплоход", "Океанский паром"
]

static func price(level: int) -> int:
	return PRICES[level] if level >= 0 and level < MAX_RANK else -1

static func required_port(level: int) -> int:
	return level + 1 if level >= 0 and level < MAX_RANK else -1

static func can_upgrade(tourism: Dictionary, ship_level: int) -> bool:
	var requirement := required_port(ship_level)
	return requirement >= MIN_PORT_RANK and _rank(tourism.get("port", 0), MAX_RANK) >= requirement

static func resident_capacity(tourism: Dictionary) -> int:
	var cabins := _rank(tourism.get("cabins", 0), Tourism.MAX_RANK)
	if cabins < MIN_CABIN_RANK:
		return 0
	return mini(Tourism.CABIN_CAPACITY[cabins], MAX_RESIDENTS)

static func seats(ship_level: int, tourism: Dictionary) -> int:
	var port := _rank(tourism.get("port", 0), Tourism.MAX_RANK)
	if port < MIN_PORT_RANK:
		return 0
	return mini(Tourism.PORT_CAPACITY[port], SEAT_COUNTS[normalize_level(ship_level)])

static func arrival_count(population: int, tourism: Dictionary, ship_level: int) -> int:
	var available := maxi(0, resident_capacity(tourism) - normalize_residents(population))
	return mini(available, seats(ship_level, tourism))

static func active(population: int, tourism: Dictionary, ship_level: int) -> bool:
	return arrival_count(population, tourism, ship_level) > 0

static func voyage_ms(ship_level: int, tourism: Dictionary) -> int:
	var port := _rank(tourism.get("port", 0), Tourism.MAX_RANK)
	return maxi(MIN_VOYAGE_MS, BASE_VOYAGE_MS - maxi(0, port - MIN_PORT_RANK) * PORT_STEP_MS
		- normalize_level(ship_level) * SHIP_STEP_MS)

static func normalize_level(value: Variant) -> int:
	return _rank(value, MAX_RANK)

static func normalize_residents(value: Variant) -> int:
	return _rank(value, MAX_RESIDENTS)

static func _rank(value: Variant, max_rank: int) -> int:
	if value is int:
		return clampi(value, 0, max_rank)
	if value is float and is_finite(value):
		return int(clampf(value, 0.0, float(max_rank)))
	return 0
