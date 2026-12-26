extends Node3D

const IslandRegions = preload("res://gameplay/island_region_logic.gd")
const OpenMap = preload("res://gameplay/open_map.gd")
const Session = preload("res://network/session.gd")
const Balance = preload("res://economy/balance.gd")
const TradeShop = preload("res://gameplay/trade_shop.gd")
const Tourist = preload("res://gameplay/trade_tourist.gd")
const TradeRules = preload("res://economy/trade_rules.gd")
const OceanVolume = preload("res://economy/ocean_volume.gd")
const OCEAN_BPS: = 10000
const TradeIsland = preload("res://gameplay/trade_island.gd")
const LightProfile = preload("res://gameplay/coast_light_profile.gd")
const DayLighting = preload("res://gameplay/isle_day_lighting.gd")
const HandInput = preload("res://gameplay/hand_slot_input.gd")
const PocketCompass = preload("res://gameplay/pocket_compass.gd")
const CompassTargets = preload("res://gameplay/compass_targets.gd")
const TradeVessel = preload("res://gameplay/trade_vessel.gd")
const IsleActivities = preload("res://economy/isle_activities.gd")
const OddOrders = preload("res://economy/odd_orders.gd")
const OddOrderText = preload("res://gameplay/isle_odd_order_text.gd")
const SpicyFood = preload("res://economy/isle_spicy_food.gd")
const Tourism = preload("res://economy/island_tourism.gd")
const ScoopGear = preload("res://economy/isle_scoop_gear.gd")
const TradeAvatar = preload("res://gameplay/trade_avatar.gd")
const RemoteCrewActions = preload("res://gameplay/remote_crew_actions.gd")
const BuyerEvents = preload("res://economy/buyer_event_rules.gd")
const BuyerGiftFX = preload("res://gameplay/buyer_gift_fx.gd")
var buyer_gift_fx: = BuyerGiftFX.new()
const TouristPhotoFX = preload("res://gameplay/tourist_photo_fx.gd")
var tourist_photo_fx: = TouristPhotoFX.new()
const ScientistMeter = preload("res://gameplay/scientist_meter.gd")
const ScientistRules = preload("res://economy/scientist_rules.gd")
const SCIENTIST_DRAFT_RADIUS_ML: = ScientistRules.MAX_DRAFT_ERROR_ML
var scientist_meter: = ScientistMeter.new()
var scientist_overlay: ColorRect
var scientist_preview: = Label.new()
var scientist_open: = false
var scientist_order: = -1
var scientist_draft_ml: = 0
var washer_view := preload("res://gameplay/washer/washer_view.gd").new()
var _wash_input_wait := 0.0
const FirstWaterShift = preload("res://gameplay/first_water_shift.gd")
var _first_shift: = FirstWaterShift.new()
const TradeHud = preload("res://gameplay/trade_hud_v2.gd")
const GameHudArt = preload("res://gameplay/island_hud_surfaces.gd")
const IslandLobby = preload("res://gameplay/island_lobby_v2.gd")
const Worlds = preload("res://saves/world_catalog.gd")
var trade_hud: = TradeHud.new()
var crosshair: = Label.new()
var deckhands: = {}
var _remote_crew_before: = PackedInt64Array()
var _remote_crew_peer: = 0
var _remote_station_before:=PackedInt64Array()
var _remote_station_at:=Vector2.INF
var _remote_station_other:=Vector2.INF
var session: = Session.new()
const RoomTunnel = preload("res://network/room_tunnel.gd")
const ROOM_DEFAULT_GAME_PORT: = 24567
var _room_game_port: = ROOM_DEFAULT_GAME_PORT
var room_tunnel: = RoomTunnel.new()
var _room_role: = ""
var _room_host_slot: = 0
var _room_world_name: = ""
var _world_catalog: = Worlds.new()
var _room_resume: = false
var _room_trade: = true
var _room_session_active: = false
var _room_url: = ""
var trade_island: = TradeIsland.new()
var trade_vessel: = TradeVessel.new()
var pocket_compass: = PocketCompass.new()
var _compass_targets: = CompassTargets.new()
var _compass_scan_delay: = 0.0
var _compass_held: = false
var _hotbar_heading: = ""
var fallback_meshes: Array[MeshInstance3D] = []
var trade_shop: = TradeShop.new()
const IslandPlotPanel = preload("res://gameplay/land_plot_panel.gd")
var plot_panel: = IslandPlotPanel.new()
const Postcard = preload("res://economy/isle_photo_postcard.gd")
const PostcardHud = preload("res://gameplay/postcard_hud.gd")
const PostcardMarkers = preload("res://gameplay/postcard_island_markers.gd")
var postcard_hud: = PostcardHud.new()
var postcard_markers: = PostcardMarkers.new()
var _postcard_shutter_down: = false
var _postcard_pulse_elapsed: = 0.0
var freight_view:=preload("res://voyage/presenter.gd").new()
var view_camera: Camera3D
var main_sun: DirectionalLight3D
var _day_lighting: = DayLighting.new()
const IslandAudio = preload("res://gameplay/audio/island_audio.gd")
var island_audio: = IslandAudio.new()
var trade_active: = false
var yaw: = 0.0
var pitch: = -0.08
var classic_markers: Array[Label3D] = []
var trade_markers: Array[Label3D] = []
var world_view: Node3D
var displayed_water: = -1
var pump_label: Label3D
var actors: = {}
var lobby: = IslandLobby.new()
var message: = Label.new()
var hud: = Label.new()
var leave: = Button.new()
var classic_panel: PanelContainer
var trade_session_strip: PanelContainer
var trade_message: = Label.new()
var trade_message_until_ms: = 0
var session_panel_open: = false
const GameSettingsPanel = preload("res://gameplay/isle_settings_panel.gd")
var game_settings: = GameSettingsPanel.new()
var pause_settings: = Button.new()
var _exit_warning: AcceptDialog
var _close_accepted: = false
var _handles_system_close: = false
var _previous_auto_quit: = true
var _pre_exit_mouse_mode: = Input.MOUSE_MODE_VISIBLE

