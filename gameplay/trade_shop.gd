extends Control
## Bridges the decorative Workshop V2 to live, authoritative Session state.

signal opened
signal closed

const Balance = preload("res://economy/balance.gd")
const TradeRules = preload("res://economy/trade_rules.gd")
const Growth = preload("res://economy/market_growth.gd")
const Tourism = preload("res://economy/island_tourism.gd")
const Resort = preload("res://economy/isle_infrastructure.gd")
const Attractions = preload("res://economy/isle_attractions.gd")
const Ferry = preload("res://economy/isle_resident_ferry.gd")
const Spicy = preload("res://economy/isle_spicy_food.gd")
const ATTRACTION_LOCATION := {"statue":"У тропы на центральный холм.", "tower":"У северной тропы, перед Зелёной низиной.", "fountain":"На берегу Восточной бухты."}
const ScoopGear = preload("res://economy/isle_scoop_gear.gd")
const RESORT_NAMES := {"port":"Порт", "beach":"Пляж", "cabins":"Домики", "roads":"Дороги", "power":"Электросеть", "services":"Сервисы"}
const Workshop = preload("res://gameplay/workshop_v2.gd")
const TOKEN_PARTS := TradeRules.SUBUNITS_PER_TOKEN
const LOCK_REASON := "Сначала купите ведро"

var _session: Node
var _panel: Workshop

func setup(session: Node) -> void:
	if _session != null:
		return
	_session = session
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var backdrop := ColorRect.new()
	backdrop.color = Color("#071a22bb")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	_panel = Workshop.new()
	add_child(_panel)
	_panel.close_requested.connect(hide_shop)
	_panel.purchase_requested.connect(_purchase)
	_panel.assign_hand_requested.connect(_assign_hand)
	_panel.tab_changed.connect(_resize_panel)
	_session.connect("changed", _refresh)
	resized.connect(_resize_panel)
	_resize_panel()
	hide()

func show_shop() -> void:
	if visible or not _session_available():
		return
	if _panel.is_laptop_tab():
		_panel.open_workshop()
	_open_panel()

func open_laptop() -> void:
	if not _session_available():
		return
	_panel.open_laptop()
	_open_panel()

func _open_panel() -> void:
	_refresh()
	if not visible:
		show()
		opened.emit()
	_panel.focus_first_action()
	# Hidden tabs and purchase cards can settle their minimum size only in idle.
	# Refit on first open with the current viewport, not the pre-layout minimum.
	_refit_open_panel.call_deferred()

func _refit_open_panel() -> void:
	if not is_inside_tree() or not is_visible_in_tree() or not is_instance_valid(_panel) or not _panel.is_inside_tree():
		return
	_resize_panel()

func hide_shop() -> void:
	if visible:
		var focus_owner := get_viewport().gui_get_focus_owner()
		if focus_owner != null and is_ancestor_of(focus_owner):
			focus_owner.release_focus()
		hide()
		closed.emit()

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		hide_shop()

func _resize_panel() -> void:
	if _panel == null:
		return
	var target_width := minf(820.0, maxf(315.0, size.x - 36.0))
	var maximum_height := 583.0 if _panel.is_growth_tab() else (515.0 if _panel.is_laptop_tab() else (510.0 if target_width >= 665.0 else 555.0))
	_panel.size = Vector2(target_width, minf(maximum_height, maxf(300.0, size.y - 36.0)))
	_panel.position = (size - _panel.size) * 0.5
	_panel.reveal_focused_action_after_layout()

func _session_available() -> bool:
	return is_instance_valid(_session) and _session.peer != null and not _session.positions.is_empty()

func _purchase(item_id: String, expected_level: int) -> void:
	if visible and _session_available():
		_session.purchase_local(item_id, expected_level)

func _assign_hand(index:int,item:int)->void:
	if visible and _session_available() and not _panel.is_laptop_tab() and _session.has_method("hand_assign_local"):
		_session.hand_assign_local(index,item)

