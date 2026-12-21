extends Node3D

const IslandRegions = preload("res://gameplay/island_region_logic.gd")
const OpenMap = preload("res://gameplay/open_map.gd")
const Session = preload("res://network/session.gd")
const Balance = preload("res://economy/balance.gd")
const TradeShop = preload("res://gameplay/trade_shop.gd")
const Tourist = preload("res://gameplay/trade_tourist.gd")
const TradeRules = preload("res://economy/trade_rules.gd")
const OceanVolume = preload("res://economy/ocean_volume.gd")
const OCEAN_BPS := 10000
const TradeIsland = preload("res://gameplay/trade_island.gd")
const LightProfile = preload("res://gameplay/coast_light_profile.gd")
const TradeVessel = preload("res://gameplay/trade_vessel.gd")
const IsleActivities = preload("res://economy/isle_activities.gd")
const OddOrders = preload("res://economy/odd_orders.gd")
const OddOrderText = preload("res://gameplay/isle_odd_order_text.gd")
const SpicyFood = preload("res://economy/isle_spicy_food.gd")
const Tourism = preload("res://economy/island_tourism.gd")
const ScoopGear = preload("res://economy/isle_scoop_gear.gd")
const TradeAvatar = preload("res://gameplay/trade_avatar.gd")
const BuyerEvents = preload("res://economy/buyer_event_rules.gd")
const BuyerGiftFX = preload("res://gameplay/buyer_gift_fx.gd")
var buyer_gift_fx := BuyerGiftFX.new()
const TouristPhotoFX = preload("res://gameplay/tourist_photo_fx.gd")
var tourist_photo_fx := TouristPhotoFX.new()
const ScientistMeter = preload("res://gameplay/scientist_meter.gd")
const ScientistRules = preload("res://economy/scientist_rules.gd")
const SCIENTIST_DRAFT_RADIUS_ML := ScientistRules.MAX_DRAFT_ERROR_ML
var scientist_meter := ScientistMeter.new()
var scientist_overlay: ColorRect
var scientist_preview := Label.new()
var scientist_open := false
var scientist_order := -1
var scientist_draft_ml := 0
const TradeHud = preload("res://gameplay/trade_hud_v2.gd")
const IslandLobby = preload("res://gameplay/island_lobby_v2.gd")
var trade_hud := TradeHud.new()
var crosshair := Label.new()
var deckhands := {}
var session := Session.new()
var trade_island := TradeIsland.new()
var trade_vessel := TradeVessel.new()
var fallback_meshes: Array[MeshInstance3D] = []
var trade_shop := TradeShop.new()
var view_camera: Camera3D
var main_sun: DirectionalLight3D
var trade_active := false
var yaw := 0.0
var pitch := -0.08
var classic_markers: Array[Label3D] = []
var trade_markers: Array[Label3D] = []
var world_view: Node3D
var displayed_water := -1
var pump_label: Label3D
var actors := {}
var lobby := IslandLobby.new()
var message := Label.new()
var hud := Label.new()
var leave := Button.new()
var classic_panel: PanelContainer
var trade_session_strip: PanelContainer
var trade_message := Label.new()
var trade_message_until_ms := 0
var session_panel_open := false
var lobby_waiting := false
const DISPLAY_PREFS := "user://display_settings.cfg"
var _windowed_size := Vector2i.ZERO

func _ready() -> void:
	session.name = "Session"
	add_child(session)
	if ResourceLoader.exists("res://world/World.tscn"):
		world_view = load("res://world/World.tscn").instantiate()
		add_child(world_view)
	else:
		fallback_meshes.append(_box(Vector3(38, 0.3, 32), Vector3(0, -0.5, 0), Color("#399ead")))
		fallback_meshes.append(_box(Vector3(11, 0.4, 7), Vector3(0, -0.2, 0), Color("#e0c591")))
		fallback_meshes.append(_box(Vector3(1, 0.12, 1), Vector3(0, 0.06, -2), Color("#196276")))
	add_child(trade_island)
	trade_island.add_child(buyer_gift_fx)
	trade_island.add_child(tourist_photo_fx)
	for pos: Vector2 in Balance.BOOTHS:
		classic_markers.append(_marker(pos, "Кабинка"))
	classic_markers.append(_marker(Balance.SHOP, "Лавка"))
	classic_markers.append(_marker(Balance.DRAIN_INLET, "Слив · F"))
	pump_label = _marker(Balance.PUMP_SITE, "Построить насос")
	classic_markers.append(pump_label)
	trade_markers.append(_marker(Session.DRINK_AT, "Мелководье"))
	trade_markers.append(_marker(Balance.TRADE_TANK, "Бак"))
	trade_markers.append(_marker(Balance.SHOP, "Мастерская"))
	trade_markers[0].position.y = 0.34
	trade_markers[1].position.y = 1.50
	trade_markers[2].position.y = 2.12
	view_camera = Camera3D.new()
	add_child(view_camera)
	view_camera.add_child(trade_vessel)
	_reset_camera()
	main_sun = DirectionalLight3D.new()
	add_child(main_sun)
	main_sun.rotation_degrees = Vector3(-60, -35, 0)
	var layer := CanvasLayer.new()
	add_child(layer)
	_build_session_ui(layer)
	_build_trade_hud(layer)
	# Lobby is wholly separate from the gameplay HUD and the shop modal.
	layer.add_child(lobby)
	lobby.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lobby.create_requested.connect(_create_from_lobby)
	lobby.resume_requested.connect(_resume_from_lobby)
	lobby.join_requested.connect(_join_from_lobby)
	lobby.fullscreen_requested.connect(_toggle_fullscreen)
	_apply_display_preferences.call_deferred()
	_refresh_lobby_slots()
	layer.add_child(trade_shop)
	trade_shop.setup(session)
	trade_shop.opened.connect(func(): Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)
	trade_shop.closed.connect(func():
		if trade_active:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	)
	_build_scientist_modal(layer)
	session.status.connect(_show_session_status)
	session.buyer_gift_resolved.connect(_show_buyer_gift)
	session.tourist_photo_resolved.connect(_show_tourist_photo)
	session.changed.connect(_refresh)
	_refresh()