func _ready() -> void :

	if get_parent() == get_tree().root:
		_handles_system_close = true
		_previous_auto_quit = get_tree().auto_accept_quit
		get_tree().auto_accept_quit = false
		get_window().close_requested.connect(_on_game_window_close)
	add_child(island_audio)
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
	freight_view.session=session
	freight_view.main=self
	trade_island.add_child(freight_view)
	var ufo_view := preload("res://events/ufo/ufo_presenter.gd").new()
	ufo_view.session = session
	trade_island.add_child(ufo_view)
	trade_island.add_child(washer_view)
	island_audio.gull_position = trade_island.coast_gulls.sound_position
	trade_island.add_child(postcard_markers)
	trade_island.add_child(buyer_gift_fx)
	trade_island.add_child(tourist_photo_fx)
	for pos: Vector2 in Balance.BOOTHS:
		classic_markers.append(_marker(pos, "Кабинка"))
	classic_markers.append(_marker(Balance.SHOP, "Лавка"))
	classic_markers.append(_marker(Balance.DRAIN_INLET, "Слив · F"))
	pump_label = _marker(Balance.PUMP_SITE, "Построить насос")
	classic_markers.append(pump_label)
	trade_markers.append(_marker(Balance.TRADE_TANK, "Бак"))
	trade_markers.append(_marker(Balance.TRADE_SHOP, "Мастерская"))
	trade_markers[0].position.y = 1.5
	trade_markers[1].position.y = 2.12
	view_camera = Camera3D.new()
	add_child(view_camera)
	view_camera.add_child(trade_vessel)
	view_camera.add_child(pocket_compass)
	pocket_compass.set_equipped(false)
	pocket_compass.readout_changed.connect(_on_compass_readout)
	_reset_camera()
	main_sun = DirectionalLight3D.new()
	add_child(main_sun)
	main_sun.rotation_degrees = Vector3(-60, -35, 0)
	var layer: = CanvasLayer.new()
	add_child(layer)
	_build_session_ui(layer)
	_build_trade_hud(layer)
	layer.add_child(postcard_hud)
	session.postcard_notice.connect(postcard_hud.show_notice)

	layer.add_child(lobby)
	lobby.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lobby.create_requested.connect(_create_from_lobby)
	lobby.resume_requested.connect(_resume_from_lobby)
	lobby.join_requested.connect(_join_from_lobby)
	lobby.fullscreen_requested.connect(_toggle_fullscreen)
	lobby.settings_requested.connect(game_settings.open)
	add_child(room_tunnel)
	_room_url = OS.get_environment("EVREI_ROOM_URL").strip_edges()
	_room_game_port = clampi(int(ProjectSettings.get_setting("network/rooms/local_port", ROOM_DEFAULT_GAME_PORT)), 1, 65535)
	if _room_url.is_empty():
		_room_url = str(ProjectSettings.get_setting("network/rooms/relay_url", "")).strip_edges()
	lobby.set_room_available( not _room_url.is_empty(), "Сервис комнат ещё не настроен в этой сборке.")
	lobby.room_host_requested.connect(_create_code_room)
	lobby.room_join_requested.connect(_join_code_room)
	lobby.room_cancel_requested.connect(_cancel_code_room)
	room_tunnel.room_created.connect(_code_room_created)
	room_tunnel.tunnel_ready.connect(_code_room_ready)
	room_tunnel.tunnel_closed.connect(_code_room_closed)
	_refresh_lobby_slots()
	layer.add_child(trade_shop)
	trade_shop.setup(session)
	trade_shop.opened.connect( func():
		trade_vessel.set_station_use(true)
		pocket_compass.set_station_use(true)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)
	trade_shop.closed.connect( func():
		trade_vessel.set_station_use(false)
		pocket_compass.set_station_use(false)
		trade_island.set_harbor_work_surface(&"")
		if trade_active and not game_settings.visible:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	)
	_build_scientist_modal(layer)
	_build_plot_modal(layer)
	_setup_game_settings()


	for panel in [lobby, game_settings]:
		for control in panel.find_children("*", "BaseButton", true, false):
			if control.name != &"TestAudio": control.pressed.connect(island_audio.menu_press)
	session.status.connect(_show_session_status)
	session.buyer_gift_resolved.connect(_show_buyer_gift)
	session.tourist_photo_resolved.connect(_show_tourist_photo)
	session.changed.connect(_refresh)
	session.ferry_changed.connect(_refresh_ferry_snapshot)
	session.resident_market_changed.connect(_refresh_resident_market)
	session.set_resident_market_position_provider(trade_island.resident_market_point)
	_refresh()

func _build_plot_modal(layer: CanvasLayer) -> void :
	layer.add_child(plot_panel)
	plot_panel.opened.connect( func():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		session.move_local(Vector2.ZERO, 0.05)
		_refresh_trade_modal_display()
	)
	plot_panel.closed.connect( func():
		if trade_active and not lobby.visible and not _trade_modal_open():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_refresh_trade_modal_display()
	)
	plot_panel.action_requested.connect(_submit_plot_action)
	session.lot_result.connect(_on_plot_result)

func _trade_modal_open() -> bool:
	return game_settings.visible or trade_shop.visible or session_panel_open or scientist_open or plot_panel.visible

func _refresh_trade_modal_display() -> void :
	var visible_modal: = _trade_modal_open()
	trade_hud.set_modal_open( not trade_active or visible_modal)
	crosshair.visible = trade_active and not visible_modal and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

func _plot_quote_here(id: int) -> Dictionary:
	if not trade_active or session.peer == null or session.connecting:
		return {}
	var quote: = session.lot_quote(id)
	if not quote.is_empty():
		var local_position: Vector2 = session.positions.get(multiplayer.get_unique_id(), Vector2.INF)
		quote.in_range = session.lot_near(local_position) == id
	return quote

func _refresh_plots() -> void :
	if not trade_active or session.peer == null or lobby.visible:
		plot_panel.reset_session()
		return
	trade_island.update_plot_lots(session.plot_lots, session.survey_mask)
	if not plot_panel.visible:
		return
	var current: = _plot_quote_here(plot_panel.plot_id())
	if current.is_empty():
		plot_panel.invalidate("План участка пока недоступен.")
	else:
		plot_panel.refresh_quote(current)
		if not bool(current.in_range):
			plot_panel.invalidate("Подойдите к табличке участка, чтобы продолжить.")

func _submit_plot_action(id: int, kind: int, expected: int) -> void :
	var current: = _plot_quote_here(id)
	if current.is_empty() or not bool(current.in_range):
		plot_panel.apply_result(id, false, "Подойдите к табличке участка, чтобы продолжить.", current)
		return
	if int(current.revision) != expected:
		plot_panel.apply_result(id, false, "План уже изменился. Проверьте новую смету.", current)
		return

	session.lot_action_local(id, kind, expected)

func _on_plot_result(id: int, ok: bool, result: String) -> void :
	plot_panel.apply_result(id, ok, result, _plot_quote_here(id))

func _build_scientist_modal(layer: CanvasLayer) -> void :
	scientist_overlay = ColorRect.new()
	scientist_overlay.color = Color("#132a35b5")
	scientist_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(scientist_overlay)
	scientist_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center: = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scientist_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stack: = VBoxContainer.new()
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

func _open_scientist() -> void :
	var target: = session.trade_scientist_target_ml()
	if scientist_open or target <= 0 or session.tank_units < target - SCIENTIST_DRAFT_RADIUS_ML:
		return
	scientist_order = session.served_count

	scientist_draft_ml = target - SCIENTIST_DRAFT_RADIUS_ML
	scientist_open = true
	scientist_overlay.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_scientist()

func _close_scientist() -> void :
	if not scientist_open:
		return
	scientist_open = false
	scientist_order = -1
	scientist_overlay.hide()
	scientist_meter.clear()
	if trade_active and not _trade_modal_open():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _scientist_order_valid() -> bool:
	return scientist_open and trade_active and session.peer != null and session.served_count == scientist_order and session.trade_scientist_target_ml() > 0 and _near(session.positions.get(multiplayer.get_unique_id(), Vector2.INF), Balance.TRADE_REGISTER)

func _adjust_scientist(delta_ml: int) -> void :
	if not _scientist_order_valid():
		_close_scientist()
		return
	var target: = session.trade_scientist_target_ml()
	var lower: = target - SCIENTIST_DRAFT_RADIUS_ML
	var upper: = mini(target + SCIENTIST_DRAFT_RADIUS_ML, session.tank_units)
	if upper >= lower:
		scientist_draft_ml = clampi(scientist_draft_ml + delta_ml, lower, upper)
	_refresh_scientist()

func _refresh_scientist() -> void :
	if not scientist_open:
		return
	if not _scientist_order_valid():
		_close_scientist()
		return
	var target: = session.trade_scientist_target_ml()
	var lower: = target - SCIENTIST_DRAFT_RADIUS_ML
	var upper: = mini(target + SCIENTIST_DRAFT_RADIUS_ML, session.tank_units)
	var has_water: = lower <= upper
	if has_water:
		scientist_draft_ml = clampi(scientist_draft_ml, lower, upper)
	var payout: = session.trade_scientist_price_units(scientist_draft_ml)
	var fits_till: = payout + session.register_tokens <= session.trade_till_capacity()
	scientist_meter.set_measurement(scientist_draft_ml, target, 10)
	scientist_meter.set_confirmation_available(has_water and fits_till and payout > 0)
	if not has_water:
		scientist_preview.text = "В баке не хватает %s" % _volume(lower - session.tank_units)
	elif not fits_till:
		scientist_preview.text = "Касса не вместит %s жет. · Esc → F забрать выручку" % _tokens(payout)
	else:
		scientist_preview.text = "Оплата при подтверждении: %s жет. · Esc для выхода" % _tokens(payout)

func _confirm_scientist() -> void :
	if not _scientist_order_valid():
		_close_scientist()
		return
	var order: = scientist_order
	var draft: = scientist_draft_ml
	var payout: = session.trade_scientist_price_units(draft)
	if draft > session.tank_units or payout <= 0 or payout + session.register_tokens > session.trade_till_capacity():
		_refresh_scientist()
		return
	_close_scientist()
	session.scientist_pour_local(order, draft)

func _slot_store(slot_id: int) -> Session.WorldStore:
	return Session.WorldStore.new(_world_catalog.prefix(slot_id))