func _refresh() -> void:
	if not _session_available():
		hide_shop()
		return
	var tokens: int = _session.tokens
	var player: int = _session.slot(multiplayer.get_unique_id())
	var lock := "" if _session.trade_tool_tier(0) > 0 or _session.trade_tool_tier(1) > 0 else LOCK_REASON
	var tank_level: int = _session.tank_level
	var tank_now: int = _session.tank_capacity()
	var register_level: int = _session.register_level
	var register_now: int = _session.trade_till_capacity()
	var tank_offer := _max_offer(_litres(tank_now) + " л")
	if tank_level >= 0 and tank_level + 1 < TradeRules.TANK_CAPACITIES_ML.size() and tank_level < Balance.TRADE_TANK_PRICES.size():
		var tank_next: int = TradeRules.TANK_CAPACITIES_ML[tank_level + 1]
		tank_offer = _offer("%s → %s л" % [_litres(tank_now), _litres(tank_next)], Balance.TRADE_TANK_PRICES[tank_level], tokens, lock, tank_level)
	var register_offer := _max_offer(_tokens(register_now) + " жет.")
	if register_level >= 0 and register_level + 1 < TradeRules.TILL_CAPACITIES.size() and register_level < TradeRules.TILL_PRICES.size():
		var till_next: int = TradeRules.TILL_CAPACITIES[register_level + 1] * TOKEN_PARTS
		register_offer = _offer("%s → %s жет." % [_tokens(register_now), _tokens(till_next)], TradeRules.TILL_PRICES[register_level], tokens, lock, register_level)
	_mark_level(tank_offer, tank_level + 1, TradeRules.TANK_CAPACITIES_ML.size())
	_mark_level(register_offer, register_level + 1, TradeRules.TILL_CAPACITIES.size())
	var gear_offer := _gear_offer(player, tank_level, tokens)
	var cards := _growth_offers(tokens)
	if "wardrobe" in _session:
		cards.merge(preload("res://resort_wear/wardrobe.gd").cards(_session.wardrobe,player,tokens,TOKEN_PARTS,_session.wardrobe_supported))
	cards["bucket"] = gear_offer
	cards["tank"] = tank_offer
	cards["register"] = register_offer
	var tourism_state := Tourism.normalize(_session.tourism)
	var capacity := Tourism.capacities(tourism_state)
	for kind: String in Tourism.KEYS:
		cards["tourism_" + kind] = _tourism_offer(tourism_state, capacity, kind, tokens, lock)
	var resort_state := Resort.normalize(_session.resort)
	var resort_credits: int = _session.resort_credits
	for kind: String in Resort.KEYS:
		cards["resort_" + kind] = _resort_offer(tourism_state, resort_state, kind, resort_credits, lock)
	var scoop_mask: int = _session.scoop_masks[player]
	var scoop_eq: int = _session.scoop_equipped[player]
	var scoop_tier: int = _session.trade_tool_tier(player)
	var scoop_cargo: int = _session.cargo[player]
	if _session.has_method("hand_slots") and _session.has_method("hand_item_owned"):
		var owned:Array=[]
		for id:int in [1,2,3,4]:
			if _session.hand_item_owned(player,id):owned.append(id)
		_panel.set_hand_rack(_session.hand_slots(player),owned,scoop_tier,scoop_cargo>0)
	for gear in [ScoopGear.BASE, ScoopGear.LADLE, ScoopGear.HOSE, ScoopGear.WATER_BAG]:
		cards["scoop_%d" % gear] = _scoop_offer(gear, scoop_tier, scoop_mask, scoop_eq, scoop_cargo, tokens)
	var attraction_state := Attractions.normalize(_session.attractions)
	var resident_count: int = _session.residents.size()
	var resident_capacity: int = _session.resident_capacity()
	var ship_level: int = _session.resident_ship_level
	var voyage_ms: int = _session.resident_voyage_ms
	cards["resident_ship"] = _ferry_offer(tourism_state, ship_level, resort_credits, lock)
	var spicy_rank: int = _session.spicy_stall_level
	var weather: int = _session.thirst_weather
	cards["spicy_stall"] = _spicy_offer(tourism_state, spicy_rank, resort_credits, lock)
	for kind: String in Attractions.KEYS:
		cards["attraction_" + kind] = _attraction_offer(tourism_state, resort_state, attraction_state, kind, resort_credits, lock)
	_panel.set_state({
		"balance_text": _tokens(tokens) + " жет.", "cards": cards,
		"laptop_status": _laptop_status(),
		"tourism_summary": "Мест на острове: %d  ·  Приток покупателей: +%d%%" % [
			capacity["arrivals"], Tourism.bonus_percent(tourism_state)],
		"tourism_limit": _tourism_limit(tourism_state, capacity),
		"resort_summary": "Фонд курорта: %d кр." % resort_credits,
		"resort_hint": _resort_hint(tourism_state, resort_state, resort_credits),
		"scoop_summary": "Ваш комплект: %s. Купленные насадки можно сменить в мастерской, когда ёмкость пуста." % ScoopGear.NAMES[scoop_eq],
		"attraction_summary": "Постоянные жители: %d / %d мест  ·  Фонд курорта: %d кр." % [resident_count, resident_capacity, resort_credits],
		"attraction_hint": _resident_hint(resident_count, resident_capacity, attraction_state, tourism_state, ship_level, voyage_ms),
		"weather_text": _weather_summary(weather, spicy_rank)
	})