func _build_scientist_modal(layer: CanvasLayer) -> void:
	scientist_overlay = ColorRect.new()
	scientist_overlay.color = Color("#132a35b5")
	scientist_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(scientist_overlay)
	scientist_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scientist_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(stack)
	stack.add_child(scientist_meter)
	scientist_preview.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scientist_preview.add_theme_color_override("font_color", Color("#fff1cc"))
	scientist_preview.add_theme_color_override("font_outline_color", Color("#172e38"))
	scientist_preview.add_theme_constant_override("outline_size", 5)
	stack.add_child(scientist_preview)
	scientist_meter.adjustment_requested.connect(_adjust_scientist)
	scientist_meter.confirm_requested.connect(_confirm_scientist)
	scientist_meter.cancel_requested.connect(_close_scientist)
	scientist_overlay.hide()

func _open_scientist() -> void:
	var target := session.trade_scientist_target_ml()
	if scientist_open or target <= 0 or session.tank_units < target - SCIENTIST_DRAFT_RADIUS_ML:
		return
	scientist_order = session.served_count
	# Start at the lower end; the player adjusts a draft, not the shared tank.
	scientist_draft_ml = target - SCIENTIST_DRAFT_RADIUS_ML
	scientist_open = true
	scientist_overlay.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_scientist()

func _close_scientist() -> void:
	if not scientist_open:
		return
	scientist_open = false
	scientist_order = -1
	scientist_overlay.hide()
	scientist_meter.clear()
	if trade_active and not trade_shop.visible and not session_panel_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _scientist_order_valid() -> bool:
	return scientist_open and trade_active and session.peer != null and session.served_count == scientist_order and session.trade_scientist_target_ml() > 0 and _near(session.positions.get(multiplayer.get_unique_id(), Vector2.INF), Balance.TRADE_REGISTER)

func _adjust_scientist(delta_ml: int) -> void:
	if not _scientist_order_valid():
		_close_scientist()
		return
	var target := session.trade_scientist_target_ml()
	var lower := target - SCIENTIST_DRAFT_RADIUS_ML
	var upper := mini(target + SCIENTIST_DRAFT_RADIUS_ML, session.tank_units)
	if upper >= lower:
		scientist_draft_ml = clampi(scientist_draft_ml + delta_ml, lower, upper)
	_refresh_scientist()

func _refresh_scientist() -> void:
	if not scientist_open:
		return
	if not _scientist_order_valid():
		_close_scientist()
		return
	var target := session.trade_scientist_target_ml()
	var lower := target - SCIENTIST_DRAFT_RADIUS_ML
	var upper := mini(target + SCIENTIST_DRAFT_RADIUS_ML, session.tank_units)
	var has_water := lower <= upper
	if has_water:
		scientist_draft_ml = clampi(scientist_draft_ml, lower, upper)
	var payout := session.trade_scientist_price_units(scientist_draft_ml)
	var fits_till := payout + session.register_tokens <= session.trade_till_capacity()
	scientist_meter.set_measurement(scientist_draft_ml, target, 10)
	scientist_meter.set_confirmation_available(has_water and fits_till and payout > 0)
	if not has_water:
		scientist_preview.text = "В баке не хватает %s" % _volume(lower - session.tank_units)
	elif not fits_till:
		scientist_preview.text = "Касса не вместит %s жет. · Esc → F забрать выручку" % _tokens(payout)
	else:
		scientist_preview.text = "Оплата при подтверждении: %s жет. · Esc для выхода" % _tokens(payout)

func _confirm_scientist() -> void:
	if not _scientist_order_valid():
		_close_scientist()
		return
	var order := scientist_order
	var draft := scientist_draft_ml
	var payout := session.trade_scientist_price_units(draft)
	if draft > session.tank_units or payout <= 0 or payout + session.register_tokens > session.trade_till_capacity():
		_refresh_scientist()
		return
	_close_scientist()
	session.scientist_pour_local(order, draft)

func _slot_store(slot_id: int) -> Session.WorldStore:
	return Session.WorldStore.new("user://world_%d" % (slot_id + 1))

func _refresh_lobby_slots() -> void:
	var slots: Array[bool] = []
	for i in 3:
		slots.append(_slot_store(i).occupied())
	lobby.set_slots(slots)