func _refresh_lobby_slots() -> void :
	var view: = _world_catalog.scan(Session.START_WATER)
	lobby.set_worlds(view.entries, view.next_id)

func _new_world_still_free(slot_id: int) -> bool:
	var view: = _world_catalog.scan(Session.START_WATER)
	if slot_id >= 0 and slot_id == int(view.next_id):
		return true
	lobby.set_worlds(view.entries, view.next_id)
	_show_session_status("Список островов изменился. Нажмите «Создать» ещё раз.")
	return false

func _start_new_world(slot_id: int, title: String, selected_port: int, trade: bool, room_only: = false) -> void :
	var storage: = _slot_store(slot_id)
	session.open(true, "", selected_port, storage, false, trade, room_only)
	if session.store == storage and session.peer != null and storage.occupied():
		if not _world_catalog.save_title(slot_id, title):
			_show_session_status("Мир сохранён. Имя не записалось: он будет виден под номером.")

func _create_from_lobby(slot_id: int, mode_id: int, selected_port: int) -> void :
	if _new_world_still_free(slot_id):
		_start_new_world(slot_id, lobby.pending_world_name, selected_port, mode_id == IslandLobby.TRADE)

func _resume_from_lobby(slot_id: int, selected_port: int) -> void :
	session.open(true, "", selected_port, _slot_store(slot_id), true, false)

func _join_from_lobby(ip: String, selected_port: int) -> void :
	session.open(false, ip, selected_port)

func _create_code_room(slot: int, trade: bool, resume: bool) -> void :
	if _room_url.is_empty() or not _room_role.is_empty() or session.peer:
		lobby.set_room_status("error", "Сейчас нельзя открыть новую комнату.")
		return
	if not resume and not _new_world_still_free(slot):
		lobby.set_room_status("error", "Список островов обновился. Создайте комнату ещё раз.")
		return
	_room_role = "host"
	_room_host_slot = slot
	_room_world_name = lobby.pending_world_name if not resume else ""
	_room_trade = trade
	_room_resume = resume
	lobby.set_room_status("connecting", "Создаём комнату…")
	if room_tunnel.create_room(_room_url, _room_game_port) != OK:
		_code_room_closed("Не удалось открыть сервис комнат.")

func _join_code_room(code: String) -> void :
	if _room_url.is_empty() or not _room_role.is_empty() or session.peer:
		return
	_room_role = "guest"
	lobby.set_room_status("connecting", "Входим в комнату…")
	if room_tunnel.join_room(_room_url, code) != OK:
		_code_room_closed("Не удалось подключиться к сервису комнат.")

func _code_room_created(code: String) -> void :
	if _room_role == "host":
		lobby.set_room_status("waiting", "Отправьте этот код второму игроку.", code)

func _code_room_ready(local_port: int) -> void :
	if _room_role.is_empty() or _room_session_active:
		return
	if _room_role == "host":
		if _room_resume:
			session.open(true, "", _room_game_port, _slot_store(_room_host_slot), true, false, true)
		elif _new_world_still_free(_room_host_slot):
			_start_new_world(_room_host_slot, _room_world_name, _room_game_port, _room_trade, true)
		else:
			_code_room_closed("Список островов обновился. Создайте комнату ещё раз.")
			return
	else:
		session.open(false, "127.0.0.1", local_port)
	if not session.peer:
		_code_room_closed("Не удалось запустить игровой сеанс комнаты.")
		return
	_room_session_active = true
	lobby.set_room_status("idle")

func _cancel_code_room() -> void :
	var had_session: = _room_session_active
	_reset_code_room()
	if had_session:
		session.close("Комната закрыта.")
	lobby.set_room_status("idle")

func _reset_code_room() -> void :
	_room_role = ""
	_room_world_name = ""
	_room_session_active = false
	room_tunnel.stop()

func _code_room_closed(reason: String) -> void :
	if _room_role.is_empty():
		return
	var had_session: = _room_session_active
	_reset_code_room()
	if had_session:
		session.close("")
	lobby.set_room_status("error", reason)

func _build_session_ui(layer: CanvasLayer) -> void :
	var layout: = Control.new()
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	classic_panel = PanelContainer.new()
	layout.add_child(classic_panel)
	classic_panel.position = Vector2(16, 16)
	GameHudArt.mount(classic_panel, "classic", 12, 8)
	message.add_theme_color_override("font_color", GameHudArt.MOSS)
	hud.add_theme_color_override("font_color", GameHudArt.INK)
	var classic_column: = VBoxContainer.new()
	classic_panel.add_child(classic_column)
	classic_column.add_child(message)
	classic_column.add_child(hud)
	var classic_leave: = Button.new()
	classic_leave.text = "Выйти из сеанса"
	_skin_session_button(classic_leave)
	classic_leave.pressed.connect( func(): session.close("Сеанс закрыт."))
	classic_column.add_child(classic_leave)
	var classic_settings: = Button.new()
	classic_settings.text = "Настройки · Esc"
	_skin_session_button(classic_settings)
	classic_settings.pressed.connect(game_settings.open)
	classic_column.add_child(classic_settings)
	trade_session_strip = PanelContainer.new()
	layout.add_child(trade_session_strip)
	trade_session_strip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	trade_session_strip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	trade_session_strip.offset_left = -102
	trade_session_strip.offset_right = 102
	trade_session_strip.offset_top = 18
	trade_session_strip.offset_bottom = 48
	trade_session_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	GameHudArt.mount(trade_session_strip, "notice", 10, 5)
	var column: = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trade_session_strip.add_child(column)
	trade_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	trade_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	trade_message.add_theme_font_size_override("font_size", 13)
	trade_message.add_theme_color_override("font_color", GameHudArt.INK)
	trade_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(trade_message)
	pause_settings.name = "PauseSettingsButton"
	pause_settings.text = "Настройки"
	_skin_session_button(pause_settings)
	pause_settings.pressed.connect(game_settings.open)
	column.add_child(pause_settings)
	leave.text = "Выйти из сеанса"
	_skin_session_button(leave)
	leave.pressed.connect( func(): session.close("Сеанс закрыт."))
	column.add_child(leave)

func _skin_session_button(button: Button) -> void :
	for state in ["normal", "hover", "pressed"]:
		var look: = GameHudArt.quiet_button()
		if state != "normal":
			look.bg_color = Color("#d6b384") if state == "pressed" else Color("#fff1d2")
		button.add_theme_stylebox_override(state, look)
	for role in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(role, GameHudArt.INK)

func _show_session_status(value: String) -> void :
	if _room_session_active and not session.peer:
		_reset_code_room()
		lobby.set_room_status("error" if not value.is_empty() else "idle", value)
	lobby.set_status(value)
	message.text = value
	trade_message.text = value
	trade_message_until_ms = Time.get_ticks_msec() + 3700
	if not value.is_empty() and not session.peer:
		lobby.set_waiting(false)

func _refresh_trade_session_strip() -> void :
	var show_session: = trade_active and not trade_shop.visible and session_panel_open
	var show_notice: = trade_active and not trade_shop.visible and not trade_message.text.is_empty() and Time.get_ticks_msec() < trade_message_until_ms
	trade_session_strip.visible = show_session or show_notice
	leave.visible = show_session
	pause_settings.visible = show_session
	trade_message.visible = show_notice

func _marker(pos: Vector2, title: String) -> Label3D:
	var label: = Label3D.new()
	label.text = title
	label.outline_size = 8
	label.outline_modulate = Color("#132934")
	label.no_depth_test = false
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(pos.x, 0.65, pos.y)
	add_child(label)
	return label