func _resident_hint(count: int, beds: int, state: Dictionary, tourism: Dictionary, ship_level: int, voyage_ms: int) -> String:
	var arrival := Attractions.arrival_bonus_percent(state)
	var growth := "Достопримечательности: +%d п. п. к притоку покупателей." % arrival
	if int(tourism.get("port", 0)) < Ferry.MIN_PORT_RANK:
		return "Парому нужен порт ур. %d. " % Ferry.MIN_PORT_RANK + growth
	if beds == 0:
		return "Для заселения нужны домики ур. %d. " % Ferry.MIN_CABIN_RANK + growth
	if count >= beds:
		if beds >= Ferry.MAX_RESIDENTS:
			return "На острове достигнут предел заселения. " + growth
		return "Все места заняты. Улучшите домики, чтобы рейсы возобновились. " + growth
	var passengers := Ferry.arrival_count(count, tourism, ship_level)
	var status := "Новый рейс: %d с · до %d новых жителей." % [ceili(voyage_ms / 1000.0), passengers]
	if voyage_ms <= 0:
		status = "Готовится рейс: до %d новых жителей." % passengers
	return status + " " + growth

func _ferry_offer(tourism: Dictionary, raw_level: int, credits: int, gear_lock: String) -> Dictionary:
	var rank := Ferry.normalize_level(raw_level)
	var price := Ferry.price(rank)
	var seats := Ferry.seats(rank, tourism)
	var nominal: int = Ferry.SEAT_COUNTS[rank]
	var seconds := ceili(Ferry.voyage_ms(rank, tourism) / 1000.0)
	var gain := "Мест в рейсе: %d · %d с" % [seats, seconds]
	var description := "%s. Автоматические рейсы. Вместимость судна: %d." % [Ferry.NAMES[rank], nominal]
	if seats < nominal:
		description += " Сейчас пассажиров ограничивает порт."
	var offer: Dictionary
	if price < 0:
		offer = _max_offer(gain)
	else:
		var next_seats := Ferry.seats(rank + 1, tourism)
		var next_nominal: int = Ferry.SEAT_COUNTS[rank + 1]
		var next_seconds := ceili(Ferry.voyage_ms(rank + 1, tourism) / 1000.0)
		var lock := gear_lock
		if lock.is_empty() and not Ferry.can_upgrade(tourism, rank):
			lock = "Нужен порт ур. %d" % Ferry.required_port(rank)
		var button_state := "available"
		var reason := lock
		if not lock.is_empty():
			button_state = "locked"
		elif credits < price:
			button_state = "insufficient"
			reason = "Цена: %d кр. · Не хватает %d кр." % [price, price - credits]
		offer = {"gain": gain, "price_text": "%d кр." % price, "reason": reason, "button_state": button_state, "level": rank}
		if button_state == "insufficient":
			offer["button_text"] = "Не хватает кредитов"
		description += " Далее: %s (%d мест, %d с при нынешнем порте)." % [Ferry.NAMES[rank + 1].to_lower(), next_nominal, next_seconds]
		if next_seats < next_nominal and int(tourism.get("port", 0)) >= Ferry.MIN_PORT_RANK:
			description += " Порт пропустит %d." % next_seats
	_mark_level(offer, rank, Ferry.MAX_RANK)
	if rank == 0:
		offer["level_text"] = "Ур. 0/%d → 1" % Ferry.MAX_RANK
	offer["description"] = description
	return offer