func _create_from_lobby(slot_id: int, mode_id: int, selected_port: int) -> void:
	session.open(true, "", selected_port, _slot_store(slot_id), false, mode_id == IslandLobby.TRADE)

func _resume_from_lobby(slot_id: int, selected_port: int) -> void:
	session.open(true, "", selected_port, _slot_store(slot_id), true, false)

func _join_from_lobby(ip: String, selected_port: int) -> void:
	session.open(false, ip, selected_port)

func _build_session_ui(layer: CanvasLayer) -> void:
	var layout := Control.new()
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	classic_panel = PanelContainer.new()
	layout.add_child(classic_panel)
	classic_panel.position = Vector2(16, 16)
	var classic_column := VBoxContainer.new()
	classic_panel.add_child(classic_column)
	classic_column.add_child(message)
	classic_column.add_child(hud)
	var classic_leave := Button.new()
	classic_leave.text = "Выйти из сеанса"
	classic_leave.pressed.connect(func(): session.close("Сеанс закрыт."))
	classic_column.add_child(classic_leave)
	trade_session_strip = PanelContainer.new()
	layout.add_child(trade_session_strip)
	trade_session_strip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	trade_session_strip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	trade_session_strip.offset_left = -102
	trade_session_strip.offset_right = 102
	trade_session_strip.offset_top = 18
	trade_session_strip.offset_bottom = 48
	trade_session_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trade_session_strip.add_child(column)
	trade_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	trade_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	trade_message.add_theme_font_size_override("font_size", 14)
	trade_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(trade_message)
	leave.text = "Выйти из сеанса"
	leave.pressed.connect(func(): session.close("Сеанс закрыт."))
	column.add_child(leave)

func _show_session_status(value: String) -> void:
	lobby.set_status(value)
	message.text = value
	trade_message.text = value
	trade_message_until_ms = Time.get_ticks_msec() + 3700
	if not value.is_empty() and not session.peer:
		lobby_waiting = false
		lobby.set_waiting(false)

func _refresh_trade_session_strip() -> void:
	var show_session := trade_active and not trade_shop.visible and session_panel_open
	var show_notice := trade_active and not trade_shop.visible and not trade_message.text.is_empty() and Time.get_ticks_msec() < trade_message_until_ms
	trade_session_strip.visible = show_session or show_notice
	leave.visible = show_session
	trade_message.visible = show_notice

func _marker(pos: Vector2, title: String) -> Label3D:
	var label := Label3D.new()
	label.text = title
	label.outline_size = 8
	label.outline_modulate = Color("#132934")
	label.no_depth_test = false
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(pos.x, 0.65, pos.y)
	add_child(label)
	return label