func _box(size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh_node: = MeshInstance3D.new()
	var box: = BoxMesh.new()
	box.size = size
	var mat: = StandardMaterial3D.new()
	mat.albedo_color = color
	box.material = mat
	mesh_node.mesh = box
	add_child(mesh_node)
	mesh_node.position = pos
	return mesh_node

func _reset_camera() -> void :
	view_camera.position = Vector3(0, 10, 10)
	view_camera.look_at(Vector3.ZERO)

func _refresh_resident_market() -> void :
	if trade_active:
		trade_island.update_resident_market(session.resident_market_tracks, session.resident_market_tickets)

func _refresh_ferry_snapshot() -> void :
	if trade_active:
		trade_island.update_ferry_snapshot(session.ferry_cycle, session.ferry_settled_recent)
		island_audio.observe_ferry(session.ferry_cycle, session.trade_sea_surface_y())

func _refresh() -> void :
	var local_id: = multiplayer.get_unique_id()
	var playing_trade: = session.trade_mode and session.positions.has(local_id)
	island_audio.set_active(playing_trade and session.peer != null and not session.connecting)
	if trade_active != playing_trade:
		trade_active = playing_trade
		if not trade_active:
			trade_island.reset_ferry_scene()
			trade_island.reset_harbor_transactions()
			_island_seen.clear()
			_island_note_until = 0
			_close_scientist()
		if trade_active:
			yaw = 0.0
			pitch = -0.18
			view_camera.fov = 83.0
			get_viewport().msaa_3d = Viewport.MSAA_2X
			view_camera.environment = trade_island.beach_environment
			LightProfile.configure_sun(main_sun)
			_day_lighting.reset()
			_day_lighting.update(trade_island, main_sun, session.visual_day_ms(), session.thirst_weather, 0.0, true)
			if not game_settings.visible:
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
	for label in trade_markers:
		var distance: = Vector2(label.position.x, label.position.z).distance_to(session.positions.get(local_id, Vector2.INF))
		label.visible = trade_active and not trade_shop.visible and distance > 3.0
	if not trade_active:
		trade_island.reset_market_buffer_observation()
	trade_island.visible = trade_active
	postcard_markers.apply_state(session.postcard_is_available(), session.postcard_mask())
	if not trade_active:
		trade_vessel.hide()
		if _compass_held: pocket_compass.clear_target()
		pocket_compass.set_equipped(false)
		_compass_held = false
		_hotbar_heading = ""
	if world_view:
		world_view.visible = not trade_active
	for mesh in fallback_meshes:
		mesh.visible = not trade_active
	if trade_active:
		_refresh_resident_market()
	var event_pending: = trade_active and (_kid_gift_pending() or _tourist_photo_pending())
	trade_island.set_event_guest(session.event_order_id if event_pending else -1, session.event_kind)
	trade_island.update_scientist_prop(trade_active and session.trade_scientist_target_ml() > 0)
	if trade_active:
		var net_bps: = _ocean_basis_points(session.ocean_used_km3)
		var held: int = session.tank_units + int(session.cargo[0]) + int(session.cargo[1]) + int(session.freight.ledger.cargo_ml)
		var confirmed: = OceanVolume.change_used(session.ocean_used_km3, session.ocean_used_ml, - held)
		trade_island.update_tourism(session.tourism, int(session.market.ad))
		trade_island.update_inhabitants(session.attractions, session.residents, session.resident_ship_level, session.resident_voyage_ms, session.spicy_stall_level)
		trade_island.update_resort(session.resort)
		trade_island.update_state(OCEAN_BPS - net_bps, OCEAN_BPS, session.tank_units, 
			session.tank_capacity(), session.served_count, session.trade_intro_enabled, 
			_ocean_basis_points(confirmed[0]), session.trade_queue_visible, 0.0, int(session.market.stall) > 0, 
			session.trade_sea_surface_y())
		trade_island.update_market(session.market)
		trade_island.update_equipment_levels(session.tank_level, session.register_level)
		trade_island.observe_market_buffer(session.market_pipe_ready_ml, session.served_count)
		trade_island.observe_harbor_transactions(session.register_tokens, session.tokens, session.served_count, session.tank_units)
		trade_island.update_isle_activities(session.survey_mask, session.courier_done, session.courier_remaining_ms > 0)
		trade_island.update_odd_orders(session.odd_orders, session.odd_remaining_ms)
		trade_island.update_ocean_progress_label("Из океана: " + _ocean_drawn(session.ocean_used_km3, session.ocean_used_ml))
		var quote: = session.trade_quote_ml() if session.trade_queue_visible > 0 else 0
		trade_island.update_checkout(
			Tourist.display_name(session.trade_buyer_index()) if quote > 0 else "Нет активного заказа", 
			_volume(quote) if quote > 0 else "—", 
			"%s / %s" % [_tokens(session.register_tokens), _tokens(session.trade_till_capacity())], 
			quote > 0 and session.register_tokens + session.trade_price_units() > session.trade_till_capacity())
		var photo_pending: = _tourist_photo_pending()
		var participants: = int(_already_in_photo(0)) + int(_already_in_photo(1))
		trade_island.update_photo_status(photo_pending, participants)
		if not photo_pending:
			trade_island.update_gift_prompt(_kid_gift_pending())
		var local_slot: = session.slot(local_id)
		var holding: = session.trade_holding_compass(local_slot)
		trade_vessel.visible = not holding
		if holding != _compass_held:
			_compass_scan_delay = 0.0
			_hotbar_heading = ""
			if not holding: pocket_compass.clear_target()
		_compass_held = holding
		pocket_compass.set_crew_slot(local_slot)
		pocket_compass.set_equipped(holding)
		trade_vessel.set_crew_slot(local_slot)
		trade_vessel.set_costume(session.costume_id(local_slot))
		pocket_compass.set_costume(session.costume_id(local_slot))
		trade_vessel.set_tool_contents(session.trade_tool_tier(local_slot), session.cargo[local_slot], session.trade_scoop_kit(local_slot), session.trade_carry_capacity(local_slot))
	pump_label.text = "Насос" if session.pump_built else "Построить насос · %d" % Balance.PUMP_PRICE
	if world_view and world_view.has_method("apply_pump_state"):
		world_view.call("apply_pump_state", session.pump_built, session.pump_built and session.water > 0)
	if world_view and not trade_active and session.water != displayed_water:
		displayed_water = session.water
		world_view.call("apply_ocean_state", session.water, Session.START_WATER)
	var admitted: = session.peer != null and session.positions.has(local_id)
	var in_lobby: = not admitted
	if in_lobby and not lobby.visible:
		_refresh_lobby_slots()
	lobby.visible = in_lobby
	var waiting_now: = in_lobby and session.peer != null
	lobby.set_waiting(waiting_now)
	classic_panel.visible = admitted and not trade_active
	hud.visible = classic_panel.visible
	_refresh_trade_session_strip()
	_refresh_scientist()
	_refresh_plots()
	_refresh_trade_modal_display()
	hud.text = "Океан осушён!" if session.water == 0 else "Осталось %d делений" % session.water
	if trade_active:
		_refresh_trade(local_id)
	elif hud.visible:
		var player: = session.slot(multiplayer.get_unique_id())
		var item: = "Кружка" if session.cups[player] else "Трубочка"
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
			var color: = Color("#ce572d") if id == 1 else Color("#385dc5")
			actors[id] = _box(Vector3(0.55, 1.4, 0.55), Vector3.ZERO, color)
		var pos: Vector2 = session.positions[id]
		actors[id].position = Vector3(pos.x, 0.7, pos.y)
		actors[id].visible = not trade_active
		if trade_active and id != local_id and not deckhands.has(id):
			var deckhand: = TradeAvatar.new()
			add_child(deckhand)
			deckhand.build(Color("#e3704f") if id == 1 else Color("#389b9a"))
			deckhand.position = Vector3(pos.x, session.actor_foot_y(id), pos.y)
			deckhands[id] = deckhand
	for id in deckhands.keys():
		if not trade_active or not session.positions.has(id):
			deckhands[id].queue_free()
			deckhands.erase(id)
	_refresh_remote_crew_loadout()
	island_audio.observe(session, local_id)

func _refresh_remote_crew_loadout() -> void :
	if not trade_active or deckhands.is_empty() or session.connecting:
		_remote_crew_before.clear()
		_remote_station_before.clear()
		_remote_station_at=Vector2.INF
		_remote_station_other=Vector2.INF
		_remote_crew_peer = 0
		return
	var actor_id: int = deckhands.keys()[0]
	var before_peer: = _remote_crew_peer
	_remote_crew_peer = actor_id
	var tier0: = session.trade_tool_tier(0)
	var tier1: = session.trade_tool_tier(1)
	var kit0: = session.trade_scoop_kit(0)
	var kit1: = session.trade_scoop_kit(1)
	var row: = PackedInt64Array([session.cargo[0], session.cargo[1], session.tank_units, 
		session.ocean_used_km3, session.ocean_used_ml, session.served_count, tier0, kit0, tier1, kit1])
	var slot: = session.slot(actor_id)
	var remote: Node3D = deckhands[actor_id]
	remote.set_costume(session.costume_id(slot))
	remote.set_remote_tool(tier0 if slot == 0 else tier1, kit0 if slot == 0 else kit1, 
		int(session.cargo[slot]), session.trade_carry_capacity(slot), session.trade_holding_compass(slot))
	var at: Vector2 = session.positions[actor_id]
	remote.align_landing_from_snapshot(Vector3(at.x, session.actor_foot_y(actor_id), at.y), 
		session.actor_airborne(actor_id), Session.OpenMap.foot_y)
	var local_at:Vector2=session.positions.get(multiplayer.get_unique_id(),Vector2.INF)
	var station_row:=PackedInt64Array([session.register_tokens,session.tokens,session.served_count,
		int(session.market.pressure),int(session.market.filter),int(session.market_pipe_complete()),
		int(session.market.ad),tier0,tier1,int(session.scoop_masks[0]),int(session.scoop_masks[1])])
	if before_peer == actor_id:
		var action: = RemoteCrewActions.compare(_remote_crew_before, row, slot)
		if action == RemoteCrewActions.SCOOP:


			var wet_probe: = session.trade_intake_probe(at, slot)
			var wet: Vector3 = wet_probe.get("target", Vector3.INF)
			var aim: = Vector2(wet.x, wet.z) if bool(wet_probe.get("ok", false)) and wet.is_finite() else Vector2.INF
			remote.show_confirmed_action(action, aim)
		elif action == RemoteCrewActions.POUR:
			remote.show_confirmed_action(action, Balance.TRADE_TANK)
		elif action==RemoteCrewActions.NONE:
			var kind:=RemoteCrewActions.station(_remote_station_before,station_row,slot)
			var site:=Vector2.INF
			var radius:float=Balance.TRADE_INTERACT_RADIUS
			match kind:
				RemoteCrewActions.COUNTER: site=Balance.TRADE_REGISTER
				RemoteCrewActions.SHOP: site=Balance.TRADE_SHOP
				RemoteCrewActions.TERMINAL:
					site=Tourism.AD_TERMINAL_SITE
					radius=Tourism.AD_TERMINAL_RADIUS
				RemoteCrewActions.VALVE:
					site=session.market_work_position()
					radius=Session.PIPE_TOUCH_RADIUS
			if kind!=RemoteCrewActions.NONE and RemoteCrewActions.isolated_actor(at,local_at,_remote_station_at,_remote_station_other,site,radius):
				remote.show_confirmed_action(kind,site)
	_remote_station_before=station_row
	_remote_station_at=at
	_remote_station_other=local_at
	_remote_crew_before = row

func _build_trade_hud(layer: CanvasLayer) -> void :
	var overlay: = Control.new()
	layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(trade_hud)
	overlay.add_child(crosshair)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.text = "•"
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crosshair.add_theme_font_size_override("font_size", 16)
	crosshair.add_theme_color_override("font_outline_color", GameHudArt.INK)
	crosshair.add_theme_constant_override("outline_size", 4)
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	crosshair.offset_left = -16
	crosshair.offset_right = 16
	crosshair.offset_top = -14
	crosshair.offset_bottom = 14


func _fixed(units: int, step: int, decimals: int) -> String:
	@warning_ignore("integer_division")
	var whole: = units / step
	var remainder: = units % step
	if remainder == 0:
		return str(whole)
	var tail: = str(remainder).pad_zeros(decimals)
	while tail.ends_with("0"):
		tail = tail.left(tail.length() - 1)
	return "%d,%s" % [whole, tail]

func _volume(ml: int) -> String:
	return "%s л" % _fixed(ml, 1000, 3)


func _ocean_basis_points(used_km3: int) -> int:
	@warning_ignore("integer_division")
	return clampi(used_km3 * OCEAN_BPS / OceanVolume.TOTAL_KM3, 0, OCEAN_BPS)

func _group_integer(number: int) -> String:
	var digits: = str(number)
	var output: = ""
	for index in digits.length():
		if index > 0 and (digits.length() - index) % 3 == 0:
			output += " "
		output += digits[index]
	return output


func _ocean_drawn(km3: int, ml: int) -> String:
	var output: = ""
	if km3 > 0:
		output = "%s км³" % _group_integer(km3)
	if ml > 0 or km3 == 0:
		var pieces: = _fixed(ml, 1000, 3).split(",", false, 1)
		var litres: = _group_integer(pieces[0].to_int())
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

func _show_tourist_photo(participants: int) -> void :
	if not trade_active or participants <= 0:
		return
	var spot: = trade_island.checkout_world_point(Vector3(0.55, 1.24, 0.37))
	if trade_island.has_method(&"tourist_photo_flash_position"):
		spot = trade_island.call(&"tourist_photo_flash_position")
	tourist_photo_fx.play(spot)

func _kid_gift_pending() -> bool:
	return session.event_kind == BuyerEvents.EventKind.KID_GIFT and session.event_order_id >= 0 and session.event_remaining_ms > 0

func _kid_gift_block_reason() -> String:
	if session.tank_units < TradeRules.COCONUT_ML:
		return "Для подарка нужно ещё %s в баке" % _volume(TradeRules.COCONUT_ML - session.tank_units)

	if session.trade_available_ml() < 2 * TradeRules.COCONUT_ML:
		return "Оставьте воду для следующего заказа"
	return ""

func _show_buyer_gift(outcome: int) -> void :
	if not trade_active:
		return
	var visual: = ""
	match outcome:
		BuyerEvents.GiftOutcome.HAPPY_EXIT: visual = "gift"
		BuyerEvents.GiftOutcome.PARENTS: visual = "parents"
		BuyerEvents.GiftOutcome.FOUND_TOKEN: visual = "paid"
		BuyerEvents.GiftOutcome.SPLASH: visual = "splash"
	if not visual.is_empty():
		var origin: = trade_island.checkout_world_point(Vector3(0.45, 0.99, 0.4))
		buyer_gift_fx.play(origin, visual)

var _island_seen: = {}
var _island_note: = ""
var _island_note_until: = 0

func _island_observation(pos: Vector2) -> String:
	var stamp: = Time.get_ticks_msec()
	var first: = IslandRegions.observe(pos, _island_seen)
	if not first.is_empty():
		_island_seen[first.id] = true
		_island_note = "%s · %s" % [first.title, first.text]
		_island_note_until = stamp + 7800
	return _island_note if stamp < _island_note_until else ""

func _refresh_trade(id: int) -> void :
	var player: = session.slot(id)
	var pos: Vector2 = session.positions[id]
	trade_island.update_open_event(session.island_event, pos)
	var filled: int = session.cargo[player]
	var max_load: int = session.trade_carry_capacity(player)
	var tank_max: = session.tank_capacity()
	var quote: = session.trade_quote_ml() if session.trade_queue_visible > 0 else 0
	var price: = session.trade_price_units()
	var till_max: = session.trade_till_capacity()
	var shortage: = maxi(0, quote - session.tank_units)
	var till_full: = quote > 0 and session.register_tokens + price > till_max
	var ocean_can_draw: = session.trade_ocean_can_draw()
	var shore: = session.trade_intake_probe(pos, player)
	var can_fill: = bool(shore.ok) and session.trade_can_fill(player)
	var can_pour: = session.trade_can_pour(player)
	var can_sell: = quote > 0 and shortage == 0 and not till_full and session.trade_head_ready()
	var can_collect: = session.register_tokens > 0
	var near_register: = _near(pos, Balance.TRADE_REGISTER)
	var scientist_target: = session.trade_scientist_target_ml()
	var scientist_can_open: = near_register and scientist_target > 0 and session.tank_units >= scientist_target - SCIENTIST_DRAFT_RADIUS_ML
	var photo_pending: = _tourist_photo_pending()
	var photo_can_join: = photo_pending and near_register and not _already_in_photo(player)
	var available: = PackedStringArray()
	var postcard_site: = _postcard_site_here()
	if postcard_site >= 0 and not Postcard.has_shot(session.postcard_mask(), postcard_site):
		available.append("C · Снять открытку")
	if session.lot_near(pos) >= 0:
		available.append("E · План участка")
	var odd: = OddOrderText.present(pos, Vector2( - sin(yaw), - cos(yaw)), filled, 
		int(session.odd_orders.bulk_ml), bool(session.odd_orders.timed_done), session.odd_remaining_ms, session.buckets.has(true))
	available.append_array(odd.actions)
	if _near(pos, Tourism.AD_TERMINAL_SITE, Tourism.AD_TERMINAL_RADIUS):
		available.append("L · Ноутбук")
	var island_action: Dictionary = session.isle_interaction_at(pos)
	if not island_action.is_empty():
		available.append(String(island_action.prompt))
	var activity_text: = ""
	if session.buckets.has(true):
		if session.courier_remaining_ms > 0:
			var destination: = IsleActivities.courier_destination(session.courier_done)
			var region: = int(IsleActivities.COURIER_SURVEY_INDICES[session.courier_done])
			var facing: = Vector2( - sin(yaw), - cos(yaw))
			activity_text = "Посылка: %s · %d с · %s" % [IsleActivities.DISTRICT_NAMES[region], ceili(session.courier_remaining_ms / 1000.0), IsleActivities.direction_hint(pos, destination, facing)]
		elif pos.distance_to(IsleActivities.COURIER_ORIGIN) < 3.2:
			if session.courier_done < IsleActivities.COURIER_REWARDS.size():
				var district: = int(IsleActivities.COURIER_SURVEY_INDICES[session.courier_done])
				activity_text = "Курьер: %s · %d жет. · %d/%d" % [IsleActivities.DISTRICT_NAMES[district], IsleActivities.COURIER_REWARDS[session.courier_done], session.courier_done, IsleActivities.COURIER_REWARDS.size()]
			else:
				activity_text = "Курьер: все три рейса выполнены"
		elif pos.y > 20.0:
			activity_text = "Вехи острова: %d / %d" % [IsleActivities.survey_count(session.survey_mask), IsleActivities.SURVEYS.size()]
	if session.postcard_is_available() and pos.distance_to(IsleActivities.SURVEYS[2]) < 22.0 and session.courier_remaining_ms <= 0:
		activity_text = "%s · %d из %d" % [Postcard.TITLE, Postcard.capture_count(session.postcard_mask()), Postcard.SITE_COUNT]
	var gift_prompt: = ""
	var waiting_customer: = session.trade_queue_visible == 0 and session.trade_available_ml() > 0
	var gift_available: = false
	if can_fill:
		available.append("E · Долить у кромки" if filled > 0 else ("E · Набрать шлангом" if session.trade_scoop_kit(player) == ScoopGear.HOSE else "E · Зачерпнуть у кромки"))
	if bool(shore.ok) and session.trade_can_recover_guest_water():
		available.append("F · Вылить остаток напарника в океан")
	if session.trade_holding_compass(player) and ((bool(shore.ok) and filled < max_load) or (_near(pos, Balance.TRADE_TANK) and filled > 0)):
		available.append("1–5 · Возьмите ёмкость")
	if _near(pos, Balance.TRADE_TANK) and can_pour:
		available.append("E · Перелить воду")
	if near_register:
		if scientist_can_open:
			available.append("T · Точный налив")
		if _kid_gift_pending():
			var reason: = _kid_gift_block_reason()
			gift_available = reason.is_empty()
			gift_prompt = "G · Подарить ребёнку %s" % _volume(TradeRules.COCONUT_ML) if gift_available else reason
		if can_sell:
			available.append("E · Продать %s" % _volume(quote))
		if can_collect:
			available.append("F · Забрать %s жет." % _tokens(session.register_tokens))
	if _near(pos, Balance.TRADE_SHOP):
		available.append("E · Открыть мастерскую")
	var pipe_target: = session.market_work_position()
	if pipe_target.is_finite() and pos.distance_to(pipe_target) <= Session.PIPE_TOUCH_RADIUS:
		if session.market_pipe_complete():
			if int(session.market.pressure) < 100:
				available.append("P · Промыть водопровод")
		else:
			var pipe_cost: = session.market_work_cost()
			if session.tokens >= pipe_cost * TradeRules.SUBUNITS_PER_TOKEN:
				available.append("P · Поставить трубу · %d жет." % pipe_cost)
	var goal: = "Подойдите к воде на любом доступном берегу"
	var shore_guidance: = ""
	if session.freight.aboard(id):goal = ""
	if not session.freight.aboard(id) and (Session.ShoreIntake.on_approach(pos) or shore.reason == Session.ShoreIntake.RESULT_DRY or shore.reason == Session.ShoreIntake.RESULT_ACCESS or shore.reason == Session.ShoreIntake.RESULT_AIR) and session.trade_can_fill(player):
		match StringName(shore.reason):
			Session.ShoreIntake.RESULT_DRY:
				shore_guidance = "Здесь сухо. Спуститесь до самой воды"
			Session.ShoreIntake.RESULT_POSITION:
				shore_guidance = "Спуститесь к линии воды на любом доступном берегу"
			Session.ShoreIntake.RESULT_AIR:
				shore_guidance = "Сначала встаньте на берег"
			Session.ShoreIntake.RESULT_ACCESS:
				shore_guidance = "К воде · спуститесь по свободному песку"
	var first_bucket_cost: = int(TradeRules.TOOL_PRICES[0])
	var first_bucket_ready: = Balance.TradeBase.in_start_base(pos) and session.trade_tool_tier(player) == 0\
	and session.tank_level >= int(TradeRules.TOOL_REQUIRED_TANK[0])\
	and session.tokens >= first_bucket_cost * TradeRules.SUBUNITS_PER_TOKEN
	if till_full and can_collect:
		goal = "Касса · заберите выручку, чтобы освободить место"
	elif can_sell:
		goal = "Касса · обслужите покупателя"
	elif can_pour:
		goal = "Бак · перелейте воду"
	elif can_collect:
		goal = "Касса · заберите выручку"
	elif first_bucket_ready:
		goal = "Мастерская · купи ведро за %d жет." % first_bucket_cost
	elif not ocean_can_draw:
		goal = "Мировой океан осушён"
	var kit: = session.trade_scoop_kit(player)
	var item: String = TradeRules.TOOL_NAMES[session.trade_tool_tier(player)] if kit == ScoopGear.BASE else ScoopGear.NAMES[kit]
	var buyer: = Tourist.display_name(session.trade_buyer_index()) if quote > 0 else "Нет активного заказа"
	var price_line: = ""
	if quote > 0:
		var base_quote: = quote * TradeRules.PRICE_PER_ML
		price_line = "%s жет." % _tokens(base_quote)
		if price > base_quote:
			price_line += " + %s жет. от Вики" % _tokens(price - base_quote)
	var hint_lines: = PackedStringArray()
	if near_register and not session.residents.is_empty():
		var urge: = SpicyFood.arrival_bonus_percent(session.thirst_weather, session.spicy_stall_level)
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
		var photo_count: = int(_already_in_photo(0)) + int(_already_in_photo(1))
		var join_text: = "R · В кадр" if photo_can_join else ("Вы в кадре" if _already_in_photo(player) else "Фотография · подойдите к кассе")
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
	if available.is_empty() and hint_lines.is_empty() and near_register and shortage > 0 and not first_bucket_ready:
		hint_lines.append("Недостающий объём указан в заказе")
	if available.is_empty() and hint_lines.is_empty() and pos.length_squared() > 36.0:
		var note: = _island_observation(pos)
		if not note.is_empty():
			hint_lines.append(note)
	if not shore_guidance.is_empty() and available.is_empty():
		if hint_lines.is_empty():
			goal = shore_guidance
		else:
			hint_lines.insert(0, shore_guidance)

	var intro: = {}
	if activity_text.is_empty():
		intro = _first_shift.guide(session, player, pos, Vector2( - sin(yaw), - cos(yaw)), can_fill, can_sell, can_pour, till_full)
	if not intro.is_empty():
		activity_text = String(intro.line)


		if shore_guidance.is_empty():
			goal = ""
	var actionable: = gift_available or photo_can_join or not available.is_empty()
	trade_hud.apply_state({
		"buyer": buyer, 
		"activity_text": activity_text, 
		"activity_title": intro.get("title", "ДЕЛА НА ОСТРОВЕ"), 
		"intro_stage": intro.get("stage", ""), 
		"quote": _volume(quote) if quote > 0 else "", 
		"price": price_line, 
		"shortage": "В баке не хватает %s" % _volume(shortage) if quote > 0 and shortage > 0 else "", 
		"target": "Цель: %s км³" % _group_integer(OceanVolume.TOTAL_KM3), 
		"extracted": _ocean_drawn(session.ocean_used_km3, session.ocean_used_ml), 
		"vessel": "Карманный компас" if session.trade_holding_compass(player) else item, 
		"cargo": "%s / %s" % [_volume(filled), _volume(max_load)], 
		"tank": "%s / %s" % [_volume(session.tank_units), _volume(tank_max)], 
		"tank_ratio": float(session.tank_units) / maxf(1.0, tank_max), 
		"till": "%s / %s жет." % [_tokens(session.register_tokens), _tokens(till_max)], 
		"till_ratio": float(session.register_tokens) / maxf(1.0, till_max), 
		"wallet": "%s жет." % _tokens(session.tokens), 
		"prompt": goal if available.is_empty() and hint_lines.is_empty() else "  /  ".join(available), 
		"hint": "\n".join(hint_lines), 
		"actionable": actionable, 
		"photo_clear_center": photo_pending, 
	})
	_render_handbar(player)
	crosshair.modulate = Color("#ffdf9a") if actionable else Color("#fafffa")

func _render_handbar(seat: int) -> void :
	trade_hud.apply_hotbar(session.hand_slots(seat), session.hand_active_slot(seat), session.trade_tool_tier(seat), _hotbar_heading if _compass_held else "")

func _on_compass_readout(line: String) -> void :
	if not trade_active or not _compass_held or _hotbar_heading == line: return
	_hotbar_heading = line
	_render_handbar(session.slot(multiplayer.get_unique_id()))

func _tick_compass(pos: Vector2, delta: float) -> void :
	if not _compass_held or _trade_modal_open(): return
	_compass_scan_delay -= delta
	if _compass_scan_delay > 0: return
	_compass_scan_delay = 0.2
	if session.freight.aboard(multiplayer.get_unique_id()):
		var boat=session.freight
		var waypoint:Vector2=boat.Routes.navigation_goal(boat.ledger,boat.boat)
		var title:String="Обход парома"
		if waypoint.is_equal_approx(boat.Routes.HOME):title="Грузовой причал"
		elif int(boat.ledger.phase)==boat.Routes.LOADED and waypoint.is_equal_approx(boat.Routes.port(boat.ledger).dock):title=boat.Routes.port(boat.ledger).name
		pocket_compass.set_target(waypoint,title,pos.distance_to(waypoint))
		return
	var target: = _compass_targets.resolve(session, session.slot(multiplayer.get_unique_id()), pos)
	if target.is_empty():
		pocket_compass.clear_target()
		return
	pocket_compass.set_target(target.waypoint, target.title, target.distance)

func _physics_process(delta: float) -> void :
	var x: = int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A))
	var z: = int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
	var direction: = Vector2(x, z)
	if trade_active:
		direction = direction.rotated( - yaw) if not _trade_modal_open() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Vector2.ZERO
	elif game_settings.visible:
		direction = Vector2.ZERO
	session.move_local(direction, delta)
	if trade_active and session.positions.has(multiplayer.get_unique_id()):
		_day_lighting.update(trade_island, main_sun, session.visual_day_ms(), session.thirst_weather, delta)
		trade_island.observe_market_buffer(session.market_pipe_ready_ml, session.served_count)
		var pos: Vector2 = session.positions[multiplayer.get_unique_id()]
		view_camera.position = view_camera.position.lerp(Vector3(pos.x, 1.65 + session.actor_foot_y(multiplayer.get_unique_id()), pos.y), 1.0 - exp(-24.0 * delta))
		view_camera.rotation = Vector3(pitch, yaw, 0.0)
		var allow_wash := not _trade_modal_open() and not lobby.visible and get_window().has_focus() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		_tick_register_washer(pos,delta,allow_wash,Input.is_physical_key_pressed(KEY_Q))
		trade_island.coast_gulls.washer_flight = session.washer.fly_left
		trade_island.coast_gulls.follow_world_clock(session.visual_day_ms())
		island_audio.tick(session, multiplayer.get_unique_id(), pos, delta, not _trade_modal_open())
		_tick_compass(pos, delta)
	_drive_postcard(delta)
	_update_remote_crew_pose(delta)
	_refresh_trade_modal_display()
	_refresh_trade_session_strip()

