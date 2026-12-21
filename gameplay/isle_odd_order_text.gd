extends RefCounted
## Pure, local HUD projection. Never changes the authoritative order state.
const Orders := preload("res://economy/odd_orders.gd")
const Navigation := preload("res://economy/isle_activities.gd")

static func present(at: Vector2, facing: Vector2, carried_ml: int, bulk_ml: int, express_done: bool, remaining_ms: int, unlocked: bool) -> Dictionary:
	var actions := PackedStringArray()
	var notes := PackedStringArray()
	var active := ""
	if not at.is_finite():
		return {"actions": actions, "hint": "", "active": active}
	var at_board := at.distance_squared_to(Orders.BOARD_AT) <= Orders.BOARD_RADIUS * Orders.BOARD_RADIUS
	var at_drop := at.distance_squared_to(Orders.DELIVERY_AT) <= Orders.DELIVERY_RADIUS * Orders.DELIVERY_RADIUS
	if not unlocked:
		return {"actions": actions, "hint": "Чудаковатые заказы: сначала купите ведро." if at_board else "", "active": active}
	if at_board:
		var outstanding := Orders.bulk_remaining_ml(bulk_ml)
		var total := Orders.format_litres(Orders.BULK_TARGET_ML)
		if outstanding == 0:
			notes.append("«%s»: готово" % Orders.BULK_TITLE)
		else:
			var delivered := Orders.format_litres(Orders.BULK_TARGET_ML - outstanding)
			notes.append("«%s»: %s из %s" % [Orders.BULK_TITLE, delivered, total])
			if carried_ml > 0:
				actions.append("J · Сдать %s на чай" % Orders.format_litres(mini(outstanding, carried_ml)))
			else:
				notes.append("Для чая нужна вода в руках")
		if express_done:
			notes.append("«%s»: доставлено" % Orders.TIMED_TITLE)
		elif remaining_ms <= 0:
			actions.append("K · Взять заказ «%s»" % Orders.TIMED_TITLE)
			notes.append("Уха: %s за %s" % [Orders.format_litres(Orders.TIMED_TARGET_ML), Orders.format_time(Orders.TIMED_LIMIT_MS)])
			if carried_ml < Orders.TIMED_TARGET_ML:
				notes.append("Перед стартом лучше набрать 3 л")
	if remaining_ms > 0 and not express_done:
		var direction := "У цели" if at_drop else Navigation.direction_hint(at, Orders.DELIVERY_AT, facing)
		active = "«%s» · %s · %s" % [Orders.TIMED_TITLE, Orders.format_time(remaining_ms), direction]
		if carried_ml < Orders.TIMED_TARGET_ML:
			var deficit := Orders.format_litres(Orders.TIMED_TARGET_ML - maxi(0,carried_ml))
			if at_drop:
				notes.append("Для сдачи не хватает %s" % deficit)
			else:
				active += " · нужно ещё %s" % deficit
		elif at_drop:
			actions.append("K · Сдать %s на уху" % Orders.format_litres(Orders.TIMED_TARGET_ML))
	return {"actions": actions, "hint": " · ".join(notes), "active": active}