func _weather_summary(raw_weather: int, rank: int) -> String:
	var weather := Spicy.normalize_weather(raw_weather)
	return "Погода: %s · погода +%d%%, острое +%d%% к притоку покупателей." % [
		Spicy.WEATHER_NAMES[weather], Spicy.weather_bonus_percent(weather), Spicy.food_bonus_percent(rank)]

func _spicy_offer(tourism: Dictionary, raw_rank: int, credits: int, gear_lock: String) -> Dictionary:
	var rank := Spicy.normalize_level(raw_rank)
	var price := Spicy.price(rank)
	var gain := Spicy.food_bonus_percent(rank)
	var offer: Dictionary
	if price < 0:
		offer = _max_offer("Приток: +%d%%" % gain)
	else:
		var lock := gear_lock
		if lock.is_empty() and not Spicy.can_upgrade(tourism, rank):
			lock = "Нужен пляж ур. %d" % Spicy.required_beach(rank)
		var button_state := "available"
		var reason := lock
		if not lock.is_empty():
			button_state = "locked"
		elif credits < price:
			button_state = "insufficient"
			reason = "Цена: %d кр. · Не хватает %d кр." % [price, price - credits]
		offer = {
			"gain": "Приток: +%d%% → +%d%%" % [gain, Spicy.food_bonus_percent(rank + 1)],
			"price_text": "%d кр." % price, "reason": reason, "button_state": button_state, "level": rank
		}
		if button_state == "insufficient":
			offer["button_text"] = "Не хватает кредитов"
	_mark_level(offer, rank, Spicy.MAX_RANK)
	if rank == 0:
		offer["level_text"] = "Ур. 0/%d → 1" % Spicy.MAX_RANK
	var description := "На пляже: после острой еды гости чаще приходят за водой."
	if price >= 0:
		description += " Далее: «%s»." % Spicy.NAMES[rank + 1]
	offer["description"] = description
	return offer

func _attraction_offer(tourism: Dictionary, resort: Dictionary, state: Dictionary, kind: String, credits: int, gear_lock: String) -> Dictionary:
	var rank: int = state[kind]
	var price := Attractions.price(kind, rank)
	var offer: Dictionary
	var step: int = Attractions.ARRIVAL_BONUS_PER_RANK
	var bonus := rank * step
	if price < 0:
		offer = _max_offer("Приток: +%d п. п." % bonus)
	else:
		var required := Attractions.requirements(kind, rank)
		var limits := PackedStringArray()
		for domain in ["tourism", "infra"]:
			var current := tourism if domain == "tourism" else resort
			var levels: Dictionary = required.get(domain, {})
			for key: String in levels:
				if int(current.get(key, 0)) < int(levels[key]):
					limits.append("%s ур. %d" % [RESORT_NAMES[key], levels[key]])
		var button_state := "available"
		var reason := gear_lock
		if reason.is_empty() and not limits.is_empty():
			reason = "Нужно: " + ", ".join(limits)
		if not reason.is_empty():
			button_state = "locked"
		elif credits < price:
			button_state = "insufficient"
			reason = "Цена: %d кр. · Не хватает %d кр." % [price, price - credits]
		offer = {
			"gain": "Приток: +%d → +%d п. п." % [bonus, bonus + step],
			"price_text": "%d кр." % price, "reason": reason,
			"button_state": button_state, "level": rank
		}
		if button_state == "insufficient":
			offer["button_text"] = "Не хватает кредитов"
	_mark_level(offer, rank, Attractions.MAX_RANK)
	if rank == 0:
		offer["level_text"] = "Ур. 0/%d → 1" % Attractions.MAX_RANK
	offer["title"] = Attractions.NAMES[kind]
	offer["description"] = ATTRACTION_LOCATION[kind]
	return offer

