extends RefCounted
## Standalone observations and cosmetic event sites for the open-island outline.
## All positions are island-local x/z. Neither function changes caller state.

const KIND_GULL_SWARM := 1
const KIND_WASHED_CRATE := 2
const KIND_TIDE_MESSAGE := 3

const REGIONS := [
	{"id": &"west_headland", "title": "Маячный мыс", "center": Vector2(-14.0,-2.0), "extent": Vector2(6.6,6.1),
		"observation": &"observe_west_lighthouse", "xz": Vector2(-12.0,-0.5), "radius": 2.4,
		"text": "Отсюда видны маяк, причал и путь обратно к лавке."},
	{"id": &"inland_grove", "title": "Пальмовый холм", "center": Vector2(0,10.0), "extent": Vector2(8.7,6.8),
		"observation": &"observe_inland_overlook", "xz": Vector2(0.0,9.0), "radius": 2.6,
		"text": "С холма видна вся бухта. Горсть жетонов за весь океан — пока только начало."},
	{"id": &"east_cove", "title": "Восточная бухта", "center": Vector2(13.0,3.0), "extent": Vector2(6.4,6.0),
		"observation": &"observe_east_tide_line", "xz": Vector2(15.7,4.2), "radius": 2.0,
		"text": "На песке видно, докуда недавно доходила вода."}
]


# Tiny diegetic jokes; locally discovered once per visit, no rewards or save state.
const EASTER_EGGS := [
	{"id": &"egg_lighthouse_scale", "region": &"west_headland", "title": "Служебное объявление",
		"xz": Vector2(-12.15, 1.67), "radius": 0.88,
		"text": "Уровень воды: сикс-севен. Единицы забыли подписать."},
	{"id": &"egg_grove_herb", "region": &"inland_grove", "title": "Бирка на песке",
		"xz": Vector2(1.75, 9.56), "radius": 0.91,
		"text": "Черемша морская. Поливать только после осушения океана."},
	{"id": &"egg_east_backrooms", "region": &"east_cove", "title": "Номер на камне",
		"xz": Vector2(15.95, 4.35), "radius": 0.70,
		"text": "Бекрумс, уровень «Бухта». На выходе спросят чек."}
]

const EVENT_SITES := {
	KIND_GULL_SWARM: [
		{"id": &"gulls_pier", "xz": Vector2(4.0,-5.7), "environment": &"pier_air", "min_stage": 0},
		{"id": &"gulls_east_cove", "xz": Vector2(15.1,3.6), "environment": &"cove_air", "min_stage": 0},
		{"id": &"gulls_west_headland", "xz": Vector2(-15.9,-4.8), "environment": &"coast_air", "min_stage": 0}
	],
	KIND_WASHED_CRATE: [
		{"id": &"crate_east_dry_edge", "xz": Vector2(16.1,7.6), "environment": &"dry_wrack_line", "min_stage": 0},
		{"id": &"crate_west_dry_edge", "xz": Vector2(-17.7,6.3), "environment": &"dry_wrack_line", "min_stage": 0},
		{"id": &"crate_north_dry_edge", "xz": Vector2(2.1,15.3), "environment": &"dry_wrack_line", "min_stage": 0}
	],
	KIND_TIDE_MESSAGE: [
		{"id": &"bottle_west_tidal_shelf", "xz": Vector2(-17.5,10.9), "environment": &"exposed_tidal_shelf", "min_stage": 1},
		{"id": &"bottle_east_tidal_shelf", "xz": Vector2(17.6,5.2), "environment": &"exposed_tidal_shelf", "min_stage": 1},
		{"id": &"bottle_north_tidal_shelf", "xz": Vector2(-3.1,17.1), "environment": &"exposed_tidal_shelf", "min_stage": 2}
	]
}

# Empty outside the three regions, or if the coordinate was invalid.
static func region_at(xz: Vector2) -> Dictionary:
	if not xz.is_finite():
		return {}
	var best := {}
	var nearest := 1.0
	for region in REGIONS:
		var ratio: Vector2 = (xz - Vector2(region.center)) / Vector2(region.extent)
		var distance := ratio.length_squared()
		if distance <= 1.0 and (best.is_empty() or distance < nearest):
			best = region
			nearest = distance
	return {"id": best.id, "title": best.title} if not best.is_empty() else {}

# Caller marks observed[token] = true after rendering the local note. No
# system-owned journal, reward, join/reconnect changes or save format.
static func observe(xz: Vector2, observed: Dictionary) -> Dictionary:
	if not xz.is_finite():
		return {}
	for egg in EASTER_EGGS:
		if not observed.has(egg.id) and xz.distance_squared_to(egg.xz) <= float(egg.radius) ** 2.0:
			return {"id": egg.id, "region": egg.region, "title": egg.title, "text": egg.text, "xz": egg.xz}
	for region in REGIONS:
		if observed.has(region.observation):
			continue
		if xz.distance_squared_to(region.xz) <= float(region.radius) ** 2.0:
			return {"id": region.observation, "region": region.id, "title": region.title, "text": region.text, "xz": region.xz}
	return {}

# The authoritative caller validates candidate footprint, dry/wet height, route
# clearance and authored obstacles at the CURRENT tide. validate(xz,environment)
# returns bool. Fail closed if unmapped/invalid; never spawn in random world space.
# Pass the prior marker ID for this event kind to prefer a different location.
static func pick_event_anchor(world_seed: int, bucket: int, kind: int, tide_stage: int, validate: Callable, avoid_anchor_id: StringName = &"") -> Dictionary:
	if bucket < 0 or tide_stage < 0 or not EVENT_SITES.has(kind) or not validate.is_valid():
		return {}
	var choices: Array = EVENT_SITES[kind]
	var hash_data := ("%d|%d|%d|evrei-open-island-site-v1" % [world_seed,bucket,kind]).sha256_buffer()
	var sample := int(hash_data[0]) * 256 + int(hash_data[1])
	var start := posmod(sample, choices.size())
	for i in choices.size():
		var site: Dictionary = choices[(start + i) % choices.size()]
		if int(site.min_stage) > tide_stage or site.id == avoid_anchor_id:
			continue
		if validate.call(site.xz, site.environment) == true:
			return site.duplicate()
	return {}