func _tick_register_washer(pos: Vector2, delta: float, allow_wash: bool, q_held: bool) -> void:
	washer_view.visible = session.washer_available()
	if washer_view.visible:
		washer_view.update_world(session,view_camera,pos,allow_wash)
		var aimed := session.washer_facing(pos,session.actor_foot_y(multiplayer.get_unique_id()),-view_camera.global_basis.z)
		if (allow_wash and aimed and Session.Washer.at_station(pos) and session.washer_operator_ready(multiplayer.get_unique_id())
			and session.washer.layers>0 and session.tank_units-session.trade_quote_ml()>=Session.Washer.DOSE_ML
			and q_held):
			_wash_input_wait -= delta
			if _wash_input_wait <= 0.0:
				_wash_input_wait = .11
				session.washer_trigger_local(-view_camera.global_basis.z)
		else: _wash_input_wait=0.0
	else:
		_wash_input_wait=0.0

func _update_remote_crew_pose(delta: float) -> void :
	for id in deckhands:
		if session.positions.has(id):
			var remote: Vector2 = session.positions[id]
			if session.freight.aboard(id):
				# Deck motion is not a step; use the same rendered hull transform.
				# The avatar's local gait sees zero displacement and settles naturally.
				var local_seat:=Vector3(.29,.36,.10) if id==session.freight.helm else Vector3(-.30,.36,-.29)
				var target:Vector3=freight_view.boat.to_global(local_seat)
				deckhands[id].global_position=target
				deckhands[id].rotation.y=freight_view.boat.global_rotation.y
				# Visual-only wheel contact; seat and boat movement remain host-authoritative.
				deckhands[id].set_helm_targets(freight_view.helm_grip_targets() if id==session.freight.helm else PackedVector3Array())
				deckhands[id].follow(target,delta,false)
				continue
			deckhands[id].set_helm_targets(PackedVector3Array())
			deckhands[id].follow(Vector3(remote.x, session.actor_foot_y(id), remote.y), delta, 
				session.actor_airborne(id), Session.OpenMap.foot_y)