func _scoop_offer(id: int, tier: int, mask: int, equipped: int, cargo_ml: int, tokens: int) -> Dictionary:
	var required := ScoopGear.required_tier(id)
	var display_tier := maxi(tier, required)
	var reach := ScoopGear.reach(id, Balance.TRADE_INTERACT_RADIUS)
	var refill := "долив есть" if ScoopGear.permits_refill(display_tier, id) else "без долива"
	var litres := _litres(ScoopGear.capacity_for_tier(display_tier, id))
	var reach_text := _fixed(roundi(reach * 100.0), 100, 2)
	var gain := "%s л · %s м · %s" % [litres, reach_text, refill]
	var status := "%s · %s" % ["Есть в комплекте" if ScoopGear.owns(mask, id) else "Не куплено", "при открытии" if tier < required else "при вашем снаряжении"]
	var result: Dictionary
	if equipped == id:
		result = {"gain":gain, "button_state":"bought", "button_text":"Используется"}
		status = "Текущий комплект"
	elif ScoopGear.owns(mask, id):
		var reason := "Слейте воду перед сменой насадки." if cargo_ml > 0 else ""
		if tier < required:
			reason = "Нужно снаряжение: «%s»" % TradeRules.TOOL_NAMES[required]
		result = {
			"gain": gain, "reason": reason, "button_state":"available" if reason.is_empty() else "locked",
			"button_text":"Оснастить" if reason.is_empty() else "Нельзя оснастить",
			"item_id":"scoop_equip_%d" % id, "level":equipped,
		}
	else:
		var lock := "Нужно снаряжение: «%s»" % TradeRules.TOOL_NAMES[required] if tier < required else ""
		result = _offer(gain, ScoopGear.price(id), tokens, lock, equipped)
		result["item_id"] = "scoop_buy_%d" % id
		if not lock.is_empty():
			result["locked_price"] = "Цена: " + str(result["price_text"])
	result["title"] = ScoopGear.NAMES[id]
	result["description"] = ScoopGear.DETAILS[id]
	result["level_text"] = status
	return result

func _resort_hint(tourism: Dictionary, state: Dictionary, credits: int) -> String:
	if not Resort.is_open(tourism):
		return "Чтобы открыть курорт, постройте порт, пляж и домики хотя бы до 1-го уровня. Затем оплаченные заказы пополняют отдельный фонд."
	var ordinary := Resort.credits_per_sale(tourism, state)
	var clean := Resort.credits_per_sale(tourism, state, true)
	var summary := "Оплаченный заказ: +%d кр." % ordinary
	if clean > ordinary:
		summary += " Чистая вода: +%d кр." % clean
	if credits == 0:
		summary += " Продайте воду, чтобы пополнить фонд."
	return summary

func _resort_offer(tourism: Dictionary, state: Dictionary, kind: String, credits: int, gear_lock: String) -> Dictionary:
	var rank: int = state[kind]
	var price := Resort.price(kind, rank)
	var offer: Dictionary
	if price < 0:
		offer = _max_offer(_resort_effect(tourism, state, kind))
	else:
		var next := state.duplicate()
		next[kind] = rank + 1
		var required := Resort.requirements(kind, rank)
		var limits := PackedStringArray()
		for domain in ["tourism", "infra"]:
			var current := tourism if domain == "tourism" else state
			var levels: Dictionary = required.get(domain, {})
			for key: String in levels:
				if int(current.get(key, 0)) < int(levels[key]):
					limits.append("%s ур. %d" % [RESORT_NAMES[key], levels[key]])
		var button_state := "available"
		var reason := ""
		if not gear_lock.is_empty():
			button_state = "locked"
			reason = gear_lock
		elif not limits.is_empty():
			button_state = "locked"
			reason = "Нужно: " + ", ".join(limits)
		elif credits < price:
			button_state = "insufficient"
			reason = "Цена: %d кр. · Не хватает %d кр." % [price, price - credits]
		offer = {
			"gain": _resort_effect(tourism, state, kind, next),
			"price_text": "%d кр." % price, "reason": reason,
			"button_state": button_state, "level": rank
		}
		if button_state == "insufficient":
			offer["button_text"] = "Не хватает кредитов"
	_mark_level(offer, rank, Resort.MAX_RANK)
	if rank == 0:
		offer["level_text"] = "Ур. 0/%d → 1" % Resort.MAX_RANK
	return offer

