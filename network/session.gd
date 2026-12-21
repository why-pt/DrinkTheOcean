extends Node

signal changed
signal status(message: String)
signal buyer_gift_resolved(outcome: int)
signal tourist_photo_resolved(participants: int)
signal scientist_pour_resolved(target_ml: int, poured_ml: int, payout_units: int)

const START_WATER := 1000
const DRINK_AT := Vector2(0, -2)
const LIMIT := Vector2(5, 3)
const OpenMap = preload("res://gameplay/open_map.gd")
const IslandRegions = preload("res://gameplay/island_region_logic.gd")
const IslandEvents = preload("res://gameplay/island_events.gd")
const ISLAND_EVENT_SITES := {1: Vector2(4.05, -5.70), 2: Vector2(13.45, 4.55), 3: Vector2(-14.65, -8.80)}
const Balance = preload("res://economy/balance.gd")
const WorldStore = preload("res://saves/world_store.gd")
const Profile = preload("res://saves/player_profile.gd")
const TradeRules = preload("res://economy/trade_rules.gd")
const BuyerEventRules = preload("res://economy/buyer_event_rules.gd")
const OceanVolume = preload("res://economy/ocean_volume.gd")
const BuyerArrivalRules = preload("res://economy/buyer_arrival_rules.gd")
const ScientistRules = preload("res://economy/scientist_rules.gd")
const Growth = preload("res://economy/market_growth.gd")
const Activities = preload("res://economy/isle_activities.gd")
const Tourism = preload("res://economy/island_tourism.gd")
const Infrastructure = preload("res://economy/isle_infrastructure.gd")
const ScoopGear = preload("res://economy/isle_scoop_gear.gd")
const OddOrders = preload("res://economy/odd_orders.gd")
const Attractions = preload("res://economy/isle_attractions.gd")
const ResidentFerry = preload("res://economy/isle_resident_ferry.gd")
const SpicyFood = preload("res://economy/isle_spicy_food.gd")
const PROTOCOL := 22
const DOCK_ENTRY_MS := 5500.0
var survey_mask := 0
var courier_done := 0
var courier_remaining_ms := 0
var odd_orders := OddOrders.initial()
var odd_remaining_ms := 0
var odd_attempt := 0
var attractions := Attractions.initial()
var residents: Array[int] = []
var resident_ship_level := 0
var resident_voyage_ms := 0
var _resident_ferry_fraction_ms := 0.0
var spicy_stall_level := 0
var thirst_weather := 0
var _odd_fraction_ms := 0.0
var _courier_fraction_ms := 0.0
const PIPE_TOUCH_RADIUS := 0.95
const PIPE_BUFFER_ML := 5500
const HEAD_ENTRY_MS := 3200.0
const HEAD_STEP_MS := 650.0
var market := Growth.initial()
var tourism := Tourism.initial()
var resort := Infrastructure.initial()
var resort_credits := 0
var _dock_eta_ms := {}
var market_pipe_ready_ml := 0
var _market_head_wait := 0.0
var _market_pulse := 0.0
var _pipe_elapsed := 0.0
var _scientist_target_replica := 0
var _last_scientist_effect_order := -1
const PHOTO_WINDOW_MS := 8000
var photo_participants_mask := 0
var trade_photo_boost_percent := 0
var trade_photo_remaining_ms := 0
var _last_photo_effect_order := -1
var arrival_snapshot := BuyerArrivalRules.initial()
var trade_queue_visible := 0
var trade_queue_wait_ms := 0
var _arrival_fraction_ms := 0.0
const MAX_TRADE_COUNTER := 9223372036854775806
const GIFT_ML := 500
const GIFT_WINDOW_MS := 10000
var event_seed := 0
var island_event := {}
var island_tide_mm := 0
var _island_events := IslandEvents.new()
var _island_seconds := 0.0
var _source_event := -1
var _event_anchor := {}
var _last_anchor_by_kind := {}
var event_order_id := -1
var event_kind := BuyerEventRules.EventKind.NONE
var event_outcome := BuyerEventRules.GiftOutcome.INVALID
var event_remaining_ms := 0
var _event_fraction_ms := 0.0
var _last_gift_effect_order := -1
var trade_mode := false
var trade_quota_ml := 0
var ocean_used_km3 := 0
var ocean_used_ml := 0
var register_level := 0
var intro_grant_paid := false
var trade_intro_enabled := false
var tank_units := 0
var tank_level := 0
var register_tokens := 0
var served_count := 0
var buckets := [false, false]
var trade_tool_tiers := [0, 0]
var scoop_masks := [0, 0]
var scoop_equipped := [0, 0]
var cargo := [0, 0]
var pump_built := false
var pump_elapsed := 0.0
var guest_profile := ""
var pending_peer := 0
var admission_time := 0.0
var store: WorldStore
var tokens := 0
# Индексы постоянны в пределах сеанса: 0 — хост, 1 — гость.
var fullness := [0, 0]
var cups := [false, false]
var booth_users := [-1, -1]
var booth_time := [0.0, 0.0]
var water := START_WATER
var positions := {}
var directions := {}
var last_drink := {}
var peer: ENetMultiplayerPeer
var elapsed := 0.0
var input_elapsed := 0.0
var connecting := false
var connection_time := 0.0

func _ready() -> void:
	multiplayer.peer_connected.connect(_joined)
	multiplayer.peer_disconnected.connect(_left)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(func(): close("Не удалось подключиться. Проверьте адрес, порт и VPN."))
	multiplayer.server_disconnected.connect(func(): close("Хост завершил сеанс."))

func open(host: bool, address: String, port: int, storage: WorldStore = null, resume := false, start_trade := false) -> void:
	if port < 1 or port > 65535:
		status.emit("Введите UDP-порт от 1 до 65535.")
		return
	if not host and (not address.is_valid_ip_address() or address.contains(":")):
		status.emit("Введите IPv4 хоста.")
		return
	var saved := {}
	if host and storage:
		if resume:
			saved = storage.load_latest(START_WATER)
			if saved.is_empty():
				status.emit("Нет исправного сохранения в этом слоте.")
				return
		elif storage.occupied():
			status.emit("Слот занят. Продолжите мир или выберите свободный слот.")
			return
	close("")
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_server(port, 1) if host else peer.create_client(address, port)
	if err != OK:
		close("Не удалось открыть UDP-порт." if host else "Не удалось создать подключение.")
		return
	multiplayer.multiplayer_peer = peer
	if host:
		store = storage
		guest_profile = saved.get("guest_profile", "")
		trade_mode = saved.get("trade_mode", false) if resume else start_trade
		trade_quota_ml = saved.get("trade_quota_ml", TradeRules.START_COVE_ML if trade_mode else 0)
		register_level = saved.get("register_level", 0)
		trade_intro_enabled = saved.get("trade_intro_enabled", trade_mode and not resume)
		intro_grant_paid = saved.get("intro_grant_paid", false)
		event_seed = int(saved.get("event_seed", 0))
		if trade_mode and event_seed == 0:
			event_seed = 1 + int(randi() % 2147483647)
		event_order_id = saved.get("event_order_id", -1)
		event_kind = saved.get("event_kind", BuyerEventRules.EventKind.NONE)
		event_outcome = saved.get("event_outcome", BuyerEventRules.GiftOutcome.INVALID)
		event_remaining_ms = saved.get("event_remaining_ms", 0)
		photo_participants_mask = saved.get("photo_participants_mask", 0)
		if trade_mode:
			ocean_used_km3 = saved.get("ocean_used_km3", 0)
			ocean_used_ml = saved.get("ocean_used_ml", maxi(0, trade_quota_ml - int(saved.get("water", trade_quota_ml))))
			_sync_trade_ocean_preview()
		else:
			water = saved.get("water", START_WATER)
		tokens = saved.get("tokens", 0)
		pump_built = saved.get("pump_built", false)
		buckets = saved.get("buckets", [false, false])
		trade_tool_tiers = saved.get("trade_tool_tiers", [int(buckets[0]), int(buckets[1])]) if trade_mode else [0, 0]
		scoop_masks = saved.get("scoop_masks", [0, 0]) if trade_mode else [0, 0]
		scoop_equipped = saved.get("scoop_equipped", [0, 0]) if trade_mode else [0, 0]
		cargo = saved.get("cargo", [0, 0])
		tank_units = saved.get("tank_units", 0)
		tank_level = saved.get("tank_level", 0)
		market = saved.get("market", Growth.initial()) if trade_mode else Growth.initial()
		tourism = saved.get("tourism", Tourism.initial()) if trade_mode else Tourism.initial()
		resort = saved.get("resort", Infrastructure.initial()) if trade_mode else Infrastructure.initial()
		resort_credits = int(saved.get("resort_credits", 0)) if trade_mode else 0
		survey_mask = int(saved.get("survey_mask", 0)) if trade_mode else 0
		courier_done = int(saved.get("courier_done", 0)) if trade_mode else 0
		odd_orders = OddOrders.normalize(saved.get("odd_orders", OddOrders.initial())) if trade_mode else OddOrders.initial()
		attractions = Attractions.normalize(saved.get("attractions", Attractions.initial())) if trade_mode else Attractions.initial()
		resident_ship_level = ResidentFerry.normalize_level(saved.get("resident_ship_level", 0)) if trade_mode else 0
		spicy_stall_level = SpicyFood.normalize_level(saved.get("spicy_stall_level", 0)) if trade_mode else 0
		residents.assign(saved.get("residents", []) if trade_mode else [])
		register_tokens = saved.get("register_tokens", 0)
		served_count = saved.get("served_count", 0)
		var fresh_arrivals := BuyerArrivalRules.initial(served_count)
		fresh_arrivals["version"] = 1
		arrival_snapshot = saved.get("arrival_snapshot", fresh_arrivals)
		_refresh_queue_preview()
		fullness = saved.get("fullness", [0, 0])
		cups = saved.get("cups", [false, false])
		_island_events.configure(event_seed, ISLAND_EVENT_SITES)
		positions[1] = Vector2(-0.55, 0.35) if trade_mode else Vector2(-1, -1)
		status.emit("Мир восстановлен." if resume else "Мир создан. Ожидание гостя.")
		if store and not resume and not store.save_world(self):
			close("Не удалось создать сохранение в этом слоте.")
			return
	else:
		connecting = true
		connection_time = 0.0
		status.emit("Подключение…")
	changed.emit()

