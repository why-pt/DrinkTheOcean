extends RefCounted
## Compact irreversible stage/revision: 0 raw, 1 cleared, 2/3/4 built.
## The designated rect is the only area the player can develop.

const RAW := 0
const CLEARED := 1
const NONE := 0
const COTTAGE := 1
const CAFE := 2
const RESTAURANT := 3
const MAX_STAGE := 4
const PLOT_COUNT := 3
const SIZE := Vector2(7.2, 6.0)
const TOUCH_RADIUS := 1.65
const CLEAR_COST := 8
const MAX_ARRIVAL_BONUS := 48
const CENTERS := [Vector2(-25.0, 40.0), Vector2(9.5, 53.8), Vector2(26.4, 49.5)]
const STATIONS := [Vector2(-25.0, 43.95), Vector2(9.5, 49.85), Vector2(26.4, 45.55)]
const FRONT_YAWS := [0.0, PI, PI]
const NAMES := ["Западная терраса", "Зелёная низина", "Восточный склон"]
const SURVEY_IDS := [0, 1, 2]
const PRICES := [0, 26, 45, 72]
const VISIT_BONUS := [0, 0, 8, 16]
const BUILDING_NAMES := ["", "Домик", "Кафе", "Ресторан"]
const BENEFITS := ["", "Жилой дом на материке", "+8% к притоку покупателей", "+16% к притоку покупателей"]
const Activities = preload("res://economy/isle_activities.gd")
const BuildingArt = preload("res://gameplay/plot_building_art.gd")

static func initial() -> Array:
	return [RAW, RAW, RAW]

static func valid_state(value: Variant, trade: bool) -> bool:
	if not value is Array or value.size() != PLOT_COUNT:
		return false
	for stage in value:
		if not stage is int or stage < RAW or stage > MAX_STAGE or (not trade and stage != RAW):
			return false
	return true

static func normalize(value: Variant, trade: bool) -> Array:
	return value.duplicate() if valid_state(value, trade) else initial()

static func valid_id(plot_id: int) -> bool:
	return plot_id >= 0 and plot_id < PLOT_COUNT

static func valid_building(kind: int) -> bool:
	return kind >= COTTAGE and kind <= RESTAURANT

static func building_for(stage: int) -> int:
	return stage - 1 if stage >= 2 and stage <= MAX_STAGE else NONE

static func surveyed(plot_id: int, survey_mask: int) -> bool:
	return valid_id(plot_id) and (survey_mask & (1 << int(SURVEY_IDS[plot_id]))) != 0

static func survey_point(plot_id: int) -> Vector2:
	if not valid_id(plot_id):
		return Vector2.INF
	return Activities.SURVEYS[SURVEY_IDS[plot_id]]

static func near(at: Vector2) -> int:
	if not at.is_finite():
		return -1
	for id in PLOT_COUNT:
		if at.distance_squared_to(STATIONS[id]) <= TOUCH_RADIUS * TOUCH_RADIUS:
			return id
	return -1

static func footprint(plot_id: int) -> Rect2:
	return Rect2(CENTERS[plot_id] - SIZE * 0.5, SIZE) if valid_id(plot_id) else Rect2()

static func in_reserved_footprint(at: Vector2, margin := 0.0) -> bool:
	if not at.is_finite():
		return false
	for id in PLOT_COUNT:
		if footprint(id).grow(maxf(0.0, margin)).has_point(at):
			return true
	return false

static func arrival_bonus_percent(stages: Array) -> int:
	var total := 0
	for stage in stages:
		total += int(VISIT_BONUS[building_for(int(stage))])
	return mini(total, MAX_ARRIVAL_BONUS)

static func cottage_count(stages: Array) -> int:
	return stages.count(COTTAGE + 1)

static func action_cost(kind: int) -> int:
	if kind == NONE:
		return CLEAR_COST
	return int(PRICES[kind]) if valid_building(kind) else 0

static func action_issue(stage: int, has_survey: bool, wallet: int, kind: int) -> String:
	if not has_survey:
		return "Сначала обследуйте район у геодезического знака."
	if building_for(stage) != NONE:
		return "Этот участок уже застроен."
	if kind == NONE and stage != RAW:
		return "Участок уже расчищен."
	if kind != NONE and not valid_building(kind):
		return "Неизвестный тип постройки."
	if kind != NONE and stage != CLEARED:
		return "Сначала расчистите участок."
	var shortfall := action_cost(kind) - wallet
	if shortfall > 0:
		return "Не хватает жетонов: %d." % shortfall
	return ""

static func quote(plot_id: int, stage: int, survey_mask: int, wallet: int) -> Dictionary:
	if not valid_id(plot_id):
		return {}
	var has_survey := surveyed(plot_id, survey_mask)
	var building := building_for(stage)
	var options := []
	for kind in range(COTTAGE, RESTAURANT + 1):
		var why := action_issue(stage, has_survey, wallet, kind)
		options.append({"kind": kind, "name": BUILDING_NAMES[kind], "cost": PRICES[kind],
			"benefit": BENEFITS[kind], "available": why.is_empty(), "reason": why})
	var clear_reason := action_issue(stage, has_survey, wallet, NONE)
	var status := clear_reason if stage == RAW else "Участок готов к стройке."
	if building != NONE:
		status = "Построено: %s." % BUILDING_NAMES[building]
	elif not has_survey:
		status = "Сначала обследуйте район: %s." % Activities.DISTRICT_NAMES[SURVEY_IDS[plot_id]]
	elif stage == RAW and status.is_empty():
		status = "Участок обследован. Можно расчистить."
	return {"id": plot_id, "name": NAMES[plot_id], "revision": stage, "surveyed": has_survey,
		"cleared": stage >= CLEARED, "building": building, "wallet": wallet, "clear_cost": CLEAR_COST,
		"clear_available": clear_reason.is_empty(), "clear_reason": clear_reason, "options": options, "status": status,
		"station": STATIONS[plot_id], "survey_at": survey_point(plot_id)}

static func building_shapes(plot_id: int, kind: int) -> Array:
	if not valid_id(plot_id) or not valid_building(kind):
		return []
	var result := []
	var yaw := float(FRONT_YAWS[plot_id])
	for shape in BuildingArt.collision_descriptors(kind):
		result.append({"center": CENTERS[plot_id] + Vector2(shape.center).rotated(-yaw),
			"half": shape.half, "yaw": yaw, "bottom": shape.bottom, "top": shape.top})
	return result

static func movement_shapes(stages: Array) -> Array:
	var result := []
	for i in mini(stages.size(), PLOT_COUNT):
		result.append_array(building_shapes(i, building_for(int(stages[i]))))
	return result

static func blocks_new_build(plot_id: int, kind: int, player_pos: Vector2) -> bool:
	if not player_pos.is_finite():
		return false
	for shape in building_shapes(plot_id, kind):
		var local := (player_pos - Vector2(shape.center)).rotated(float(shape.yaw)).abs()
		var half := Vector2(shape.half) + Vector2.ONE * 0.34
		if local.x <= half.x and local.y <= half.y:
			return true
	return false
