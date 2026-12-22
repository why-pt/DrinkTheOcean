extends RefCounted
## Transport, rest and lodging are separate upgrades. This module owns only
## progression rules, not tokens, session state, tides or customer spawning.
const KEYS := ["port", "beach", "cabins"]
const MAX_RANK := 10
const AD_TERMINAL_SITE := preload("res://gameplay/trade_base_layout.gd").LAPTOP
const AD_TERMINAL_RADIUS := 1.10
const MAX_BONUS_PERCENT := 160
const PORT_PRICES := [8, 24, 55, 95, 155, 240, 365, 530, 770, 1110]
const BEACH_PRICES := [6, 18, 38, 70, 116, 179, 270, 385, 550, 790]
const CABIN_PRICES := [12, 30, 60, 106, 168, 260, 390, 565, 805, 1140]
const PORT_CAPACITY := [2, 3, 5, 7, 9, 12, 15, 19, 23, 27, 32]
const BEACH_CAPACITY := [2, 3, 4, 6, 8, 11, 14, 17, 21, 25, 30]
const CABIN_CAPACITY := [2, 3, 5, 7, 9, 11, 14, 18, 21, 26, 30]
const STARTER_VISITORS := 2
const DAY_TRIP_ALLOWANCE := 3

static func initial() -> Dictionary:
	return {"port": 0, "beach": 0, "cabins": 0}

static func normalize(state: Dictionary) -> Dictionary:
	return {"port": _rank(state, "port"), "beach": _rank(state, "beach"), "cabins": _rank(state, "cabins")}

static func price(kind: String, current: int) -> int:
	if current < 0 or current >= MAX_RANK:
		return -1
	match kind:
		"port": return PORT_PRICES[current]
		"beach": return BEACH_PRICES[current]
		"cabins": return CABIN_PRICES[current]
		_: return -1

static func required_port(kind: String, current: int) -> int:
	if current < 0 or current >= MAX_RANK:
		return -1
	match kind:
		"port": return 0
		"beach", "cabins": return current + 1
		_: return -1

static func can_upgrade(state: Dictionary, kind: String) -> bool:
	var requirement := required_port(kind, _rank(state, kind))
	return requirement >= 0 and _rank(state, "port") >= requirement

static func capacities(state: Dictionary) -> Dictionary:
	var port := int(PORT_CAPACITY[_rank(state, "port")])
	var beach := int(BEACH_CAPACITY[_rank(state, "beach")])
	var cabins := int(CABIN_CAPACITY[_rank(state, "cabins")])
	# The first five seats work without new facilities: three short beach trips
	# plus the two existing places. Larger parties need both kinds of capacity.
	var arrivals := mini(port, DAY_TRIP_ALLOWANCE + mini(beach, cabins))
	return {"port": port, "beach": beach, "cabins": cabins, "arrivals": arrivals}

static func bonus_percent(state: Dictionary) -> int:
	var places := int(capacities(state)["arrivals"])
	if places <= STARTER_VISITORS:
		return 0
	if places <= 5:
		return (places - STARTER_VISITORS) * 8
	return mini(MAX_BONUS_PERCENT, 24 + roundi(float(places - 5) * 136.0 / 27.0))

static func _rank(state: Dictionary, key: String) -> int:
	var raw: Variant = state.get(key, 0)
	if raw is int:
		return clampi(raw, 0, MAX_RANK)
	if raw is float and is_finite(raw):
		return int(clampf(raw, 0.0, float(MAX_RANK)))
	return 0