func _postcard_site_here() -> int:
	if not session.postcard_is_available():
		return -1
	var id: = multiplayer.get_unique_id()
	return Postcard.marker_near(session.positions.get(id, Vector2.INF))

func _stop_postcard() -> void :
	if _postcard_shutter_down:
		session.postcard_release_local()
	_postcard_shutter_down = false
	_postcard_pulse_elapsed = 0.0

func _drive_postcard(delta: float) -> void :
	var enabled: = session.postcard_is_available() and trade_active and not lobby.visible and not _trade_modal_open()
	var site: = _postcard_site_here() if enabled else -1
	var mask: = session.postcard_mask()
	if site < 0 or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or Postcard.has_shot(mask, site):
		_stop_postcard()
	var lens: = {}
	if site >= 0:
		var look: = - view_camera.global_basis.z
		lens = Postcard.focus(site, view_camera.global_position, look)
		var framed_subject: Vector3 = lens.get("target", Vector3.INF)
		if framed_subject.is_finite() and not view_camera.is_position_behind(framed_subject):
			lens["screen_target"] = view_camera.unproject_position(framed_subject)
		if _postcard_shutter_down:
			_postcard_pulse_elapsed += delta
			if _postcard_pulse_elapsed >= 0.095:
				_postcard_pulse_elapsed = 0.0

				session.postcard_sample_local(site, look)
	postcard_hud.present(enabled, site, session.postcard_mask(), lens, 
		_postcard_shutter_down, session.postcard_progress_local(site))
	trade_hud.set_viewfinder_visible(postcard_hud.visible)