func _resort_effect(tourism: Dictionary, state: Dictionary, kind: String, next: Dictionary = {}) -> String:
	var future := state if next.is_empty() else next
	if kind == "roads":
		var now := Resort.arrival_bonus_percent(state)
		var after := Resort.arrival_bonus_percent(future)
		return "Приток: +%d%%" % now if next.is_empty() else "Приток: +%d%% → +%d%%" % [now, after]
	if kind == "power":
		var now := Resort.power_levy(tourism, state)
		var after := Resort.power_levy(tourism, future)
		return "За заказ: +%d кр." % now if now == after else "За заказ: +%d → +%d кр." % [now, after]
	var now := Resort.service_levy(state, true)
	var after := Resort.service_levy(future, true)
	return "За чистую воду: +%d кр." % now if now == after else "За чистую воду: +%d → +%d кр." % [now, after]

func _tourism_offer(state: Dictionary, capacity: Dictionary, kind: String, tokens: int, gear_lock := "") -> Dictionary:
	var rank: int = state[kind]
	var price := Tourism.price(kind, rank)
	var offer: Dictionary
	if price < 0:
		offer = _max_offer("Мест: %d" % int(capacity[kind]))
	else:
		var next := state.duplicate()
		next[kind] = rank + 1
		var required := Tourism.required_port(kind, rank)
		var lock := gear_lock
		if lock.is_empty() and int(state["port"]) < required:
			lock = "Нужен порт ур. %d" % required
		offer = _offer("Мест: %d → %d" % [capacity[kind], Tourism.capacities(next)[kind]], price, tokens, lock, rank)
	_mark_level(offer, rank, Tourism.MAX_RANK)
	if rank == 0:
		offer["level_text"] = "Старт · Ур. 0/%d → 1" % Tourism.MAX_RANK
	return offer

func _tourism_limit(state: Dictionary, capacity: Dictionary) -> String:
	if int(capacity["arrivals"]) == int(Tourism.PORT_CAPACITY[-1]):
		return "Остров достиг предельной вместимости."
	var names := PackedStringArray()
	var support: int = mini(capacity["beach"], capacity["cabins"])
	var available_on_land: int = Tourism.DAY_TRIP_ALLOWANCE + support
	var has_port_room: bool = int(capacity["port"]) > int(capacity["arrivals"])
	if not has_port_room and int(state["port"]) < Tourism.MAX_RANK:
		names.append("порт")
	if available_on_land <= int(capacity["port"]):
		if int(capacity["beach"]) == support:
			names.append("пляж")
		if int(capacity["cabins"]) == support:
			names.append("домики")
	return "Сейчас ограничивают приток: " + ", ".join(names) + "."

