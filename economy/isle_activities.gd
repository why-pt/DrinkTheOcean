extends RefCounted

# Island-local X/Z coordinates; visual guides and host checks share these sites.
const SURVEYS: Array[Vector2] = [Vector2(-32,48), Vector2(0,49), Vector2(36,46), Vector2(-8,100)]
const DISTRICT_NAMES := ["Ветровой кряж", "Зелёная низина", "Дальняя бухта", "Северный мыс"]
const COURIER_ORIGIN := Vector2(-1.65,2.55)
const COURIER_SURVEY_INDICES := [0,2,3]
const COURIER_SECONDS := [48,56,85]
const COURIER_REWARDS := [8,10,14]
const SURVEY_TOKEN := 2
const SURVEY_SET_BONUS := 8
const TOUCH_RADIUS := 1.35
const ALL_SURVEYS_MASK := 15

static func survey_index_near(xz: Vector2) -> int:
	if not xz.is_finite():
		return -1
	for i in SURVEYS.size():
		if xz.distance_squared_to(SURVEYS[i]) <= TOUCH_RADIUS * TOUCH_RADIUS:
			return i
	return -1

static func survey_count(mask: int) -> int:
	var found := 0
	for i in SURVEYS.size():
		if (mask & (1 << i)) != 0:
			found += 1
	return found

static func courier_destination(task: int) -> Vector2:
	if task < 0 or task >= COURIER_SURVEY_INDICES.size():
		return Vector2.INF
	return SURVEYS[COURIER_SURVEY_INDICES[task]]

# If the caller knows the camera's forward direction projected on X/Z, the
# arrow is relative to the player. Otherwise show unambiguous map coordinates.
static func direction_hint(from_xz: Vector2, to_xz: Vector2, facing_xz := Vector2.ZERO) -> String:
	if not from_xz.is_finite() or not to_xz.is_finite():
		return ""
	var delta := to_xz - from_xz
	var distance := delta.length()
	if distance <= TOUCH_RADIUS:
		return "У цели"
	if facing_xz.is_finite() and facing_xz.length_squared() > 0.0001:
		var forward := facing_xz.normalized()
		var right := Vector2(-forward.y, forward.x)
		var heading := rad_to_deg(atan2(delta.dot(right), delta.dot(forward)))
		var arrow_index := posmod(roundi(heading / 45.0), 8)
		var arrows := ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"]
		return "%s %d м" % [arrows[arrow_index], roundi(distance)]
	return "%d м · X %d / Z %d" % [roundi(distance), roundi(to_xz.x), roundi(to_xz.y)]