func _exit_tree() -> void :
	if _handles_system_close:
		get_window().close_requested.disconnect(_on_game_window_close)
		get_tree().auto_accept_quit = _previous_auto_quit
		_handles_system_close = false

func _on_game_window_close() -> void :
	if _close_accepted or (is_instance_valid(_exit_warning) and _exit_warning.visible):
		return


	if session.store != null and not session._save_session_world():
		if not is_instance_valid(_exit_warning):
			_exit_warning = AcceptDialog.new()
			_exit_warning.title = "Остров не сохранён"
			_exit_warning.dialog_text = "Не удалось записать последнее сохранение. Можно вернуться в игру и попробовать ещё раз."
			_exit_warning.ok_button_text = "Вернуться в игру"
			_exit_warning.exclusive = true
			_exit_warning.add_button("Выйти без сохранения", false, &"discard")
			_exit_warning.custom_action.connect( func(action: StringName) -> void :
				if action == &"discard":
					_close_accepted = true
					_finish_game_close())
			_exit_warning.visibility_changed.connect( func() -> void :
				if not _exit_warning.visible and not _close_accepted:
					Input.mouse_mode = _pre_exit_mouse_mode)
			add_child(_exit_warning)
		_pre_exit_mouse_mode = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_exit_warning.popup_centered()
		_exit_warning.get_ok_button().grab_focus()
		return
	_close_accepted = true
	_finish_game_close()

