extends RefCounted
## Pure authority-side photo adventure. Two distinct compositions, any order,
## no deadline. The host supplies position and timestamps, not the client.
const Map = preload("res://gameplay/open_map.gd")
const TITLE := "Открытка Дальней бухты"
const SITE_COUNT := 2
const ALL_SHOTS := (1 << SITE_COUNT) - 1
const REWARD_TOKENS := 6
const SHOOT_RADIUS := 1.25
const EYE_HEIGHT := 1.65 # Matches the first-person trade camera.
const AIM_DEGREES := 13.0
const HOLD_MS := 1050
const SAMPLE_GAP_MS := 280
const SAMPLE_CREDIT_MS := 150
const STANDS := [Vector2(47.20, 49.24), Vector2(49.70, 68.30)]
const SUBJECTS := [Vector2(51.92, 51.55), Vector2(53.20, 72.10)]
const SUBJECT_HEIGHTS := [0.61, 1.45]
const LABELS := ["Сломанный причал", "Домик сетей"]
const PROMPTS := ["Поймайте в кадр старые сваи причала", "Наведите рамку на домик с сетями"]
# A direct segment would cross a small high-tide inlet. The marked path goes
# around its inland shoulder and rejoins the coast above the bay.
const WALK_BETWEEN := [Vector2(47.20,49.24), Vector2(44.25,51.58), Vector2(43.55,55.70),
	Vector2(43.50,60.70), Vector2(45.46,64.56), Vector2(48.22,66.84), Vector2(49.70,68.30)]

static func initial(saved_mask: Variant = 0) -> Dictionary:
	return {"mask": normalize_mask(saved_mask), "lenses": [{}, {}]}

static func valid_mask(value: Variant) -> bool:
	return value is int and value >= 0 and value <= ALL_SHOTS

static func normalize_mask(value: Variant) -> int:
	return int(value) if valid_mask(value) else 0

static func capture_count(mask: int) -> int:
	var valid := normalize_mask(mask)
	return int((valid & 1) != 0) + int((valid & 2) != 0)

static func has_shot(mask: int, site: int) -> bool:
	return _valid_site(site) and (normalize_mask(mask) & (1 << site)) != 0

static func marker_near(at: Vector2) -> int:
	if not at.is_finite():
		return -1
	for site in SITE_COUNT:
		if at.distance_squared_to(STANDS[site]) <= SHOOT_RADIUS * SHOOT_RADIUS:
			return site
	return -1

## Visual scatter only: leave standing rings and the two lens cones clear.
static func blocks_scatter(at: Vector2, margin: float) -> bool:
	for site in SITE_COUNT:
		if at.distance_to(STANDS[site]) < SHOOT_RADIUS + margin:
			return true
		var closest := Geometry2D.get_closest_point_to_segment(at, STANDS[site], SUBJECTS[site])
		if at.distance_to(closest) < 0.45 + margin:
			return true
	return false

static func target(site: int) -> Vector3:
	if not _valid_site(site):
		return Vector3.INF
	var at: Vector2 = SUBJECTS[site]
	return Vector3(at.x, Map.ground_y(at) + float(SUBJECT_HEIGHTS[site]), at.y)

static func player_eye(at: Vector2, floor_y: float) -> Vector3:
	return Vector3(at.x, floor_y + EYE_HEIGHT, at.y)