func _growth_offers(tokens: int) -> Dictionary:
	var market: Dictionary = _session.market
	var gear_lock := "" if _session.trade_tool_tier(0) > 0 or _session.trade_tool_tier(1) > 0 else LOCK_REASON
	var stall := clampi(int(market.get("stall", 0)), 0, Growth.STALL_PRICES.size())
	var ad := clampi(int(market.get("ad", 0)), 0, Growth.AD_PRICES.size())
	var filter := clampi(int(market.get("filter", 0)), 0, Growth.FILTER_PRICES.size())
	var route := int(market.get("route", -1))
	var built := int(market.get("built", 0))
	var pressure := int(market.get("pressure", 100))
	var complete := Growth.route_complete(route, built)
	var stall_offer := _max_offer(Growth.STALL_NAMES[stall])
	if stall < Growth.STALL_PRICES.size():
		stall_offer = _offer(Growth.STALL_NAMES[stall + 1], Growth.STALL_PRICES[stall], tokens, gear_lock, stall)
	var ad_offer := _max_offer("Приток %d%%" % Growth.AD_ARRIVAL_PERCENT[ad])
	ad_offer["description"] = Growth.AD_NAMES[ad]
	if ad < Growth.AD_PRICES.size():
		var stall_needed: int = Growth.AD_REQUIRED_STALL[ad]
		var ad_lock := gear_lock
		if ad_lock.is_empty() and stall < stall_needed:
			ad_lock = _stall_prerequisite(stall_needed)
		ad_offer = _offer("Приток %d → %d%%" % [Growth.AD_ARRIVAL_PERCENT[ad], Growth.AD_ARRIVAL_PERCENT[ad + 1]], Growth.AD_PRICES[ad], tokens, ad_lock, ad)
		ad_offer["description"] = Growth.AD_NAMES[ad + 1]
	var filter_offer := _max_offer(str(Growth.FILTER_NAMES[filter]))
	if filter < Growth.FILTER_PRICES.size():
		var required_stall: int = Growth.FILTER_REQUIRED_STALL[filter]
		var filter_lock := "Сначала проложите все 4 сегмента" if not complete else gear_lock
		if filter_lock.is_empty() and stall < required_stall:
			filter_lock = _stall_prerequisite(required_stall)
		filter_offer = _offer(str(Growth.FILTER_NAMES[filter + 1]), Growth.FILTER_PRICES[filter], tokens, filter_lock, filter)
		if complete:
			var before := Growth.pipe_rate_ml_per_second(route, filter, 100)
			var after := Growth.pipe_rate_ml_per_second(route, filter + 1, 100)
			filter_offer["description"] = "%s → %s л/с при 100%% напора" % [_litres(before), _litres(after)]
	_mark_level(stall_offer, stall + 1, Growth.STALL_NAMES.size())
	_mark_level(ad_offer, ad, Growth.AD_PRICES.size())
	_mark_level(filter_offer, filter, Growth.FILTER_PRICES.size())
	var pipe_offer := {
		"gain": "Выберите маршрут",
		"description": "Выбор бесплатный. Сегменты оплачиваются по одному: P у следующего стыка.",
		"button_state": "available",
		"button_text": "Прямой · %d жет." % Growth.route_total_price(0),
		"item_id": "route_short",
		"secondary": {"item_id": "route_coast", "button_text": "Береговой · %d жет." % Growth.route_total_price(1)}
	}
	if not gear_lock.is_empty() or stall == 0:
		pipe_offer["button_state"] = "locked"
		pipe_offer["reason"] = "Сначала улучшите лавку до навеса" if gear_lock.is_empty() else gear_lock
		pipe_offer.secondary["enabled"] = false
	elif Growth.valid_route(route):
		pipe_offer["gain"] = "%s · %d/%d сегм. · %d%%" % [Growth.ROUTE_NAMES[route], built, Growth.route_length(route), pressure]
		if complete:
			pipe_offer["description"] = "Маршрут готов. Подготовлено %s л; P у стыка помогает восстановить давление." % _litres(int(_session.market_pipe_ready_ml))
			pipe_offer["button_state"] = "max"
			pipe_offer["button_text"] = "Трубопровод готов"
			pipe_offer.erase("secondary")
		elif built > 0:
			pipe_offer["description"] = "P у следующего стыка: %d жет. Начатый маршрут менять нельзя." % Growth.next_segment_price(route,built)
			pipe_offer["button_state"] = "locked"
			pipe_offer["button_text"] = "Стройте у стыка"
			pipe_offer.erase("secondary")
		else:
			pipe_offer["description"] = "P у первого стыка: %d жет. До начала стройки маршрут можно сменить." % Growth.next_segment_price(route,built)
			pipe_offer["button_text"] = "Прямой выбран" if route == 0 else pipe_offer.button_text
			if route == 0:
				pipe_offer["button_state"] = "bought"
			else:
				pipe_offer.secondary.button_text = "Береговой выбран"
				pipe_offer.secondary["enabled"] = false
	ad_offer["item_id"] = "advertising"
	if str(ad_offer["button_state"]) == "available":
		ad_offer["button_text"] = "Запустить · " + str(ad_offer["price_text"])
	var ad_pointer := {
		"gain": "Приток %d%%" % Growth.AD_ARRIVAL_PERCENT[ad],
		"level_text": "Ур. %d/%d" % [ad, Growth.MAX_AD_LEVEL],
		"description": "Запускайте кампании на ноутбуке в мастерской.",
		"button_state": "locked", "button_text": "Ноутбук · L"
	}
	return {"stall": stall_offer, "advertising": ad_pointer, "laptop_advertising": ad_offer,
		"filter": filter_offer, "route": pipe_offer}

