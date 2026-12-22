extends RefCounted
## An optional card for the first bucket, derived from the CURRENT local vessel,
## common till and wallet. No stage counter, saved flag, RPC, reward or input.
const Session = preload("res://network/session.gd")
const Rules = preload("res://economy/trade_rules.gd")
const Balance = preload("res://economy/balance.gd")
const Shore = preload("res://gameplay/shore_intake_geometry.gd")
const ARROWS := ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"]
var _last_surface := INF
var _edge := Vector2.INF

func _water_edge(surface: float) -> Vector2:
	# Shore geometry already answers whether E works. Cache only the cosmetic
	# walking destination: a few millimetres of tide are not a new signpost.
	if not is_finite(_last_surface) or absf(surface - _last_surface) >= .005:
		_last_surface = surface
		_edge = Shore.edge_at_x(Shore.CENTER_X, surface)
	return _edge

static func _bearing(at: Vector2, dest: Vector2, facing: Vector2) -> String:
	var v := dest - at
	var d := v.length()
	if d <= .025:
		return ""
	var right := Vector2(-facing.y, facing.x)
	var sector := posmod(roundi(atan2(v.dot(right), v.dot(facing)) / (PI / 4.0)), 8)
	return "%s %s" % [ARROWS[sector], "<1 м" if d < 1.0 else "%d м" % roundi(d)]

func _card(kind: String, title: String, way: String, here: String, at: Vector2, dest: Vector2, facing: Vector2, usable: bool) -> Dictionary:
	var line := here if usable else way
	if not usable:
		var arrow := _bearing(at, dest, facing)
		if not arrow.is_empty():
			line += " · " + arrow
	return {"stage": kind, "title": title, "line": line}

func guide(s: Session, slot: int, at: Vector2, facing: Vector2, wet: bool, sell: bool, pour: bool, till_full: bool) -> Dictionary:
	if not s.trade_mode or not s.trade_intro_enabled or s.trade_tool_tier(slot) != 0:
		return {}
	var orders: int = Rules.INTRO_ROSTER.size()
	var title := "ПРОДАЙ ОКЕАН · %d/%d" % [mini(s.served_count, orders), orders]
	var cost := int(Rules.TOOL_PRICES[0])
	var subunits := cost * Rules.SUBUNITS_PER_TOKEN
	var till: int = s.register_tokens
	var wallet: int = s.tokens
	var near_till := at.distance_to(Balance.TRADE_REGISTER) <= Balance.TRADE_INTERACT_RADIUS
	var can_buy := s.tank_level >= int(Rules.TOOL_REQUIRED_TANK[0])
	if can_buy and wallet >= subunits:
		return _card("workshop", title, "В мастерскую за ведром", "E: мастерская · ведро за %d жет." % cost, at, Balance.TRADE_SHOP, facing, at.distance_to(Balance.TRADE_SHOP) <= Balance.TRADE_INTERACT_RADIUS)
	# Subtract instead of adding independent balances near their upper limits.
	if till > 0 and (till_full or (can_buy and till >= subunits - wallet)):
		return _card("collect", title, "За выручкой к кассе", "F: забрать выручку", at, Balance.TRADE_REGISTER, facing, near_till)
	if sell:
		return _card("sale", title, "Продать воду у кассы", "E: продать воду", at, Balance.TRADE_REGISTER, facing, near_till)
	var compass:=s.trade_holding_compass(slot)
	if pour or (compass and int(s.cargo[slot])>0 and s.tank_units<s.tank_capacity()):
		return _card("tank", title, "Отнесите воду в бак", "1–5: возьмите сосуд у бака" if compass else "E: перелить в бак", at, Balance.TRADE_TANK, facing, at.distance_to(Balance.TRADE_TANK) <= Balance.TRADE_INTERACT_RADIUS)
	if s.trade_queue_visible > 0 and not s.trade_head_ready() and s.tank_units >= s.trade_quote_ml():
		return _card("wait", title, "К кассе с заказом", "Покупатель подходит к кассе", at, Balance.TRADE_REGISTER, facing, near_till)
	if not s.trade_vessel_can_fill(slot):
		return {}
	var edge := _water_edge(s.trade_sea_surface_y())
	if not edge.is_finite():
		return {"stage": "water", "title": title, "line": "Западный спуск: дождитесь воды"}
	var at_edge:=wet or (compass and bool(s.trade_intake_probe(at,slot).ok))
	if not at_edge and not Balance.TradeBase.in_start_base(at) and not Shore.on_approach(at):
		return {"stage":"water","title":title,"line":"Подойдите к воде на любом берегу · 0: компас"}
	return _card("water", title, "К воде по западному спуску", "1–5: возьмите сосуд у воды" if compass else "E: зачерпнуть из океана", at, edge, facing, at_edge)