func _connected() -> void:
	var profile := Profile.local_id()
	if profile.is_empty():
		close("Не удалось прочитать или сохранить профиль игрока.")
		return
	request_slot.rpc_id(1, PROTOCOL, profile)

func close(message: String) -> void:
	if store and not store.save_world(self):
		message = "Не удалось записать последнее сохранение."
	store = null
	pending_peer = 0
	guest_profile = ""
	connecting = false
	if peer:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		peer.close()
		peer = null
	positions.clear()
	directions.clear()
	last_drink.clear()
	tokens = 0
	pump_built = false
	buckets = [false, false]
	trade_tool_tiers = [0, 0]
	scoop_masks = [0, 0]
	scoop_equipped = [0, 0]
	market = Growth.initial()
	tourism = Tourism.initial()
	resort = Infrastructure.initial()
	resort_credits = 0
	_dock_eta_ms.clear()
	survey_mask = 0
	courier_done = 0
	courier_remaining_ms = 0
	_courier_fraction_ms = 0.0
	odd_orders = OddOrders.initial()
	odd_remaining_ms = 0
	odd_attempt = 0
	_odd_fraction_ms = 0.0
	attractions = Attractions.initial()
	residents.clear()
	resident_ship_level = 0
	resident_voyage_ms = 0
	_resident_ferry_fraction_ms = 0.0
	spicy_stall_level = 0
	thirst_weather = 0
	market_pipe_ready_ml = 0
	_market_head_wait = 0.0
	_market_pulse = 0.0
	_pipe_elapsed = 0.0
	cargo = [0, 0]
	trade_mode = false
	event_seed = 0
	island_event = {}
	island_tide_mm = 0
	_island_seconds = 0.0
	_source_event = -1
	_event_anchor.clear()
	_last_anchor_by_kind.clear()
	_clear_gift()
	_last_gift_effect_order = -1
	_last_photo_effect_order = -1
	_scientist_target_replica = 0
	_last_scientist_effect_order = -1
	trade_photo_boost_percent = 0
	trade_photo_remaining_ms = 0
	trade_quota_ml = 0
	ocean_used_km3 = 0
	ocean_used_ml = 0
	register_level = 0
	intro_grant_paid = false
	trade_intro_enabled = false
	tank_units = 0
	tank_level = 0
	register_tokens = 0
	served_count = 0
	arrival_snapshot = BuyerArrivalRules.initial()
	arrival_snapshot["version"] = 1
	trade_queue_visible = 0
	trade_queue_wait_ms = 0
	_arrival_fraction_ms = 0.0
	pump_elapsed = 0.0
	fullness = [0, 0]
	cups = [false, false]
	booth_users = [-1, -1]
	booth_time = [0.0, 0.0]
	status.emit(message)
	changed.emit()

func _joined(id: int) -> void:
	if multiplayer.is_server():
		pending_peer = id
		admission_time = 0