func _laptop_status() -> String:
	var level := clampi(int(_session.market.get("ad", 0)), 0, Growth.MAX_AD_LEVEL)
	if level == 0:
		return "Статус: кампания не запущена."
	return "В эфире: %s · Уровень %d/%d" % [Growth.AD_NAMES[level], level, Growth.MAX_AD_LEVEL]

func _gear_offer(player: int, tank_level: int, tokens: int) -> Dictionary:
	var tier: int = _session.trade_tool_tier(player)
	var capacity: int = _session.trade_carry_capacity(player)
	var next_tier := tier + 1
	if next_tier >= TradeRules.TOOL_CAPACITIES_ML.size():
		var final_offer := _max_offer(_litres(capacity) + " л")
		final_offer["title"] = TradeRules.TOOL_NAMES[tier]
		final_offer["art"] = mini(tier, 3)
		final_offer["description"] = "Вмещает %s л с текущим комплектом." % _litres(capacity)
		_mark_level(final_offer, tier + 1, TradeRules.TOOL_CAPACITIES_ML.size())
		return final_offer
	var required_tank: int = TradeRules.TOOL_REQUIRED_TANK[tier]
	var reason := "Нужен общий бак на %s л" % _litres(TradeRules.TANK_CAPACITIES_ML[required_tank]) if tank_level < required_tank else ""
	var next_capacity := ScoopGear.capacity_for_tier(next_tier, int(_session.scoop_equipped[player]))
	var purchase := _offer("%s → %s л" % [_litres(capacity), _litres(next_capacity)],
		TradeRules.TOOL_PRICES[tier], tokens, reason, tier if tier > 0 else -1)
	purchase["title"] = TradeRules.TOOL_NAMES[next_tier]
	purchase["art"] = mini(next_tier, 3)
	purchase["item_id"] = "bucket" if tier == 0 else "tool"
	if int(_session.scoop_equipped[player]) != ScoopGear.BASE:
		purchase["description"] = "Указан объём с вашей текущей насадкой."
	else:
		match next_tier:
			1: purchase["description"] = "Больше воды за рейс."
			2: purchase["description"] = "Доливайте, не опустошая канистру."
			_: purchase["description"] = "Больше воды за рейс. Можно доливать."
	_mark_level(purchase, tier + 1, TradeRules.TOOL_CAPACITIES_ML.size())
	return purchase

func _stall_prerequisite(required_stall: int) -> String:
	return "Нужна лавка ур. %d: «%s»" % [required_stall + 1, Growth.STALL_NAMES[required_stall]]

func _mark_level(offer: Dictionary, rank: int, maximum: int) -> void:
	if rank == 0:
		offer["level_text"] = "Не установлено → ур. 1/%d" % maximum
	elif rank < maximum:
		offer["level_text"] = "Ур. %d/%d → %d" % [rank, maximum, rank + 1]
	else:
		offer["level_text"] = "Ур. %d/%d" % [maximum, maximum]
		offer["reason"] = "Все уровни открыты"
	if str(offer.get("button_state", "")) == "locked" and offer.has("price_text"):
		offer["locked_price"] = "Цена: " + str(offer["price_text"])

func _offer(gain: String, whole_price: int, tokens: int, lock := "", level := -1) -> Dictionary:
	var price := whole_price * TOKEN_PARTS
	var state := "available"
	var reason := ""
	if not lock.is_empty():
		state = "locked"
		reason = lock
	elif tokens < price:
		state = "insufficient"
		reason = "Цена %d · Не хватает %s" % [whole_price, _tokens(price - tokens)]
	return {
		"gain": gain, "price_text": str(whole_price) + " жет.",
		"reason": reason, "button_state": state, "level": level
	}

func _max_offer(gain: String) -> Dictionary:
	return {"gain": gain, "button_state": "max", "reason": "Предел вместимости"}

func _litres(ml: int) -> String:
	return _fixed(ml, 1_000, 3)

func _tokens(subunits: int) -> String:
	return _fixed(subunits, TOKEN_PARTS, 4)

@warning_ignore("integer_division")
func _fixed(value: int, divisor: int, digits: int) -> String:
	var whole := str(value / divisor)
	var fraction := str(value % divisor).pad_zeros(digits).rstrip("0")
	return whole if fraction.is_empty() else whole + "," + fraction