## Can be used locally for the crosshair without granting a photo. When a
## preview straddles the boundary, the host still controls the earned frame.
static func focus(site: int, eye: Vector3, look: Vector3) -> Dictionary:
	var result := {"near": false, "clear": false, "aligned": false, "error_degrees": 180.0,
		"target": target(site), "hint": ""}
	if not _valid_site(site):
		return result
	result.hint = PROMPTS[site]
	if not eye.is_finite() or marker_near(Vector2(eye.x, eye.z)) != site:
		result.hint = "Встаньте у рамки для снимка"
		return result
	result.near = true
	var length_sq := look.length_squared()
	# Reject degenerate and non-finite vectors rather than trying to normalize them.
	if not look.is_finite() or not is_finite(length_sq) or length_sq < 0.1 or length_sq > 4.0:
		return result
	var subject: Vector3 = result.target
	var direction := (subject - eye).normalized()
	result.error_degrees = rad_to_deg(acos(clampf(look.normalized().dot(direction), -1.0, 1.0)))
	result.clear = _terrain_clear(eye, subject)
	result.aligned = result.clear and float(result.error_degrees) <= AIM_DEGREES
	if not result.clear:
		result.hint = "Отойдите от склона, чтобы открыть вид"
	elif result.aligned:
		result.hint = "Удерживайте рамку на цели"
	return result

static func progress_for(state: Dictionary, slot: int, site: int) -> int:
	if slot < 0 or slot > 1 or not _valid_site(site) or int(state.lenses[slot].get("site", -1)) != site:
		return 0
	return clampi(int(state.lenses[slot].get("held_ms", 0)), 0, HOLD_MS)

## Forget transient focus on release, disconnect, modality change or jump.
## Keep the state's completion mask; it belongs to the world, not a player.
static func cancel(state: Dictionary, slot: int) -> void:
	if slot >= 0 and slot <= 1:
		state.lenses[slot] = {}

## Send fresh orientation samples while holding the shutter. A host should
## authenticate the slot and build eye from the latest authoritative player
## location and foot height, reject airborne samples, and pass host monotonic
## time (e.g. Time.get_ticks_msec()). The caller NEVER accepts a client pose's
## location, elapsed time or reward. The saved field is just `mask`.
static func sample(state: Dictionary, slot: int, site: int, eye: Vector3, look: Vector3,
		host_now_ms: int, grounded: bool = true) -> Dictionary:
	var mask := normalize_mask(state.mask)
	var reply := {"recorded": false, "mask": mask, "held_ms": 0, "tokens": 0}
	if slot < 0 or slot > 1:
		return reply
	if not _valid_site(site) or host_now_ms < 0 or not grounded or has_shot(mask, site):
		cancel(state, slot)
		return reply
	var previous: Dictionary = state.lenses[slot]
	if host_now_ms <= int(previous.get("time", -1)):
		# Multiple commands in the same server instant cannot accumulate time.
		reply.held_ms = progress_for(state, slot, site)
		return reply
	var inspected := focus(site, eye, look)
	if not bool(inspected.aligned):
		state.lenses[slot] = {"site": site, "time": host_now_ms, "held_ms": 0, "aligned": false}
		return reply
	var elapsed := host_now_ms - int(previous.get("time", -1))
	# Credit only consecutive aligned poses, never downtime or the first sample.
	var held := 0
	if int(previous.get("site", -1)) == site and bool(previous.get("aligned", false)) and elapsed <= SAMPLE_GAP_MS:
		held = int(previous.held_ms) + mini(SAMPLE_CREDIT_MS, elapsed)
	if held < HOLD_MS:
		state.lenses[slot] = {"site": site, "time": host_now_ms, "held_ms": held, "aligned": true}
		reply.held_ms = held
		return reply
	var next := mask | (1 << site)
	state.mask = next
	cancel(state, slot)
	# If two players aimed at the same subject, discard the losing duplicate
	# while letting a partner at the other viewpoint finish independently.
	for other in 2:
		if int(state.lenses[other].get("site", -1)) == site:
			cancel(state, other)
	reply.recorded = true
	reply.held_ms = HOLD_MS
	reply.mask = next
	reply.tokens = REWARD_TOKENS if next == ALL_SHOTS else 0
	return reply

static func _valid_site(site: int) -> bool:
	return site >= 0 and site < SITE_COUNT

static func _terrain_clear(eye: Vector3, subject: Vector3) -> bool:
	for i in range(1, 13):
		var probe := eye.lerp(subject, float(i) / 14.0)
		if Map.ground_y(Vector2(probe.x, probe.z)) + 0.055 >= probe.y:
			return false
	return true