func _finish_game_close() -> void:
	# The save/discard decision belongs to _on_game_window_close. Stop game
	# updates now so emitters cannot restart; Godot's audio mixer releases
	# active playbacks on a background cycle rather than synchronously.
	process_mode = Node.PROCESS_MODE_DISABLED
	_stop_audio_for_close(self)
	var tree := get_tree()
	# Ignore any new inbound work after the final save has been accepted.
	tree.multiplayer_poll = false
	await tree.create_timer(.16, true, false, true).timeout
	if is_inside_tree():
		tree.quit()

func _stop_audio_for_close(node: Node) -> void:
	if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D:
		node.stop()
		node.stream = null
	for child: Node in node.get_children():
		_stop_audio_for_close(child)

func _notification(what: int) -> void :
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and is_instance_valid(session):
		_stop_postcard()

func _setup_game_settings() -> void :
	var overlay: = CanvasLayer.new()
	overlay.layer = 10
	add_child(overlay)
	overlay.add_child(game_settings)
	game_settings.display_changed.connect(lobby.set_fullscreen_label)
	lobby.set_fullscreen_label(game_settings.fullscreen_active())
	game_settings.opened.connect( func() -> void :
		_stop_postcard()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		session.move_local(Vector2.ZERO, 0.05)
		_refresh_trade_modal_display())
	game_settings.closed.connect( func() -> void :
		if trade_active and not lobby.visible and not _trade_modal_open():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_refresh_trade_modal_display())

func _toggle_fullscreen() -> void :
	game_settings.toggle_fullscreen()

func _input(event: InputEvent) -> void :
	if game_settings.visible:
		if event is InputEventKey and event.pressed:
			if not event.echo and event.physical_keycode in [KEY_ESCAPE, KEY_F11]:
				if event.physical_keycode == KEY_ESCAPE:
					game_settings.escape()
				else:
					game_settings.toggle_fullscreen()
				get_viewport().set_input_as_handled()
			elif event.physical_keycode == KEY_TAB:
				game_settings.cycle_tab(event.shift_pressed)
				get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.physical_keycode == KEY_C:
		if not event.pressed and _postcard_shutter_down:
			_stop_postcard()
			get_viewport().set_input_as_handled()
			return
		var site: = _postcard_site_here()
		if event.pressed and not event.echo and trade_active and not lobby.visible and not _trade_modal_open() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and site >= 0 and not Postcard.has_shot(session.postcard_mask(), site):
			_postcard_shutter_down = true
			_postcard_pulse_elapsed = 0.1
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F11:
		get_viewport().set_input_as_handled()
		_toggle_fullscreen()
		return

	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE:
		if trade_active and not lobby.visible and not _trade_modal_open() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			session.jump_local()
			get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void :
	if not trade_active or _trade_modal_open():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw = wrapf(yaw - event.relative.x * game_settings.mouse_radians(), - PI, PI)
		pitch = clampf(pitch - event.relative.y * game_settings.mouse_radians(), -1.35, 1.35)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED



func _dispatch_hand_key(event: InputEventKey, captured: bool) -> bool:
	var wanted: = HandInput.index_for(event)
	if wanted < 0 or not captured or not trade_active or lobby.visible or _trade_modal_open(): return false
	if is_instance_valid(_exit_warning) and _exit_warning.visible: return false
	if trade_vessel.hand_action_busy() or _postcard_shutter_down:
		_show_session_status("Сначала закончите текущее действие.")
		return true
	var seat: = session.slot(multiplayer.get_unique_id())


	if wanted > 0:
		var list: = session.hand_slots(seat)
		if list[wanted - 1] == 0:
			_show_session_status("Ячейка %d пуста. Назначьте предмет в мастерской." % wanted)
			return true
		if int(session.cargo[seat]) > 0 and int(list[wanted - 1]) != 1 + session.trade_scoop_kit(seat):
			_show_session_status("Сначала перелейте воду из текущей ёмкости.")
			return true
	session.hand_slot_local(wanted)
	return true

func _unhandled_key_input(event: InputEvent) -> void :
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if game_settings.visible or plot_panel.visible:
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
				pause_settings.grab_focus()
			else:
				pause_settings.release_focus()
				leave.release_focus()
			get_viewport().set_input_as_handled()
			return
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		if not _trade_modal_open() and event.physical_keycode in [KEY_B,KEY_Y,KEY_Z,KEY_X,KEY_BACKSPACE]:
			var id:=multiplayer.get_unique_id()
			var c=session.freight
			if c.aboard(id) or c._board_reach(id):
				var cmd:StringName=&"trade"
				match event.physical_keycode:
					KEY_Y:cmd=&"land" if c.aboard(id) else &"board"
					KEY_BACKSPACE:cmd=&"unload"
					KEY_Z:cmd=&"bell"
					KEY_X:cmd=&"lamp"
				c.local(cmd)
				get_viewport().set_input_as_handled()
				return
		if session.freight.aboard(multiplayer.get_unique_id()) and event.physical_keycode in [KEY_E,KEY_F,KEY_T,KEY_R,KEY_H,KEY_G,KEY_J,KEY_K,KEY_V,KEY_P,KEY_L]:
			get_viewport().set_input_as_handled()
			return
		if _dispatch_hand_key(event, Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
			get_viewport().set_input_as_handled()
			return
		var pos: Vector2 = session.positions.get(multiplayer.get_unique_id(), Vector2.INF)
		if event.physical_keycode == KEY_E:
			var id: = session.lot_near(pos)
			if id >= 0:

				get_viewport().set_input_as_handled()
				var current: = _plot_quote_here(id)
				if current.is_empty() or not bool(current.in_range):
					_show_session_status("План участка пока недоступен.")
				else:
					plot_panel.open_quote(current)
				return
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
			var target: = session.market_work_position()
			if target.is_finite() and pos.distance_to(target) <= Session.PIPE_TOUCH_RADIUS:
				session.market_work_local(int(session.market.built))
				get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_L and _near(pos, Tourism.AD_TERMINAL_SITE, Tourism.AD_TERMINAL_RADIUS):
			trade_shop.open_laptop()
			if trade_shop.visible:
				trade_island.set_harbor_work_surface(&"laptop")
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_E and _near(pos, Balance.TRADE_SHOP):
			trade_shop.show_shop()
			if trade_shop.visible:
				trade_island.set_harbor_work_surface(&"workshop")
			get_viewport().set_input_as_handled()
			return
	if not trade_active and event.physical_keycode == KEY_ESCAPE:
		game_settings.open()
		get_viewport().set_input_as_handled()
		return
	if event.physical_keycode in [KEY_E, KEY_F]:
		session.interact_local(event.physical_keycode == KEY_F)