func _box(size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh_node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	box.material = mat
	mesh_node.mesh = box
	add_child(mesh_node)
	mesh_node.position = pos
	return mesh_node

func _reset_camera() -> void:
	view_camera.position = Vector3(0, 10, 10)
	view_camera.look_at(Vector3.ZERO)

func _refresh() -> void:
	var local_id := multiplayer.get_unique_id()
	var playing_trade := session.trade_mode and session.positions.has(local_id)
	if trade_active != playing_trade:
		trade_active = playing_trade
		if not trade_active:
			_island_seen.clear()
			_island_note_until = 0
			_close_scientist()
		if trade_active:
			yaw = -0.32
			pitch = -0.18
			view_camera.fov = 83.0
			get_viewport().msaa_3d = Viewport.MSAA_2X
			view_camera.environment = trade_island.beach_environment
			LightProfile.configure_sun(main_sun)
			trade_island.update_sun(main_sun.global_basis.z)
			main_sun.shadow_enabled = true
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			trade_shop.hide_shop()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			session_panel_open = false
			view_camera.fov = 75.0
			get_viewport().msaa_3d = Viewport.MSAA_DISABLED
			view_camera.environment = null
			main_sun.rotation_degrees = Vector3(-60, -35, 0)
			main_sun.light_energy = 1.0
			main_sun.light_color = Color.WHITE
			main_sun.shadow_enabled = false
			_reset_camera()
	for label in classic_markers:
		label.visible = not trade_active
	for i in trade_markers.size():
		var label := trade_markers[i]
		var distance := Vector2(label.position.x, label.position.z).distance_to(session.positions.get(local_id, Vector2.INF))
		label.visible = trade_active and not trade_shop.visible and (i == 0 or distance > 3.0)
	if not trade_active:
		trade_island.reset_market_buffer_observation()
	trade_island.visible = trade_active
	trade_vessel.visible = trade_active
	if world_view:
		world_view.visible = not trade_active
	for mesh in fallback_meshes:
		mesh.visible = not trade_active
	var event_pending := trade_active and (_kid_gift_pending() or _tourist_photo_pending())
	trade_island.set_event_guest(session.event_order_id if event_pending else -1, session.event_kind)
	trade_island.update_scientist_prop(trade_active and session.trade_scientist_target_ml() > 0)
	if trade_active:
		var net_bps := _ocean_basis_points(session.ocean_used_km3)
		var held: int = session.tank_units + int(session.cargo[0]) + int(session.cargo[1])
		var confirmed := OceanVolume.change_used(session.ocean_used_km3, session.ocean_used_ml, -held)
		trade_island.update_tourism(session.tourism, int(session.market.ad))
		trade_island.update_inhabitants(session.attractions, session.residents, session.resident_ship_level, session.resident_voyage_ms, session.spicy_stall_level)
		main_sun.light_color = Color("#ffdfb4") if session.thirst_weather == SpicyFood.HEAT else (Color("#e4edff") if session.thirst_weather == SpicyFood.BREEZE else Color("#ffeccf"))
		trade_island.update_resort(session.resort)
		trade_island.update_state(OCEAN_BPS - net_bps, OCEAN_BPS, session.tank_units,
			session.tank_capacity(), session.served_count, session.trade_intro_enabled,
			_ocean_basis_points(confirmed[0]), session.trade_queue_visible, session.island_tide_mm / 1000.0, int(session.market.stall) > 0)
		trade_island.update_market(session.market)
		trade_island.update_equipment_levels(session.tank_level, session.register_level)
		trade_island.observe_market_buffer(session.market_pipe_ready_ml, session.served_count)
		trade_island.update_isle_activities(session.survey_mask, session.courier_done, session.courier_remaining_ms > 0)
		trade_island.update_odd_orders(session.odd_orders, session.odd_remaining_ms)
		trade_island.update_ocean_progress_label("Из океана: " + _ocean_drawn(session.ocean_used_km3, session.ocean_used_ml))
		var quote := session.trade_quote_ml() if session.trade_queue_visible > 0 else 0
		trade_island.update_checkout(
			Tourist.display_name(session.trade_buyer_index()) if quote > 0 else "Нет активного заказа",
			_volume(quote) if quote > 0 else "—",
			"%s / %s" % [_tokens(session.register_tokens), _tokens(session.trade_till_capacity())],
			quote > 0 and session.register_tokens + session.trade_price_units() > session.trade_till_capacity())
		var photo_pending := _tourist_photo_pending()
		var participants := int(_already_in_photo(0)) + int(_already_in_photo(1))
		trade_island.update_photo_status(photo_pending, participants)
		if not photo_pending:
			trade_island.update_gift_prompt(_kid_gift_pending())
		var local_slot := session.slot(local_id)
		trade_vessel.set_tool_contents(session.trade_tool_tier(local_slot), session.cargo[local_slot], session.trade_scoop_kit(local_slot), session.trade_carry_capacity(local_slot))
	pump_label.text = "Насос" if session.pump_built else "Построить насос · %d" % Balance.PUMP_PRICE
	if world_view and world_view.has_method("apply_pump_state"):
		world_view.call("apply_pump_state", session.pump_built, session.pump_built and session.water > 0)
	if world_view and not trade_active and session.water != displayed_water:
		displayed_water = session.water
		world_view.call("apply_ocean_state", session.water, Session.START_WATER)
	var admitted := session.peer != null and session.positions.has(local_id)
	var in_lobby := not admitted
	if in_lobby and not lobby.visible:
		_refresh_lobby_slots()
	lobby.visible = in_lobby
	var waiting_now := in_lobby and session.peer != null
	if lobby_waiting != waiting_now:
		lobby_waiting = waiting_now
		lobby.set_waiting(waiting_now)
	classic_panel.visible = admitted and not trade_active
	hud.visible = classic_panel.visible
	_refresh_trade_session_strip()
	_refresh_scientist()
	trade_hud.set_modal_open(not trade_active or trade_shop.visible or session_panel_open or scientist_open)
	crosshair.visible = trade_active and not trade_shop.visible and not session_panel_open and not scientist_open and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	hud.text = "Океан осушён!" if session.water == 0 else "Осталось %d делений" % session.water
	if trade_active:
		_refresh_trade(local_id)
	elif hud.visible:
		var player := session.slot(multiplayer.get_unique_id())
		var item := "Кружка" if session.cups[player] else "Трубочка"
		hud.text += "\n%s · Шкала %d/%d · Общие жетоны %d" % [item, session.fullness[player], Balance.CAPACITY, session.tokens]
		hud.text += "\nWASD — ходить · E — пить, использовать кабинку или купить"
		hud.text += "\nКружка в лавке: %d жетонов, до %d делений за глоток" % [Balance.CUP_PRICE, Balance.CUP_SIP]
		if session.buckets[player]:
			hud.text += "\nВедро %d/%d · F у воды — набрать, у бака — слить" % [session.cargo[player], Balance.BUCKET_CAPACITY]
		else:
			hud.text += "\nF в лавке — купить ведро за %d жетонов" % Balance.BUCKET_PRICE
		if session.pump_built and session.water > 0:
			hud.text += "\nОбщий насос: %d дел./с" % Balance.PUMP_RATE
		if session.booth_users.has(player):
			hud.text += "\nКабинка занята вами…"
	for id in actors.keys():
		if not session.positions.has(id):
			actors[id].queue_free()
			actors.erase(id)
	for id in session.positions:
		if not actors.has(id):
			var color := Color("#ce572d") if id == 1 else Color("#385dc5")
			actors[id] = _box(Vector3(0.55, 1.4, 0.55), Vector3.ZERO, color)
		var pos: Vector2 = session.positions[id]
		actors[id].position = Vector3(pos.x, 0.7, pos.y)
		actors[id].visible = not trade_active
		if trade_active and id != local_id and not deckhands.has(id):
			var deckhand := TradeAvatar.new()
			add_child(deckhand)
			deckhand.build(Color("#e3704f") if id == 1 else Color("#389b9a"))
			deckhand.position = Vector3(pos.x, OpenMap.foot_y(pos), pos.y)
			deckhands[id] = deckhand
	for id in deckhands.keys():
		if not trade_active or not session.positions.has(id):
			deckhands[id].queue_free()
			deckhands.erase(id)

func _build_trade_hud(layer: CanvasLayer) -> void:
	var overlay := Control.new()
	layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(trade_hud)
	overlay.add_child(crosshair)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.text = "•"
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crosshair.add_theme_font_size_override("font_size", 22)
	crosshair.add_theme_color_override("font_outline_color", Color("#10242f"))
	crosshair.add_theme_constant_override("outline_size", 6)
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	crosshair.offset_left = -16
	crosshair.offset_right = 16
	crosshair.offset_top = -14
	crosshair.offset_bottom = 14

## Format integer units without binary-float rounding or gratuitous trailing zeroes.
func _fixed(units: int, step: int, decimals: int) -> String:
	@warning_ignore("integer_division")
	var whole := units / step
	var remainder := units % step
	if remainder == 0:
		return str(whole)
	var tail := str(remainder).pad_zeros(decimals)
	while tail.ends_with("0"):
		tail = tail.left(tail.length() - 1)
	return "%d,%s" % [whole, tail]

func _volume(ml: int) -> String:
	return "%s л" % _fixed(ml, 1000, 3)

## Total is divisible by 10,000, so a canonical sub-km³ remainder cannot cross a basis point.
func _ocean_basis_points(used_km3: int) -> int:
	@warning_ignore("integer_division")
	return clampi(used_km3 * OCEAN_BPS / OceanVolume.TOTAL_KM3, 0, OCEAN_BPS)

func _group_integer(number: int) -> String:
	var digits := str(number)
	var output := ""
	for index in digits.length():
		if index > 0 and (digits.length() - index) % 3 == 0:
			output += " "
		output += digits[index]
	return output

## Show the authoritative km³/mL pair without ever multiplying km³ by 10^15.
func _ocean_drawn(km3: int, ml: int) -> String:
	var output := ""
	if km3 > 0:
		output = "%s км³" % _group_integer(km3)
	if ml > 0 or km3 == 0:
		var pieces := _fixed(ml, 1000, 3).split(",", false, 1)
		var litres := _group_integer(pieces[0].to_int())
		if pieces.size() > 1:
			litres += "," + pieces[1]
		if not output.is_empty():
			output += " + "
		output += "%s л" % litres
	return output

func _tokens(subunits: int) -> String:
	return _fixed(subunits, TradeRules.SUBUNITS_PER_TOKEN, 4)

func _near(position: Vector2, target: Vector2, radius: float = Balance.TRADE_INTERACT_RADIUS) -> bool:
	return position.distance_to(target) <= radius

func _tourist_photo_pending() -> bool:
	return session.event_kind == BuyerEvents.EventKind.TOURIST_PHOTO and session.event_order_id >= 0 and session.event_remaining_ms > 0

func _already_in_photo(player: int) -> bool:
	return (session.photo_participants_mask & (1 << player)) != 0

func _show_tourist_photo(participants: int) -> void:
	if not trade_active or participants <= 0:
		return
	var spot := trade_island.to_global(Vector3(Balance.TRADE_REGISTER.x + 0.55, 1.24, Balance.TRADE_REGISTER.y + 0.37))
	if trade_island.has_method(&"tourist_photo_flash_position"):
		spot = trade_island.call(&"tourist_photo_flash_position")
	tourist_photo_fx.play(spot)

func _kid_gift_pending() -> bool:
	return session.event_kind == BuyerEvents.EventKind.KID_GIFT and session.event_order_id >= 0 and session.event_remaining_ms > 0

func _kid_gift_block_reason() -> String:
	if session.tank_units < TradeRules.COCONUT_ML:
		return "Для подарка нужно ещё %s в баке" % _volume(TradeRules.COCONUT_ML - session.tank_units)
	# Keep one more minimum order sellable; this restriction is shared by the host.
	if session.trade_available_ml() < 2 * TradeRules.COCONUT_ML:
		return "Оставьте воду для следующего заказа"
	return ""

func _show_buyer_gift(outcome: int) -> void:
	if not trade_active:
		return
	var visual := ""
	match outcome:
		BuyerEvents.GiftOutcome.HAPPY_EXIT: visual = "gift"
		BuyerEvents.GiftOutcome.PARENTS: visual = "parents"
		BuyerEvents.GiftOutcome.FOUND_TOKEN: visual = "paid"
		BuyerEvents.GiftOutcome.SPLASH: visual = "splash"
	if not visual.is_empty():
		var origin := Vector3(Balance.TRADE_REGISTER.x + 0.45, 0.99, Balance.TRADE_REGISTER.y + 0.40)
		buyer_gift_fx.play(origin, visual)

var _island_seen := {}
var _island_note := ""
var _island_note_until := 0

func _island_observation(pos: Vector2) -> String:
	var stamp := Time.get_ticks_msec()
	var first := IslandRegions.observe(pos, _island_seen)
	if not first.is_empty():
		_island_seen[first.id] = true
		_island_note = "%s · %s" % [first.title, first.text]
		_island_note_until = stamp + 7800
	return _island_note if stamp < _island_note_until else ""

func _refresh_trade(id: int) -> void:
	var player := session.slot(id)
	var pos: Vector2 = session.positions[id]
	trade_island.update_open_event(session.island_event, pos)
	var filled: int = session.cargo[player]
	var max_load: int = session.trade_carry_capacity(player)
	var tank_max := session.tank_capacity()
	var quote := session.trade_quote_ml() if session.trade_queue_visible > 0 else 0
	var price := session.trade_price_units()
	var till_max := session.trade_till_capacity()
	var shortage := maxi(0, quote - session.tank_units)
	var till_full := quote > 0 and session.register_tokens + price > till_max
	var ocean_can_draw := session.trade_ocean_can_draw()
	var can_fill := session.trade_can_draw_at(pos, player)
	var can_pour := filled > 0 and session.tank_units < tank_max
	var can_sell := quote > 0 and shortage == 0 and not till_full and session.trade_head_ready()
	var can_collect := session.register_tokens > 0
	var near_register := _near(pos, Balance.TRADE_REGISTER)
	var scientist_target := session.trade_scientist_target_ml()
	var scientist_can_open := near_register and scientist_target > 0 and session.tank_units >= scientist_target - SCIENTIST_DRAFT_RADIUS_ML
	var photo_pending := _tourist_photo_pending()
	var photo_can_join := photo_pending and near_register and not _already_in_photo(player)
	var available := PackedStringArray()
	var odd := OddOrderText.present(pos, Vector2(-sin(yaw), -cos(yaw)), filled,
		int(session.odd_orders.bulk_ml), bool(session.odd_orders.timed_done), session.odd_remaining_ms, session.buckets.has(true))
	available.append_array(odd.actions)
	if _near(pos, Tourism.AD_TERMINAL_SITE, Tourism.AD_TERMINAL_RADIUS):
		available.append("L · Ноутбук")
	var island_action: Dictionary = session.isle_interaction_at(pos)
	if not island_action.is_empty():
		available.append(String(island_action.prompt))
	var activity_text := ""
	if session.buckets.has(true):
		if session.courier_remaining_ms > 0:
			var destination := IsleActivities.courier_destination(session.courier_done)
			var region := int(IsleActivities.COURIER_SURVEY_INDICES[session.courier_done])
			var facing := Vector2(-sin(yaw), -cos(yaw))
			activity_text = "Посылка: %s · %d с · %s" % [IsleActivities.DISTRICT_NAMES[region], ceili(session.courier_remaining_ms / 1000.0), IsleActivities.direction_hint(pos, destination, facing)]
		elif pos.distance_to(IsleActivities.COURIER_ORIGIN) < 3.2:
			if session.courier_done < IsleActivities.COURIER_REWARDS.size():
				var district := int(IsleActivities.COURIER_SURVEY_INDICES[session.courier_done])
				activity_text = "Курьер: %s · %d жет. · %d/%d" % [IsleActivities.DISTRICT_NAMES[district], IsleActivities.COURIER_REWARDS[session.courier_done], session.courier_done, IsleActivities.COURIER_REWARDS.size()]
			else:
				activity_text = "Курьер: все три рейса выполнены"
		elif pos.y > 20.0:
			activity_text = "Вехи острова: %d / %d" % [IsleActivities.survey_count(session.survey_mask), IsleActivities.SURVEYS.size()]
	var gift_prompt := ""
	var waiting_customer := session.trade_queue_visible == 0 and session.trade_available_ml() > 0
	var gift_available := false
	if can_fill:
		available.append("E · Долить воду" if filled > 0 else ("E · Набрать шлангом" if session.trade_scoop_kit(player) == ScoopGear.HOSE else "E · Набрать воду"))
	if _near(pos, Session.DRINK_AT) and session.trade_can_recover_guest_water():
		available.append("F · Вернуть воду напарника в океан")
	if _near(pos, Balance.TRADE_TANK) and can_pour:
		available.append("E · Перелить воду")
	if near_register:
		if scientist_can_open:
			available.append("T · Точный налив")
		if _kid_gift_pending():
			var reason := _kid_gift_block_reason()
			gift_available = reason.is_empty()
			gift_prompt = "G · Подарить ребёнку %s" % _volume(TradeRules.COCONUT_ML) if gift_available else reason
		if can_sell:
			available.append("E · Продать %s" % _volume(quote))
		if can_collect:
			available.append("F · Забрать %s жет." % _tokens(session.register_tokens))
	if _near(pos, Balance.SHOP):
		available.append("E · Открыть мастерскую")
	var pipe_target := session.market_work_position()
	if pipe_target.is_finite() and pos.distance_to(pipe_target) <= Session.PIPE_TOUCH_RADIUS:
		if session.market_pipe_complete():
			if int(session.market.pressure) < 100:
				available.append("P · Промыть водопровод")
		else:
			var pipe_cost := session.market_work_cost()
			if session.tokens >= pipe_cost * TradeRules.SUBUNITS_PER_TOKEN:
				available.append("P · Поставить трубу · %d жет." % pipe_cost)
	var goal := "Мелководье · наберите воду"
	if till_full and can_collect:
		goal = "Касса · заберите выручку, чтобы освободить место"
	elif can_sell:
		goal = "Касса · обслужите покупателя"
	elif can_pour:
		goal = "Бак · перелейте воду"
	elif can_collect:
		goal = "Касса · заберите выручку"
	elif not ocean_can_draw:
		goal = "Мировой океан осушён"
	var kit := session.trade_scoop_kit(player)
	var item: String = TradeRules.TOOL_NAMES[session.trade_tool_tier(player)] if kit == ScoopGear.BASE else ScoopGear.NAMES[kit]
	var buyer := Tourist.display_name(session.trade_buyer_index()) if quote > 0 else "Нет активного заказа"
	var price_line := ""
	if quote > 0:
		var base_quote := quote * TradeRules.PRICE_PER_ML
		price_line = "%s жет." % _tokens(base_quote)
		if price > base_quote:
			price_line += " + %s жет. от Вики" % _tokens(price - base_quote)
	var hint_lines := PackedStringArray()
	if near_register and not session.residents.is_empty():
		var urge := SpicyFood.arrival_bonus_percent(session.thirst_weather, session.spicy_stall_level)
		if urge > 0:
			hint_lines.append("%s · жажда +%d%% к притоку" % [SpicyFood.WEATHER_NAMES[session.thirst_weather], urge])
	if not String(odd.hint).is_empty():
		hint_lines.append(String(odd.hint))
	if not String(odd.active).is_empty():
		if session.courier_remaining_ms > 0:
			hint_lines.append(String(odd.active))
		else:
			activity_text = String(odd.active)
	if near_register and quote > 0 and not session.trade_head_ready():
		hint_lines.append("Покупатель подходит к прилавку")
	if pipe_target.is_finite() and pos.distance_to(pipe_target) < 2.8:
		if not session.market_pipe_complete():
			hint_lines.append("Следующее соединение %d/4 · %d жет." % [int(session.market.built) + 1, session.market_work_cost()])
		else:
			hint_lines.append("Водопровод · напор %d%% · готово %s" % [session.market.pressure, _volume(session.market_pipe_ready_ml)])
	if near_register and scientist_target > 0 and not scientist_can_open:
		hint_lines.append("Для точного налива нужно ещё %s" % _volume(scientist_target - SCIENTIST_DRAFT_RADIUS_ML - session.tank_units))
	if photo_pending:
		var photo_count := int(_already_in_photo(0)) + int(_already_in_photo(1))
		var join_text := "R · В кадр" if photo_can_join else ("Вы в кадре" if _already_in_photo(player) else "Фотография · подойдите к кассе")
		hint_lines.append("%s · В кадре %d/2 · %d с" % [join_text, photo_count, ceili(session.event_remaining_ms / 1000.0)])
	elif session.trade_photo_boost_percent > 0:
		hint_lines.append("Приток покупателей +%d%% · %d с" % [
			session.trade_photo_boost_percent, ceili(session.trade_photo_remaining_ms / 1000.0)])
	if waiting_customer and near_register:
		hint_lines.append("Следующий покупатель через %d с" % ceili(session.trade_queue_wait_ms / 1000.0))
	if not gift_prompt.is_empty():
		hint_lines.append("%s · H: отказаться" % gift_prompt)
	if near_register and till_full:
		hint_lines.append("В кассе нет места для оплаты")
	if available.is_empty() and hint_lines.is_empty() and near_register and shortage > 0:
		hint_lines.append("Недостающий объём указан в заказе")
	if available.is_empty() and hint_lines.is_empty() and pos.length_squared() > 36.0:
		var note := _island_observation(pos)
		if not note.is_empty():
			hint_lines.append(note)
	var actionable := gift_available or photo_can_join or not available.is_empty()
	trade_hud.apply_state({
		"buyer": buyer,
		"activity_text": activity_text,
		"quote": _volume(quote) if quote > 0 else "",
		"price": price_line,
		"shortage": "В баке не хватает %s" % _volume(shortage) if quote > 0 and shortage > 0 else "",
		"target": "Цель: %s км³" % _group_integer(OceanVolume.TOTAL_KM3),
		"extracted": _ocean_drawn(session.ocean_used_km3, session.ocean_used_ml),
		"vessel": item,
		"cargo": "%s / %s" % [_volume(filled), _volume(max_load)],
		"tank": "%s / %s" % [_volume(session.tank_units), _volume(tank_max)],
		"tank_ratio": float(session.tank_units) / maxf(1.0, tank_max),
		"till": "%s / %s жет." % [_tokens(session.register_tokens), _tokens(till_max)],
		"till_ratio": float(session.register_tokens) / maxf(1.0, till_max),
		"wallet": "%s жет." % _tokens(session.tokens),
		"prompt": goal if available.is_empty() and hint_lines.is_empty() else "  /  ".join(available),
		"hint": "\n".join(hint_lines),
		"actionable": actionable,
	})
	crosshair.modulate = Color("#ffdf9a") if actionable else Color("#fafffa")

func _physics_process(delta: float) -> void:
	var x := int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A))
	var z := int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
	var direction := Vector2(x, z)
	if trade_active:
		direction = direction.rotated(-yaw) if not trade_shop.visible and not session_panel_open and not scientist_open and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Vector2.ZERO
	session.move_local(direction, delta)
	if trade_active and session.positions.has(multiplayer.get_unique_id()):
		trade_island.observe_market_buffer(session.market_pipe_ready_ml, session.served_count)
		var pos: Vector2 = session.positions[multiplayer.get_unique_id()]
		view_camera.position = view_camera.position.lerp(Vector3(pos.x, 1.65 + OpenMap.foot_y(pos), pos.y), 1.0 - exp(-24.0 * delta))
		view_camera.rotation = Vector3(pitch, yaw, 0.0)

	for id in deckhands:
		if session.positions.has(id):
			var remote: Vector2 = session.positions[id]
			deckhands[id].follow(Vector3(remote.x, OpenMap.foot_y(remote), remote.y), delta)
	trade_hud.set_modal_open(not trade_active or trade_shop.visible or session_panel_open or scientist_open)
	crosshair.visible = trade_active and not trade_shop.visible and not session_panel_open and not scientist_open and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	_refresh_trade_session_strip()