@rpc("any_peer", "call_remote", "reliable")
func request_slot(version: int, profile: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or id != pending_peer:
		return
	if version != PROTOCOL:
		slot_result.rpc_id(id, "Версии игры различаются. Обновите игру на обоих ПК.")
		return
	if not Profile.valid(profile) or (not guest_profile.is_empty() and guest_profile != profile):
		slot_result.rpc_id(id, "Место в этом мире закреплено за другим профилем.")
		return
	if guest_profile.is_empty():
		guest_profile = profile
		if store and not store.save_world(self):
			guest_profile = ""
			slot_result.rpc_id(id, "Хосту не удалось сохранить привязку профиля.")
			return
	pending_peer = 0
	positions[id] = Vector2(0.55, 0.35) if trade_mode else Vector2(1, -1)
	slot_result.rpc_id(id, "")
	status.emit("Гость в игре.")
	_send_world()
	apply_island_state.rpc_id(id, island_event, island_tide_mm)

@rpc("authority", "call_remote", "reliable")
func slot_result(reason: String) -> void:
	if not reason.is_empty():
		close(reason)
		return
	connecting = false
	status.emit("Подключено.")

func _left(id: int) -> void:
	if peer and multiplayer.is_server():
		if id == pending_peer:
			pending_peer = 0
			return
		positions.erase(id)
		directions.erase(id)
		last_drink.erase(id)
		var booth := booth_users.find(1)
		if booth >= 0:
			booth_users[booth] = -1
			booth_time[booth] = 0.0
		status.emit("Гость вышел. Можно подключиться снова.")
		changed.emit()

func move_local(direction: Vector2, delta: float) -> void:
	if not peer or connecting or positions.is_empty():
		return
	if multiplayer.is_server():
		directions[1] = direction.limit_length()
	else:
		input_elapsed += delta
		if input_elapsed >= 0.05:
			input_elapsed = 0
			move_request.rpc_id(1, direction)

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func move_request(direction: Vector2) -> void:
	var id := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and positions.has(id) and direction.is_finite():
		directions[id] = direction.limit_length()

func _physics_process(delta: float) -> void:
	if connecting:
		connection_time += delta
		if connection_time >= 8.0:
			close("Нет ответа. Проверьте VPN, адрес, порт и доступ приложения к сети.")
		return
	if not peer or not multiplayer.is_server():
		return
	if pending_peer:
		admission_time += delta
		if admission_time >= 8.0:
			peer.disconnect_peer(pending_peer)
			pending_peer = 0
	for id in positions:
		if booth_users.has(slot(id)):
			continue
		var here: Vector2 = positions[id]
		var intent: Vector2 = directions.get(id, Vector2.ZERO)
		if intent.is_zero_approx():
			continue
		var surface := _local_water_surface()
		var speed := OpenMap.walk_speed(here, surface) if trade_mode else 1.0
		var next := here + intent * 3.5 * delta * speed
		positions[id] = OpenMap.walk(here, next, surface) if trade_mode else next.clamp(-LIMIT, LIMIT)
	for i in booth_users.size():
		if booth_users[i] >= 0:
			booth_time[i] -= delta
			if booth_time[i] <= 0.0:
				fullness[booth_users[i]] = 0
				booth_users[i] = -1
				_send_world()
	# Progress for this physics step uses the existing rate, never a boost
	# activated by a photo resolving at the end of the same step.
	_tick_trade_arrival(delta)
	if trade_mode:
		_tick_market(delta)
		_tick_isle_activities(delta)
		_tick_odd_orders(delta)
		_tick_resident_ferry(delta)
		_tick_island(delta)
	if event_kind != BuyerEventRules.EventKind.NONE:
		_tick_gift(delta)
	if not trade_mode and pump_built and water > 0:
		pump_elapsed += delta
		if pump_elapsed >= 1.0:
			var seconds := floori(pump_elapsed)
			pump_elapsed -= seconds
			var drained := mini(water, Balance.PUMP_RATE * seconds)
			water -= drained
			tokens += drained
			_send_world()
	elapsed += delta
	if elapsed >= 0.05:
		elapsed = 0
		if positions.size() > 1:
			apply_positions.rpc(positions)
		changed.emit()

func _local_water_surface() -> float:
	# Same basis-point quantization as Main's rendered coast; no transaction uses floats.
	@warning_ignore("integer_division")
	var removed_bps := clampi(ocean_used_km3, 0, OceanVolume.TOTAL_KM3) * 10000 / OceanVolume.TOTAL_KM3
	return lerpf(-0.88, -0.29, (10000 - removed_bps) / 10000.0) + island_tide_mm / 1000.0 + 0.045

func _tick_island(delta: float) -> void:
	_island_seconds += delta
	var next_weather := SpicyFood.weather_id(_island_seconds)
	if next_weather != thirst_weather:
		thirst_weather = next_weather
		_publish_resident_clock()
	var t := fposmod(_island_seconds, 128.0) / 128.0
	# Local surf, not a drain/refill of the world's economic stock.
	var next_tide := -15 * roundi(5.5 * (1.0 - cos(t * TAU)))
	var stage := 2 if next_tide <= -135 else (1 if next_tide <= -90 else 0)
	var snapshot := _island_events.step(floori(_island_seconds * 1000.0), stage)
	var proposal_id := int(snapshot.get("id", -1))
	var water := _local_water_surface() + (next_tide - island_tide_mm) / 1000.0
	var validate := func(at: Vector2, environment: StringName) -> bool:
		if environment in [&"pier_air", &"cove_air", &"coast_air"]:
			return true
		var clearance := 0.12 if environment == &"dry_wrack_line" else 0.018
		for offset: Vector2 in [Vector2.ZERO, Vector2(0.14, 0), Vector2(-0.14, 0), Vector2(0, 0.10), Vector2(0, -0.10)]:
			if OpenMap.ground_y(at + offset) < water + clearance:
				return false
		return true
	if proposal_id != _source_event:
		_source_event = proposal_id
		_event_anchor = {}
		if not snapshot.is_empty():
			var kind := int(snapshot.kind)
			var bucket := floori(_island_seconds / 30.0)
			_event_anchor = IslandRegions.pick_event_anchor(event_seed, bucket, kind, stage,
				validate, _last_anchor_by_kind.get(kind, &""))
			if not _event_anchor.is_empty():
				_last_anchor_by_kind[kind] = _event_anchor.id
	if not snapshot.is_empty():
		if _event_anchor.is_empty() or not validate.call(_event_anchor.xz, _event_anchor.environment):
			snapshot = {}
		else:
			snapshot.xz = _event_anchor.xz
	if int(snapshot.get("id", -1)) == int(island_event.get("id", -1)) and next_tide == island_tide_mm:
		return
	island_event = snapshot
	island_tide_mm = next_tide
	if positions.size() > 1:
		apply_island_state.rpc(island_event, island_tide_mm)

@rpc("authority", "call_remote", "reliable")
func apply_island_state(snapshot: Dictionary, tide_mm: int) -> void:
	island_event = snapshot
	island_tide_mm = tide_mm
	changed.emit()

@rpc("authority", "call_remote", "unreliable_ordered", 2)
func apply_positions(snapshot: Dictionary) -> void:
	positions = snapshot
	changed.emit()

func interact_local(use_bucket := false) -> void:
	if not peer or connecting or positions.is_empty():
		return
	if multiplayer.is_server():
		_interact(1, use_bucket, served_count)
	else:
		interact_request.rpc_id(1, use_bucket, served_count)

@rpc("any_peer", "call_remote", "reliable")
func interact_request(use_bucket: bool, observed_customer: int) -> void:
	if multiplayer.is_server():
		_interact(multiplayer.get_remote_sender_id(), use_bucket, observed_customer)

func slot(id: int) -> int:
	return 0 if id == 1 else 1

func _interact(id: int, use_bucket: bool, observed_customer: int) -> void:
	var player := slot(id)
	if not positions.has(id) or booth_users.has(player):
		return
	var location: Vector2 = positions[id]
	if trade_mode:
		_trade_action(player, location, use_bucket, observed_customer)
		return
	if use_bucket:
		_bucket_action(player, location)
		return
	if location.distance_to(Balance.PUMP_SITE) <= Balance.SHOP_RADIUS:
		if not pump_built and water > 0 and tokens >= Balance.PUMP_PRICE:
			tokens -= Balance.PUMP_PRICE
			pump_built = true
			_send_world()
		return
	for i in Balance.BOOTHS.size():
		if location.distance_to(Balance.BOOTHS[i]) <= Balance.BOOTH_RADIUS:
			if booth_users[i] == -1 and fullness[player] > 0:
				booth_users[i] = player
				booth_time[i] = Balance.BOOTH_TIME
				_send_world()
			return
	if location.distance_to(Balance.SHOP) <= Balance.SHOP_RADIUS:
		if not cups[player] and tokens >= Balance.CUP_PRICE:
			tokens -= Balance.CUP_PRICE
			cups[player] = true
			_send_world()
		return
	_drink(id)

func trade_tool_tier(player: int) -> int:
	if not trade_mode or player < 0 or player >= trade_tool_tiers.size():
		return 0
	# Legacy bucket flags remain the existing buyer/arrival compatibility signal.
	return clampi(maxi(int(trade_tool_tiers[player]), int(buckets[player])), 0, TradeRules.TOOL_CAPACITIES_ML.size() - 1)

func trade_scoop_kit(player: int) -> int:
	if not trade_mode or player < 0 or player >= scoop_equipped.size():
		return ScoopGear.BASE
	return ScoopGear.normalize_equipped(int(scoop_masks[player]), trade_tool_tier(player), scoop_equipped[player])

func trade_carry_capacity(player: int) -> int:
	return ScoopGear.capacity_for_tier(trade_tool_tier(player), trade_scoop_kit(player))

func trade_can_fill(player: int) -> bool:
	if not trade_mode or player < 0 or player >= cargo.size():
		return false
	var tier := trade_tool_tier(player)
	return trade_ocean_can_draw() and int(cargo[player]) < trade_carry_capacity(player) and (cargo[player] == 0 or ScoopGear.permits_refill(tier, trade_scoop_kit(player)))

func trade_can_draw_at(at: Vector2, player: int) -> bool:
	if not at.is_finite() or not trade_can_fill(player):
		return false
	var base := Balance.TRADE_INTERACT_RADIUS
	var distance := at.distance_to(DRINK_AT)
	if distance <= base:
		return true
	# A wider hose must not steal E from the tank or register.
	return distance <= ScoopGear.reach(trade_scoop_kit(player), base) and at.distance_to(Balance.TRADE_TANK) > base and at.distance_to(Balance.TRADE_REGISTER) > base

func tank_capacity() -> int:
	return TradeRules.TANK_CAPACITIES_ML[tank_level]

func _refresh_queue_preview() -> void:
	trade_photo_remaining_ms = int(arrival_snapshot.photo_remaining_ms) if trade_mode else 0
	trade_photo_boost_percent = int(arrival_snapshot.photo_rate) - BuyerArrivalRules.RATE_NORMAL if trade_mode else 0
	if not trade_mode or trade_available_ml() <= 0:
		trade_queue_visible = 0
		trade_queue_wait_ms = 0
		return
	if not buckets.has(true):
		trade_queue_visible = BuyerArrivalRules.MAX_VISIBLE
		trade_queue_wait_ms = 0
		return
	trade_queue_visible = int(arrival_snapshot.visible)
	trade_queue_wait_ms = 0
	if trade_queue_visible < BuyerArrivalRules.MAX_VISIBLE:
		var remaining_work := BuyerArrivalRules.SLOT_WORK - int(arrival_snapshot.work)
		var ad := _visitor_arrival_percent()
		var rate := (float(arrival_snapshot.photo_rate) * ad) / 100.0
		var boosted_work := trade_photo_remaining_ms * rate
		if trade_photo_remaining_ms == 0 or remaining_work <= boosted_work:
			trade_queue_wait_ms = ceili(float(remaining_work) / rate)
		else:
			trade_queue_wait_ms = trade_photo_remaining_ms + ceili((remaining_work - boosted_work) / float(ad))

func _tick_trade_arrival(delta: float) -> void:
	var boost_active := int(arrival_snapshot.photo_remaining_ms) > 0
	var can_fill := trade_available_ml() > 0 and int(arrival_snapshot.visible) < BuyerArrivalRules.MAX_VISIBLE
	if not trade_mode or not buckets.has(true) or (not boost_active and not can_fill):
		_arrival_fraction_ms = 0.0
		return
	_arrival_fraction_ms += delta * 1000.0
	var elapsed_ms := floori(_arrival_fraction_ms)
	if elapsed_ms <= 0:
		return
	_arrival_fraction_ms -= elapsed_ms
	var old_visible := trade_queue_visible
	var old_seconds := ceili(trade_queue_wait_ms / 1000.0)
	var old_boost_seconds := ceili(trade_photo_remaining_ms / 1000.0)
	# Expire an existing effect even with a full/closed queue. Once stock is
	# empty, avoid creating arrivals while draining effect time.
	if trade_available_ml() <= 0:
		arrival_snapshot.photo_remaining_ms = maxi(0, int(arrival_snapshot.photo_remaining_ms) - elapsed_ms)
		if int(arrival_snapshot.photo_remaining_ms) == 0:
			arrival_snapshot.photo_rate = BuyerArrivalRules.RATE_NORMAL
	else:
		arrival_snapshot = BuyerArrivalRules.advance(arrival_snapshot, elapsed_ms, _visitor_arrival_percent())
	_refresh_queue_preview()
	if trade_queue_visible > old_visible and int(tourism.port) > 0:
		for i in range(old_visible, trade_queue_visible):
			_dock_eta_ms[served_count + i] = DOCK_ENTRY_MS
		if old_visible == 0:
			_market_head_wait = DOCK_ENTRY_MS
	elif old_visible == 0 and trade_queue_visible > 0 and int(market.stall) > 0:
		_market_head_wait = HEAD_ENTRY_MS
	if trade_queue_visible != old_visible or (boost_active and trade_photo_remaining_ms == 0):
		_send_world()
	elif positions.size() > 1 and (old_seconds != ceili(trade_queue_wait_ms / 1000.0) or old_boost_seconds != ceili(trade_photo_remaining_ms / 1000.0)):
		_sync_trade_queue.rpc(trade_queue_visible, trade_queue_wait_ms, trade_photo_boost_percent, trade_photo_remaining_ms)

@rpc("authority", "call_remote", "reliable")
func _sync_trade_queue(visible: int, wait_ms: int, boost_percent: int, boost_remaining_ms: int) -> void:
	trade_queue_visible = visible
	trade_queue_wait_ms = wait_ms
	trade_photo_boost_percent = boost_percent
	trade_photo_remaining_ms = boost_remaining_ms
	changed.emit()

func trade_till_capacity() -> int:
	return TradeRules.TILL_CAPACITIES[register_level] * TradeRules.SUBUNITS_PER_TOKEN

func trade_ocean_can_draw() -> bool:
	return trade_ocean_available_bounded_ml() > 0

func trade_ocean_available_bounded_ml() -> int:
	return OceanVolume.available_bounded_ml(ocean_used_km3, ocean_used_ml) if trade_mode else 0

func trade_progress_removed_ml_visual() -> int:
	return OceanVolume.preview_removed_ml(ocean_used_km3, ocean_used_ml, trade_quota_ml) if trade_mode else 0

func _sync_trade_ocean_preview() -> void:
	water = trade_quota_ml - trade_progress_removed_ml_visual()

func _change_trade_ocean_used(delta_ml: int) -> void:
	var pair := OceanVolume.change_used(ocean_used_km3, ocean_used_ml, delta_ml)
	ocean_used_km3 = pair[0]
	ocean_used_ml = pair[1]
	_sync_trade_ocean_preview()

func trade_available_ml() -> int:
	return trade_ocean_available_bounded_ml() + tank_units + int(cargo[0]) + int(cargo[1]) if trade_mode else 0

func trade_buyer_index(order_id := -1) -> int:
	return TradeRules.buyer_index(served_count if order_id < 0 else order_id, trade_intro_enabled)

func trade_quote_ml(order_id := -1) -> int:
	return mini(TradeRules.BUYER_VOLUMES_ML[trade_buyer_index(order_id)], trade_available_ml())

func _trade_grant_due(order_id: int) -> bool:
	return trade_intro_enabled and not intro_grant_paid and order_id == TradeRules.INTRO_ROSTER.size() - 1

func trade_price_units(order_id := -1) -> int:
	var current := served_count if order_id < 0 else order_id
	var quote := trade_quote_ml(current)
	if quote == 0:
		return 0
	return quote * TradeRules.PRICE_PER_ML + (TradeRules.INTRO_GRANT_UNITS if _trade_grant_due(current) else 0)

func trade_can_recover_guest_water() -> bool:
	return trade_mode and peer != null and multiplayer.is_server() and positions.size() == 1 and pending_peer == 0 and cargo[1] > 0 and trade_ocean_available_bounded_ml() + tank_units + int(cargo[0]) < trade_quote_ml()

func purchase_local(item: String, expected_level := -1) -> void:
	if not peer or connecting or not trade_mode:
		return
	if multiplayer.is_server():
		_purchase(1, item, expected_level)
	else:
		purchase_request.rpc_id(1, item, expected_level)

@rpc("any_peer", "call_remote", "reliable")
func purchase_request(item: String, expected_level: int) -> void:
	if multiplayer.is_server():
		_purchase(multiplayer.get_remote_sender_id(), item, expected_level)

func _purchase(id: int, item: String, expected_level: int) -> void:
	if not trade_mode or not positions.has(id):
		return
	var location: Vector2 = positions[id]
	# The laptop is a physical workshop station; no external network is used.
	var station := Tourism.AD_TERMINAL_SITE if item == "advertising" else Balance.SHOP
	var radius := Tourism.AD_TERMINAL_RADIUS if item == "advertising" else Balance.TRADE_INTERACT_RADIUS
	if location.distance_to(station) > radius:
		return
	var player := slot(id)
	if item.begins_with("scoop_buy_") or item.begins_with("scoop_equip_"):
		if not _buy_or_equip_scoop(player, item, expected_level):
			return
	elif item == "bucket" or item == "tool":
		var tier := trade_tool_tier(player)
		if item == "bucket":
			if tier != 0:
				return
		elif tier == 0 or expected_level != tier:
			return
		if tier >= TradeRules.TOOL_PRICES.size() or tank_level < int(TradeRules.TOOL_REQUIRED_TANK[tier]):
			return
		var cost := int(TradeRules.TOOL_PRICES[tier]) * TradeRules.SUBUNITS_PER_TOKEN
		if tokens < cost:
			return
		tokens -= cost
		# Only the very first bucket starts the timed buyer loop.
		if tier == 0 and not buckets.has(true):
			arrival_snapshot = BuyerArrivalRules.initial(served_count)
			arrival_snapshot["version"] = 1
			_arrival_fraction_ms = 0.0
		trade_tool_tiers[player] = tier + 1
		buckets[player] = true
	elif item == "tank" or item == "register":
		if not buckets.has(true):
			return
		var level := tank_level if item == "tank" else register_level
		var prices: Array = Balance.TRADE_TANK_PRICES if item == "tank" else TradeRules.TILL_PRICES
		if expected_level != level or level >= prices.size():
			return
		var cost := int(prices[level]) * TradeRules.SUBUNITS_PER_TOKEN
		if tokens < cost:
			return
		tokens -= cost
		if item == "tank":
			tank_level += 1
		else:
			register_level += 1
	else:
		if not _buy_market_upgrade(item, expected_level):
			return
	_send_world()

func _buy_or_equip_scoop(player: int, item: String, expected: int) -> bool:
	if expected != trade_scoop_kit(player):
		return false
	var acquiring := item.begins_with("scoop_buy_")
	var suffix := item.trim_prefix("scoop_buy_" if acquiring else "scoop_equip_")
	if not suffix.is_valid_int() or suffix.length() != 1:
		return false
	var kit := int(suffix)
	if not ScoopGear.is_valid(kit):
		return false
	var tier := trade_tool_tier(player)
	var mask := int(scoop_masks[player])
	if acquiring:
		if not ScoopGear.can_buy(mask, tier, kit):
			return false
		var cost := ScoopGear.price(kit) * TradeRules.SUBUNITS_PER_TOKEN
		if cost <= 0 or tokens < cost:
			return false
		tokens -= cost
		scoop_masks[player] = mask | ScoopGear.bit(kit)
	else:
		if kit == expected or int(cargo[player]) != 0 or not ScoopGear.can_equip(mask, tier, kit):
			return false
		scoop_equipped[player] = kit
	return true

func _visitor_arrival_percent() -> int:
	var local_thirst := SpicyFood.arrival_bonus_percent(thirst_weather, spicy_stall_level) if not residents.is_empty() else 0
	return Growth.ad_arrival_percent(int(market.ad)) + Tourism.bonus_percent(tourism) + Infrastructure.arrival_bonus_percent(resort) + Attractions.arrival_bonus_percent(attractions) + local_thirst

func trade_head_ready() -> bool:
	return (int(market.stall) == 0 and int(tourism.port) == 0) or _market_head_wait <= 0.0

func _market_pay(price: int) -> bool:
	var cost := price * TradeRules.SUBUNITS_PER_TOKEN
	if tokens < cost:
		return false
	tokens -= cost
	return true

func _buy_market_upgrade(item: String, expected: int) -> bool:
	if not buckets.has(true):
		return false
	if item == "resident_ship":
		if expected != resident_ship_level or not ResidentFerry.can_upgrade(tourism, resident_ship_level):
			return false
		var credit_cost := ResidentFerry.price(resident_ship_level)
		if credit_cost <= 0 or resort_credits < credit_cost:
			return false
		resort_credits -= credit_cost
		resident_ship_level += 1
		return true
	if item == "spicy_stall":
		if expected != spicy_stall_level or not SpicyFood.can_upgrade(tourism, spicy_stall_level):
			return false
		var credit_cost := SpicyFood.price(spicy_stall_level)
		if credit_cost <= 0 or resort_credits < credit_cost:
			return false
		resort_credits -= credit_cost
		spicy_stall_level += 1
		return true
	if item.begins_with("attraction_"):
		var place := item.trim_prefix("attraction_")
		if not place in Attractions.KEYS or expected != int(attractions[place]) or not Attractions.can_upgrade(tourism, resort, attractions, place):
			return false
		var credit_cost := Attractions.price(place, expected)
		if credit_cost <= 0 or resort_credits < credit_cost:
			return false
		resort_credits -= credit_cost
		attractions[place] = expected + 1
		return true
	if item.begins_with("resort_"):
		var facility := item.trim_prefix("resort_")
		if not facility in Infrastructure.KEYS or expected != int(resort[facility]):
			return false
		if not Infrastructure.can_upgrade(tourism, resort, facility):
			return false
		var credit_cost := Infrastructure.price(facility, expected)
		if credit_cost <= 0 or resort_credits < credit_cost:
			return false
		resort_credits -= credit_cost
		resort[facility] = expected + 1
		return true
	if item.begins_with("tourism_"):
		var kind := item.trim_prefix("tourism_")
		if not kind in Tourism.KEYS or expected != int(tourism[kind]) or not Tourism.can_upgrade(tourism, kind):
			return false
		var cost := Tourism.price(kind, expected)
		if cost <= 0 or not _market_pay(cost):
			return false
		tourism[kind] = expected + 1
		return true
	if item == "route_short" or item == "route_coast":
		# Free planning choice. Once a piece is laid, keep the built course intact.
		if market.built != 0 or market.stall < 1:
			return false
		var route_id := 0 if item == "route_short" else 1
		if market.route == route_id or expected != -1:
			return false
		market.route = route_id
		return true
	var current := -1
	var prices: Array = []
	match item:
		"stall":
			current = int(market.stall)
			prices = Growth.STALL_PRICES
		"advertising":
			current = int(market.ad)
			prices = Growth.AD_PRICES
			if current >= prices.size() or int(market.stall) < int(Growth.AD_REQUIRED_STALL[current]):
				return false
		"filter":
			current = int(market.filter)
			prices = Growth.FILTER_PRICES
			if not market_pipe_complete() or current >= prices.size() or int(market.stall) < int(Growth.FILTER_REQUIRED_STALL[current]):
				return false
		_:
			return false
	if current != expected or current >= prices.size() or not _market_pay(int(prices[current])):
		return false
	match item:
		"stall":
			market.stall = current + 1
		"advertising":
			market.ad = current + 1
		"filter":
			market.filter = current + 1
			market.pressure = 100
	return true

func isle_interaction_at(at: Vector2) -> Dictionary:
	if not trade_mode or not buckets.has(true) or not at.is_finite():
		return {}
	var courier_open: bool = courier_done < Activities.COURIER_SURVEY_INDICES.size()
	if courier_open and courier_remaining_ms > 0 and at.distance_to(Activities.courier_destination(courier_done)) <= Activities.TOUCH_RADIUS:
		return {"kind": "courier", "expected": courier_done, "prompt": "V · Сдать посылку"}
	var site: int = Activities.survey_index_near(at)
	if site >= 0 and (survey_mask & (1 << site)) == 0:
		return {"kind": "survey", "expected": site, "prompt": "V · Отметить веху"}
	if courier_open and courier_remaining_ms == 0 and at.distance_to(Activities.COURIER_ORIGIN) <= Activities.TOUCH_RADIUS:
		return {"kind": "courier", "expected": courier_done, "prompt": "V · Взять срочную посылку"}
	return {}

func isle_interact_local(kind: String, expected: int) -> void:
	if not peer or connecting or not trade_mode:
		return
	if multiplayer.is_server():
		_isle_interact(1, kind, expected)
	else:
		isle_interact_request.rpc_id(1, kind, expected)

@rpc("any_peer", "call_remote", "reliable")
func isle_interact_request(kind: String, expected: int) -> void:
	if multiplayer.is_server():
		_isle_interact(multiplayer.get_remote_sender_id(), kind, expected)

func _isle_interact(id: int, kind: String, expected: int) -> void:
	if not trade_mode or not positions.has(id) or not buckets.has(true):
		return
	var at: Vector2 = positions[id]
	if kind == "survey":
		if expected < 0 or expected >= Activities.SURVEYS.size() or (survey_mask & (1 << expected)) != 0:
			return
		if at.distance_to(Activities.SURVEYS[expected]) > Activities.TOUCH_RADIUS:
			return
		survey_mask |= 1 << expected
		var reward := Activities.SURVEY_TOKEN
		if survey_mask == (1 << Activities.SURVEYS.size()) - 1:
			reward += Activities.SURVEY_SET_BONUS
		_isle_pay(reward)
	elif kind == "courier":
		if expected != courier_done or expected < 0 or expected >= Activities.COURIER_SURVEY_INDICES.size():
			return
		if courier_remaining_ms <= 0:
			if at.distance_to(Activities.COURIER_ORIGIN) > Activities.TOUCH_RADIUS:
				return
			courier_remaining_ms = int(Activities.COURIER_SECONDS[expected]) * 1000
			_courier_fraction_ms = 0.0
		else:
			if at.distance_to(Activities.courier_destination(expected)) > Activities.TOUCH_RADIUS:
				return
			courier_remaining_ms = 0
			_courier_fraction_ms = 0.0
			courier_done += 1
			_isle_pay(int(Activities.COURIER_REWARDS[expected]))
	else:
		return
	_send_world()

func resident_capacity() -> int:
	return ResidentFerry.resident_capacity(tourism) if trade_mode else 0

func _tick_resident_ferry(delta: float) -> void:
	if not trade_mode or not is_finite(delta):
		return
	var arrivals := ResidentFerry.arrival_count(residents.size(), tourism, resident_ship_level)
	if arrivals <= 0:
		if resident_voyage_ms > 0:
			resident_voyage_ms = 0
			_resident_ferry_fraction_ms = 0.0
			_publish_resident_clock()
		return
	if resident_voyage_ms <= 0:
		resident_voyage_ms = ResidentFerry.voyage_ms(resident_ship_level, tourism)
		_resident_ferry_fraction_ms = 0.0
		_publish_resident_clock()
		return
	_resident_ferry_fraction_ms += clampf(delta, 0.0, 60.0) * 1000.0
	var elapsed_ms := floori(_resident_ferry_fraction_ms)
	if elapsed_ms == 0:
		return
	_resident_ferry_fraction_ms -= elapsed_ms
	var old_seconds := ceili(resident_voyage_ms / 1000.0)
	resident_voyage_ms = maxi(0, resident_voyage_ms - elapsed_ms)
	if resident_voyage_ms <= 0:
		_resident_ferry_fraction_ms = 0.0
		# Each new entry is a permanent resident slot, not a buyer ticket.
		# Full houses pause the ferry; people are never removed.
		for i in arrivals:
			residents.append(posmod(event_seed + residents.size() * 7, TradeRules.BUYER_VOLUMES_ML.size()))
		_send_world()
	elif old_seconds != ceili(resident_voyage_ms / 1000.0):
		_publish_resident_clock()

func _publish_resident_clock() -> void:
	_refresh_queue_preview()
	if positions.size() > 1:
		_sync_resident_clock.rpc(resident_voyage_ms, thirst_weather, trade_queue_wait_ms)
	changed.emit()

@rpc("authority", "call_remote", "reliable")
func _sync_resident_clock(remaining: int, weather_id: int, wait_ms: int) -> void:
	resident_voyage_ms = clampi(remaining, 0, ResidentFerry.BASE_VOYAGE_MS)
	thirst_weather = SpicyFood.normalize_weather(weather_id)
	trade_queue_wait_ms = maxi(0, wait_ms)
	changed.emit()

func odd_order_local(kind: String, expected: int) -> void:
	if not peer or connecting or not trade_mode:
		return
	if multiplayer.is_server():
		_odd_order_action(1, kind, expected)
	else:
		odd_order_request.rpc_id(1, kind, expected)

@rpc("any_peer", "call_remote", "reliable")
func odd_order_request(kind: String, expected: int) -> void:
	if multiplayer.is_server():
		_odd_order_action(multiplayer.get_remote_sender_id(), kind, expected)

func _odd_order_action(id: int, kind: String, expected: int) -> void:
	if not trade_mode or not buckets.has(true) or not positions.has(id):
		return
	var at: Vector2 = positions[id]
	if not at.is_finite():
		return
	var player := slot(id)
	if kind == "bulk":
		if expected != int(odd_orders.bulk_ml) or at.distance_to(OddOrders.BOARD_AT) > OddOrders.BOARD_RADIUS:
			return
		var amount := OddOrders.bulk_take_ml(expected, int(cargo[player]))
		if amount <= 0:
			return
		# This water already left the ocean at collection. Only the player's
		# carried stock is spent here, just like confirming an ordinary sale.
		cargo[player] -= amount
		odd_orders.bulk_ml += amount
		if OddOrders.bulk_complete(int(odd_orders.bulk_ml)):
			_isle_pay(OddOrders.BULK_REWARD_TOKENS)
	elif kind == "timed":
		if expected != odd_attempt or bool(odd_orders.timed_done):
			return
		if odd_remaining_ms <= 0:
			if at.distance_to(OddOrders.BOARD_AT) > OddOrders.BOARD_RADIUS:
				return
			odd_attempt += 1
			odd_remaining_ms = OddOrders.TIMED_LIMIT_MS
			_odd_fraction_ms = 0.0
		else:
			if at.distance_to(OddOrders.DELIVERY_AT) > OddOrders.DELIVERY_RADIUS:
				return
			var amount := OddOrders.timed_take_ml(int(cargo[player]), odd_remaining_ms, 0)
			if amount <= 0:
				return
			cargo[player] -= amount
			odd_orders.timed_done = true
			odd_remaining_ms = 0
			_odd_fraction_ms = 0.0
			_isle_pay(OddOrders.TIMED_REWARD_TOKENS)
	else:
		return
	_send_world()

func _tick_odd_orders(delta: float) -> void:
	if not trade_mode or odd_remaining_ms <= 0 or not is_finite(delta):
		return
	_odd_fraction_ms += clampf(delta, 0.0, 60.0) * 1000.0
	var elapsed_ms := floori(_odd_fraction_ms)
	if elapsed_ms == 0:
		return
	_odd_fraction_ms -= elapsed_ms
	var old_seconds := ceili(odd_remaining_ms / 1000.0)
	odd_remaining_ms = maxi(0, odd_remaining_ms - elapsed_ms)
	if old_seconds != ceili(odd_remaining_ms / 1000.0):
		if positions.size() > 1:
			_sync_odd_clock.rpc(odd_remaining_ms, odd_attempt)
		changed.emit()

@rpc("authority", "call_remote", "reliable")
func _sync_odd_clock(remaining: int, attempt: int) -> void:
	if attempt == odd_attempt:
		odd_remaining_ms = clampi(remaining, 0, OddOrders.TIMED_LIMIT_MS)
		changed.emit()

func _isle_pay(whole_tokens: int) -> void:
	var credit := whole_tokens * TradeRules.SUBUNITS_PER_TOKEN
	tokens += mini(credit, MAX_TRADE_COUNTER - tokens)

func _tick_isle_activities(delta: float) -> void:
	if not trade_mode or courier_remaining_ms <= 0:
		return
	_courier_fraction_ms += maxf(0.0, delta) * 1000.0
	var elapsed_ms := floori(_courier_fraction_ms)
	if elapsed_ms == 0:
		return
	_courier_fraction_ms -= elapsed_ms
	var old_seconds := ceili(courier_remaining_ms / 1000.0)
	courier_remaining_ms = maxi(0, courier_remaining_ms - elapsed_ms)
	if old_seconds != ceili(courier_remaining_ms / 1000.0):
		if positions.size() > 1:
			_sync_isle_clock.rpc(courier_remaining_ms)
		changed.emit()

@rpc("authority", "call_remote", "reliable")
func _sync_isle_clock(remaining_ms: int) -> void:
	courier_remaining_ms = remaining_ms
	changed.emit()

func market_pipe_complete() -> bool:
	return int(market.route) >= 0 and int(market.built) == Growth.PIPE_PRICES[int(market.route)].size()

func market_work_position() -> Vector2:
	if not trade_mode or int(market.route) < 0:
		return Vector2.INF
	var route: Array = Growth.ROUTES[int(market.route)]
	# Build each next socket by standing near it. End socket doubles as service access.
	if market_pipe_complete():
		return route.back()
	return route[int(market.built) + 1]

func market_work_cost() -> int:
	if int(market.route) < 0 or market_pipe_complete():
		return 0
	return int(Growth.PIPE_PRICES[int(market.route)][int(market.built)])

func market_work_local(expected_segment: int) -> void:
	if not peer or connecting or not trade_mode:
		return
	if multiplayer.is_server():
		_market_work(1, expected_segment)
	else:
		market_work_request.rpc_id(1, expected_segment)

@rpc("any_peer", "call_remote", "reliable")
func market_work_request(expected_segment: int) -> void:
	if multiplayer.is_server():
		_market_work(multiplayer.get_remote_sender_id(), expected_segment)

func _market_work(id: int, expected_segment: int) -> void:
	if not trade_mode or not positions.has(id) or expected_segment != int(market.built):
		return
	var location: Vector2 = positions[id]
	if location.distance_to(market_work_position()) > PIPE_TOUCH_RADIUS:
		return
	if market_pipe_complete():
		if market.pressure >= 100:
			return
		market.pressure = 100
	else:
		if not _market_pay(market_work_cost()):
			return
		market.built = int(market.built) + 1
	_send_world()

func _tick_market(delta: float) -> void:
	var was_waiting := _market_head_wait > 0.0
	for ticket in _dock_eta_ms.keys():
		var until := float(_dock_eta_ms[ticket]) - delta * 1000.0
		if until <= 0.0:
			_dock_eta_ms.erase(ticket)
		else:
			_dock_eta_ms[ticket] = until
	_market_head_wait = maxf(float(_dock_eta_ms.get(served_count, 0.0)), _market_head_wait - delta * 1000.0)
	var was_ready := market_pipe_ready_ml
	market_pipe_ready_ml = mini(market_pipe_ready_ml, tank_units)
	if market_pipe_complete() and int(market.pressure) > 0:
		_pipe_elapsed += delta
		if _pipe_elapsed >= 0.25:
			_pipe_elapsed -= 0.25
			var rate := Growth.pipe_rate_ml_per_second(int(market.route), int(market.filter), int(market.pressure))
			# This is a ready-to-dispense SUBSET of the tank, never extra water.
			market_pipe_ready_ml = mini(mini(tank_units, PIPE_BUFFER_ML), market_pipe_ready_ml + maxi(1, floori(rate * 0.25)))
			if trade_head_ready() and trade_queue_visible > 0 and event_kind == BuyerEventRules.EventKind.NONE and trade_buyer_index() != ScientistRules.SCIENTIST_BUYER_INDEX:
				var quote := trade_quote_ml()
				if quote > 0 and quote <= market_pipe_ready_ml and _commit_trade_sale(served_count, quote, trade_price_units()):
					var wear := maxi(1, ceili(quote / 1000.0) + int(market.route) - int(market.filter))
					market.pressure = maxi(0, int(market.pressure) - wear)
					_send_world()
	else:
		_pipe_elapsed = 0.0
	_market_pulse += delta
	if _market_pulse >= 0.25:
		_market_pulse = 0.0
		if positions.size() > 1:
			_sync_market_live.rpc(market_pipe_ready_ml, _market_head_wait)
	elif positions.size() > 1 and (was_waiting and trade_head_ready() or market_pipe_ready_ml < was_ready):
		_sync_market_live.rpc(market_pipe_ready_ml, _market_head_wait)

@rpc("authority", "call_remote", "reliable")
func _sync_market_live(pipe_ml: int, head_wait: float) -> void:
	market_pipe_ready_ml = pipe_ml
	_market_head_wait = head_wait
	changed.emit()

func _trade_action(player: int, location: Vector2, collect: bool, observed_customer: int) -> void:
	var radius := Balance.TRADE_INTERACT_RADIUS
	if collect:
		if location.distance_to(Balance.TRADE_REGISTER) <= radius and register_tokens > 0:
			var moved := mini(register_tokens, MAX_TRADE_COUNTER - tokens)
			if moved <= 0:
				return
			tokens += moved
			register_tokens -= moved
		elif player == 0 and location.distance_to(DRINK_AT) <= radius and trade_can_recover_guest_water():
			_change_trade_ocean_used(-int(cargo[1]))
			cargo[1] = 0
		else:
			return
	elif trade_can_draw_at(location, player):
		var missing := trade_carry_capacity(player) - int(cargo[player])
		var amount := mini(trade_ocean_available_bounded_ml(), missing)
		cargo[player] += amount
		_change_trade_ocean_used(amount)
	elif location.distance_to(Balance.TRADE_TANK) <= radius and cargo[player] > 0 and tank_units < tank_capacity():
		var moved := mini(cargo[player], tank_capacity() - tank_units)
		cargo[player] -= moved
		tank_units += moved
	elif location.distance_to(Balance.TRADE_REGISTER) <= radius and tank_units > 0:
		var order := served_count
		if not _commit_trade_sale(observed_customer, trade_quote_ml(order), trade_price_units(order)):
			return
	else:
		return
	_send_world()

# Shared commit path: normal E and the Scientist draft consume the same
# host-owned ticket and arrival slot. Validate before mutating any balance.
func _commit_trade_sale(order: int, volume: int, price: int, clean_sale := true) -> bool:
	if order != served_count or served_count >= MAX_TRADE_COUNTER or not trade_head_ready():
		return false
	if volume <= 0 or tank_units < volume or price <= 0 or register_tokens + price > trade_till_capacity():
		return false
	var buyer := trade_buyer_index(order)
	if buckets.has(true):
		var advanced := BuyerArrivalRules.after_sale(arrival_snapshot, order)
		if int(advanced.last_sale) != order or int(advanced.visible) == int(arrival_snapshot.visible):
			return false
		arrival_snapshot = advanced
	else:
		arrival_snapshot.last_sale = order
	tank_units -= volume
	market_pipe_ready_ml = mini(tank_units, maxi(0, market_pipe_ready_ml - volume))
	if int(market.stall) > 0:
		_market_head_wait = HEAD_STEP_MS
	register_tokens += price
	# Credit exactly once after the shared order and water debit have passed.
	# Tourist arrivals, elapsed time and rejected/stale requests earn nothing.
	var levy := Infrastructure.credits_per_sale(tourism, resort, clean_sale)
	resort_credits = mini(Infrastructure.MAX_CREDITS, resort_credits + levy)
	if _trade_grant_due(order):
		intro_grant_paid = true
	served_count += 1
	_dock_eta_ms.erase(order)
	_market_head_wait = maxf(_market_head_wait, float(_dock_eta_ms.get(served_count, 0.0)))
	_maybe_offer_buyer_event(order, buyer)
	return true

func trade_scientist_target_ml() -> int:
	if not trade_mode:
		return 0
	if peer and not multiplayer.is_server():
		return _scientist_target_replica
	if not buckets.has(true) or int(arrival_snapshot.visible) <= 0 or event_kind != BuyerEventRules.EventKind.NONE:
		return 0
	if trade_intro_enabled and (not intro_grant_paid or served_count < TradeRules.INTRO_ROSTER.size()):
		return 0
	if trade_buyer_index() != ScientistRules.SCIENTIST_BUYER_INDEX:
		return 0
	var target := ScientistRules.target_ml(event_seed, served_count)
	var reserve := maxi(TradeRules.BUYER_VOLUMES_ML[ScientistRules.SCIENTIST_BUYER_INDEX], target + ScientistRules.MAX_DRAFT_ERROR_ML)
	return target if trade_available_ml() > reserve else 0

func trade_scientist_price_units(poured_ml: int) -> int:
	return ScientistRules.payout_units(trade_scientist_target_ml(), poured_ml)

func scientist_pour_local(order_id: int, poured_ml: int) -> void:
	if not peer or connecting or not trade_mode:
		return
	if multiplayer.is_server():
		_scientist_pour(1, order_id, poured_ml)
	else:
		scientist_pour_request.rpc_id(1, order_id, poured_ml)

@rpc("any_peer", "call_remote", "reliable")
func scientist_pour_request(order_id: int, poured_ml: int) -> void:
	if multiplayer.is_server():
		_scientist_pour(multiplayer.get_remote_sender_id(), order_id, poured_ml)

func _scientist_pour(id: int, order_id: int, poured_ml: int) -> void:
	if not trade_mode or not positions.has(id) or served_count != order_id:
		return
	var location: Vector2 = positions[id]
	if location.distance_to(Balance.TRADE_REGISTER) > Balance.TRADE_INTERACT_RADIUS:
		return
	var target := trade_scientist_target_ml()
	if target == 0:
		_send_scientist_status(id, "Точный налив для этого заказа недоступен.")
		return
	var price := ScientistRules.payout_units(target, poured_ml)
	if price == 0:
		_send_scientist_status(id, "Выберите объём в пределах ±50 мл от заказа.")
		return
	if tank_units < poured_ml:
		_send_scientist_status(id, "В баке недостаточно воды для выбранного объёма.")
		return
	if register_tokens + price > trade_till_capacity():
		_send_scientist_status(id, "Сначала освободите место в кассе для оплаты.")
		return
	if not _commit_trade_sale(order_id, poured_ml, price, poured_ml == target):
		return
	_send_world()
	_scientist_pour_effect(order_id, target, poured_ml, price)
	if positions.size() > 1:
		_scientist_pour_effect.rpc(order_id, target, poured_ml, price)

func _send_scientist_status(id: int, message: String) -> void:
	if id == 1:
		status.emit(message)
	else:
		_scientist_status.rpc_id(id, message)

@rpc("authority", "call_remote", "reliable")
func _scientist_status(message: String) -> void:
	status.emit(message)

@rpc("authority", "call_remote", "reliable")
func _scientist_pour_effect(order_id: int, target: int, poured: int, payout: int) -> void:
	if order_id <= _last_scientist_effect_order:
		return
	_last_scientist_effect_order = order_id
	scientist_pour_resolved.emit(target, poured, payout)

func _maybe_offer_buyer_event(order: int, buyer: int) -> void:
	var remaining := trade_available_ml()
	if event_kind != BuyerEventRules.EventKind.NONE or not buckets.has(true) or remaining <= 0:
		return
	var after_intro := not trade_intro_enabled or (intro_grant_paid and order >= TradeRules.INTRO_ROSTER.size())
	var selected := BuyerEventRules.event_for_order(event_seed, order, buyer, after_intro)
	if selected == BuyerEventRules.EventKind.KID_GIFT and remaining >= GIFT_ML * 2:
		event_kind = selected
		event_outcome = BuyerEventRules.kid_gift_outcome(event_seed, order)
		event_remaining_ms = GIFT_WINDOW_MS
	elif selected == BuyerEventRules.EventKind.TOURIST_PHOTO:
		event_kind = selected
		event_outcome = BuyerEventRules.GiftOutcome.INVALID
		event_remaining_ms = PHOTO_WINDOW_MS
		photo_participants_mask = 0
	else:
		return
	event_order_id = order
	_event_fraction_ms = 0.0

func _clear_gift() -> void:
	event_order_id = -1
	event_kind = BuyerEventRules.EventKind.NONE
	event_outcome = BuyerEventRules.GiftOutcome.INVALID
	event_remaining_ms = 0
	photo_participants_mask = 0
	_event_fraction_ms = 0.0

func _tick_gift(delta: float) -> void:
	var old_seconds := ceili(event_remaining_ms / 1000.0)
	_event_fraction_ms += delta * 1000.0
	var elapsed_ms := floori(_event_fraction_ms)
	_event_fraction_ms -= elapsed_ms
	event_remaining_ms = maxi(0, event_remaining_ms - elapsed_ms)
	if event_remaining_ms == 0:
		if event_kind == BuyerEventRules.EventKind.TOURIST_PHOTO:
			_finish_photo()
		else:
			_clear_gift()
			_send_world()
	elif old_seconds != ceili(event_remaining_ms / 1000.0) and positions.size() > 1:
		_sync_gift_offer.rpc(event_order_id, event_kind, event_remaining_ms, photo_participants_mask)

func photo_local(order_id: int) -> void:
	if not peer or connecting or not trade_mode:
		return
	if multiplayer.is_server():
		_join_photo(1, order_id)
	else:
		photo_request.rpc_id(1, order_id)

@rpc("any_peer", "call_remote", "reliable")
func photo_request(order_id: int) -> void:
	if multiplayer.is_server():
		_join_photo(multiplayer.get_remote_sender_id(), order_id)

func _join_photo(id: int, order_id: int) -> void:
	if not trade_mode or not positions.has(id) or event_kind != BuyerEventRules.EventKind.TOURIST_PHOTO or order_id != event_order_id or event_remaining_ms <= 0:
		return
	var location: Vector2 = positions[id]
	if location.distance_to(Balance.TRADE_REGISTER) > Balance.TRADE_INTERACT_RADIUS:
		return
	var bit := 1 << slot(id)
	if (photo_participants_mask & bit) != 0:
		return
	photo_participants_mask |= bit
	_send_world()

func _finish_photo() -> void:
	var order_id := event_order_id
	var participants := int((photo_participants_mask & 1) != 0) + int((photo_participants_mask & 2) != 0)
	arrival_snapshot = BuyerArrivalRules.photo_completed(arrival_snapshot, participants)
	_clear_gift()
	_send_world()
	_tourist_photo_effect(order_id, participants)
	if positions.size() > 1:
		_tourist_photo_effect.rpc(order_id, participants)

@rpc("authority", "call_remote", "reliable")
func _tourist_photo_effect(order_id: int, participants: int) -> void:
	if order_id <= _last_photo_effect_order:
		return
	_last_photo_effect_order = order_id
	tourist_photo_resolved.emit(participants)

func gift_local(order_id: int) -> void:
	_gift_local_choice(order_id, true)

func decline_gift_local(order_id: int) -> void:
	_gift_local_choice(order_id, false)

func _gift_local_choice(order_id: int, accept: bool) -> void:
	if not peer or connecting or not trade_mode:
		return
	if multiplayer.is_server():
		_gift_choice(1, order_id, accept)
	else:
		gift_request.rpc_id(1, order_id, accept)

@rpc("any_peer", "call_remote", "reliable")
func gift_request(order_id: int, accept: bool) -> void:
	if multiplayer.is_server():
		_gift_choice(multiplayer.get_remote_sender_id(), order_id, accept)

func _gift_choice(id: int, order_id: int, accept: bool) -> void:
	if not trade_mode or not positions.has(id) or event_kind != BuyerEventRules.EventKind.KID_GIFT or order_id != event_order_id or event_remaining_ms <= 0:
		return
	var location: Vector2 = positions[id]
	if location.distance_to(Balance.TRADE_REGISTER) > Balance.TRADE_INTERACT_RADIUS:
		return
	if not accept:
		_clear_gift()
		_send_world()
		return
	if tank_units < GIFT_ML or trade_available_ml() < GIFT_ML * 2:
		_send_gift_status(id, "Для подарка нужно 0,5 л в баке и ещё 0,5 л в запасе.")
		return
	var outcome := event_outcome
	var coin := TradeRules.SUBUNITS_PER_TOKEN if outcome == BuyerEventRules.GiftOutcome.FOUND_TOKEN else 0
	if coin > 0 and register_tokens + coin > trade_till_capacity():
		_send_gift_status(id, "Заберите выручку, чтобы освободить место для найденной монеты.")
		return
	tank_units -= GIFT_ML
	register_tokens += coin
	_clear_gift()
	_send_world()
	_buyer_gift_effect(order_id, outcome)
	if positions.size() > 1:
		_buyer_gift_effect.rpc(order_id, outcome)

func _send_gift_status(id: int, message: String) -> void:
	if id == 1:
		status.emit(message)
	else:
		_gift_status.rpc_id(id, message)

@rpc("authority", "call_remote", "reliable")
func _gift_status(message: String) -> void:
	status.emit(message)

@rpc("authority", "call_remote", "reliable")
func _buyer_gift_effect(order_id: int, outcome: int) -> void:
	if order_id <= _last_gift_effect_order:
		return
	_last_gift_effect_order = order_id
	buyer_gift_resolved.emit(outcome)

@rpc("authority", "call_remote", "reliable")
func _sync_gift_offer(order_id: int, kind: int, remaining_ms: int, photo_mask: int) -> void:
	event_order_id = order_id
	event_kind = kind
	event_remaining_ms = remaining_ms
	photo_participants_mask = photo_mask
	changed.emit()

func _bucket_action(player: int, location: Vector2) -> void:
	if not buckets[player]:
		if location.distance_to(Balance.SHOP) > Balance.SHOP_RADIUS or tokens < Balance.BUCKET_PRICE:
			return
		tokens -= Balance.BUCKET_PRICE
		buckets[player] = true
	elif location.distance_to(DRINK_AT) <= 1.8 and cargo[player] == 0 and water > 0:
		cargo[player] = mini(water, Balance.BUCKET_CAPACITY)
		water -= cargo[player]
	elif location.distance_to(Balance.DRAIN_INLET) <= 1.0 and cargo[player] > 0:
		tokens += cargo[player]
		cargo[player] = 0
	else:
		return
	_send_world()

func _drink(id: int) -> void:
	if not positions.has(id) or water <= 0:
		return
	var location: Vector2 = positions[id]
	var now := Time.get_ticks_msec()
	if location.distance_to(DRINK_AT) > 1.8 or now - int(last_drink.get(id, -Balance.SIP_INTERVAL_MS)) < Balance.SIP_INTERVAL_MS:
		return
	var player := slot(id)
	var sip := mini(water, mini(Balance.CAPACITY - fullness[player], Balance.CUP_SIP if cups[player] else 1))
	if sip <= 0:
		return
	last_drink[id] = now
	water -= sip
	fullness[player] += sip
	tokens += sip
	_send_world()

func _send_world() -> void:
	_refresh_queue_preview()
	if store and not store.save_world(self):
		status.emit("Не удалось записать автосохранение.")
	if positions.size() > 1:
		apply_world.rpc(water, tokens, fullness, cups, booth_users, pump_built, buckets, cargo, trade_mode, tank_units, tank_level, register_tokens, served_count, trade_quota_ml, register_level, intro_grant_paid, trade_intro_enabled, event_order_id, event_kind, event_remaining_ms, ocean_used_km3, ocean_used_ml, trade_queue_visible, trade_queue_wait_ms, photo_participants_mask, trade_photo_boost_percent, trade_photo_remaining_ms, trade_scientist_target_ml(), [trade_tool_tier(0), trade_tool_tier(1)], market, market_pipe_ready_ml, _market_head_wait, survey_mask, courier_done, courier_remaining_ms, tourism, resort, resort_credits, scoop_masks, scoop_equipped, odd_orders, odd_remaining_ms, odd_attempt, attractions, residents, resident_ship_level, resident_voyage_ms, spicy_stall_level, thirst_weather)
	changed.emit()

@rpc("authority", "call_remote", "reliable")
func apply_world(amount: int, wallet: int, levels: Array, equipment: Array, booths: Array, pump: bool, containers: Array, loads: Array, trade: bool, tank: int, upgrade: int, till: int, served: int, quota: int, till_level: int, grant_paid: bool, use_intro: bool, pending_order: int, pending_kind: int, remaining_ms: int, ocean_km3: int, ocean_ml: int, visible: int, wait_ms: int, photo_mask: int, boost_percent: int, boost_remaining_ms: int, scientist_target: int, personal_tiers: Array, market_state: Dictionary, line_ml: int, head_wait: float, surveyed: int, delivered: int, delivery_ms: int, tourism_state: Dictionary, resort_state: Dictionary, resort_funds: int, owned_scoops: Array, equipped_scoops: Array, odd_state: Dictionary, odd_clock: int, odd_ticket: int, attraction_levels: Dictionary, resident_styles: Array, ship_level: int, ferry_clock: int, food_level: int, weather_id: int) -> void:
	water = amount
	tokens = wallet
	pump_built = pump
	buckets = containers
	trade_tool_tiers = personal_tiers
	scoop_masks = [0, 0]
	scoop_equipped = [0, 0]
	if trade and owned_scoops.size() == 2 and equipped_scoops.size() == 2:
		for i in 2:
			scoop_masks[i] = ScoopGear.normalize_mask(owned_scoops[i])
			scoop_equipped[i] = ScoopGear.normalize_equipped(scoop_masks[i], int(personal_tiers[i]), equipped_scoops[i])
	market = market_state
	tourism = Tourism.normalize(tourism_state) if trade else Tourism.initial()
	resort = Infrastructure.normalize(resort_state) if trade else Infrastructure.initial()
	resort_credits = Infrastructure.normalize_credits(resort_funds) if trade else 0
	market_pipe_ready_ml = line_ml
	_market_head_wait = head_wait
	survey_mask = surveyed
	courier_done = delivered
	courier_remaining_ms = delivery_ms
	odd_orders = OddOrders.normalize(odd_state) if trade else OddOrders.initial()
	odd_remaining_ms = clampi(odd_clock, 0, OddOrders.TIMED_LIMIT_MS) if trade else 0
	odd_attempt = maxi(0, odd_ticket) if trade else 0
	attractions = Attractions.normalize(attraction_levels) if trade else Attractions.initial()
	residents.clear()
	if trade:
		for style in resident_styles:
			if style is int and style >= 0 and style < TradeRules.BUYER_VOLUMES_ML.size() and residents.size() < ResidentFerry.resident_capacity(tourism):
				residents.append(int(style))
	resident_ship_level = ResidentFerry.normalize_level(ship_level) if trade else 0
	resident_voyage_ms = clampi(ferry_clock, 0, ResidentFerry.BASE_VOYAGE_MS) if trade else 0
	spicy_stall_level = SpicyFood.normalize_level(food_level) if trade else 0
	thirst_weather = SpicyFood.normalize_weather(weather_id) if trade else 0
	cargo = loads
	trade_mode = trade
	tank_units = tank
	tank_level = upgrade
	register_tokens = till
	served_count = served
	trade_quota_ml = quota
	register_level = till_level
	intro_grant_paid = grant_paid
	trade_intro_enabled = use_intro
	event_order_id = pending_order
	event_kind = pending_kind
	event_remaining_ms = remaining_ms
	ocean_used_km3 = ocean_km3
	ocean_used_ml = ocean_ml
	trade_queue_visible = visible
	trade_queue_wait_ms = wait_ms
	photo_participants_mask = photo_mask
	trade_photo_boost_percent = boost_percent
	trade_photo_remaining_ms = boost_remaining_ms
	_scientist_target_replica = scientist_target
	fullness = levels
	cups = equipment
	booth_users = booths
	changed.emit()