func _is_fullscreen() -> bool:
	return get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]

func _apply_display_preferences() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cfg := ConfigFile.new()
	# The explicit startup flag takes priority over a stored windowed choice.
	if not _is_fullscreen() and cfg.load(DISPLAY_PREFS) == OK and bool(cfg.get_value("display", "fullscreen", false)):
		_set_fullscreen(true)
	lobby.set_fullscreen_label(_is_fullscreen())

func _set_fullscreen(enabled: bool) -> void:
	var win := get_window()
	if enabled:
		if not _is_fullscreen():
			_windowed_size = win.size
		win.mode = Window.MODE_FULLSCREEN
	else:
		win.mode = Window.MODE_WINDOWED
		if _windowed_size != Vector2i.ZERO:
			win.set_deferred("size", _windowed_size)
	lobby.set_fullscreen_label(enabled)

func _toggle_fullscreen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var enabled := not _is_fullscreen()
	_set_fullscreen(enabled)
	var cfg := ConfigFile.new()
	cfg.set_value("display", "fullscreen", enabled)
	cfg.save(DISPLAY_PREFS)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F11:
		get_viewport().set_input_as_handled()
		_toggle_fullscreen()

func _unhandled_input(event: InputEvent) -> void:
	if not trade_active or trade_shop.visible or session_panel_open or scientist_open:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw = wrapf(yaw - event.relative.x * 0.0025, -PI, PI)
		pitch = clampf(pitch - event.relative.y * 0.0025, -1.35, 1.35)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if scientist_open:
		if event.physical_keycode == KEY_ESCAPE:
			_close_scientist()
		get_viewport().set_input_as_handled()
		return
	if lobby.visible:
		if session.peer and event.physical_keycode == KEY_ESCAPE:
			session.close("Подключение отменено.")
			get_viewport().set_input_as_handled()
		return
	if trade_active:
		if trade_shop.visible:
			return
		if event.physical_keycode == KEY_ESCAPE:
			session_panel_open = not session_panel_open
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if session_panel_open else Input.MOUSE_MODE_CAPTURED
			_refresh_trade_session_strip()
			if session_panel_open:
				leave.grab_focus()
			else:
				leave.release_focus()
			get_viewport().set_input_as_handled()
			return
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		var pos: Vector2 = session.positions.get(multiplayer.get_unique_id(), Vector2.INF)
		if event.physical_keycode == KEY_T and _near(pos, Balance.TRADE_REGISTER):
			_open_scientist()
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_R and _near(pos, Balance.TRADE_REGISTER) and _tourist_photo_pending():
			if not _already_in_photo(session.slot(multiplayer.get_unique_id())):
				session.photo_local(session.event_order_id)
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_H and _near(pos, Balance.TRADE_REGISTER) and _kid_gift_pending():
			session.decline_gift_local(session.event_order_id)
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_G and _near(pos, Balance.TRADE_REGISTER) and _kid_gift_pending():
			if _kid_gift_block_reason().is_empty():
				session.gift_local(session.event_order_id)
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_J and _near(pos, OddOrders.BOARD_AT, OddOrders.BOARD_RADIUS):
			session.odd_order_local("bulk", int(session.odd_orders.bulk_ml))
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_K and (_near(pos, OddOrders.BOARD_AT, OddOrders.BOARD_RADIUS) or _near(pos, OddOrders.DELIVERY_AT, OddOrders.DELIVERY_RADIUS)):
			session.odd_order_local("timed", session.odd_attempt)
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_V:
			var action: Dictionary = session.isle_interaction_at(pos)
			if not action.is_empty():
				session.isle_interact_local(String(action.kind), int(action.expected))
				get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_P:
			var target := session.market_work_position()
			if target.is_finite() and pos.distance_to(target) <= Session.PIPE_TOUCH_RADIUS:
				session.market_work_local(int(session.market.built))
				get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_L and _near(pos, Tourism.AD_TERMINAL_SITE, Tourism.AD_TERMINAL_RADIUS):
			trade_shop.open_laptop()
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_E and _near(pos, Balance.SHOP):
			trade_shop.show_shop()
			get_viewport().set_input_as_handled()
			return
	if event.physical_keycode in [KEY_E, KEY_F]:
		session.interact_local(event.physical_keycode == KEY_F)
