extends Node

signal changed
signal status(message: String)
signal resident_market_changed
signal ferry_changed
signal buyer_gift_resolved(outcome: int)
signal tourist_photo_resolved(participants: int)
signal scientist_pour_resolved(target_ml: int, poured_ml: int, payout_units: int)
signal lot_result(plot_id: int, ok: bool, message: String)
signal postcard_notice(message: String)

const UfoRaid = preload("res://events/ufo/ufo_raid.gd")
var ufo_raid := UfoRaid.new()
const Washer = preload("res://gameplay/washer/washer_state.gd")
const WasherChannel = preload("res://network/washer_channel.gd")
var washer := Washer.new()
var _washer_channel: WasherChannel

const START_WATER := 1000
const DRINK_AT := Vector2(0, -2)
const ShoreIntake = preload("res://gameplay/shore_intake_geometry.gd")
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
const SeaLevel = preload("res://economy/isle_sea_level.gd")
const Wardrobe = preload("res://resort_wear/wardrobe.gd")
var wardrobe := Wardrobe.initial()
var wardrobe_supported := false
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
const FerryCycle = preload("res://economy/isle_ferry_cycle.gd")
const FerryChannel = preload("res://network/ferry_channel.gd")
const SpicyFood = preload("res://economy/isle_spicy_food.gd")
const BuildLots = preload("res://economy/isle_build_lots.gd")
const PROTOCOL := 32 # Provisional .18 P32; .17 P31 remains separate.
const Hand = preload("res://economy/hand_loadout.gd")
const HandChannel = preload("res://network/hand_channel.gd")
const ActorContact = preload("res://gameplay/actor_contact.gd")
const HarborObstacles = preload("res://gameplay/harbor_obstacles.gd")
const ResortObstacles = preload("res://gameplay/resort_obstacles.gd")
const JumpChannel = preload("res://network/jump_channel.gd")
const DayClockChannel = preload("res://network/day_clock_channel.gd")
const PlotLotChannel = preload("res://network/plot_lot_channel.gd")
const Postcard = preload("res://economy/isle_photo_postcard.gd")
const PostcardChannel = preload("res://network/postcard_channel.gd")
const POSTCARD_WIRE_KEY := "_postcard_v1"
const POSTCARD_RX_MIN_MS := 55
const ResidentDemand = preload("res://economy/resident_market_demand.gd")
const ResidentRoute = preload("res://gameplay/resident_market_route.gd")
const ResidentMarketChannel = preload("res://network/resident_market_channel.gd")
const MARKET_TRACK_OUTBOUND := 1
const MARKET_TRACK_WAITING := 2
const MARKET_TRACK_RETURNING := 3
const MARKET_SLOT_EPS := 0.085
const MARKET_SYNC_SECONDS := 0.10
const MARKET_BLOCK_SECONDS := 6.0
const MARKET_MEAL_DWELL_SECONDS := 2.0
const MARKET_MEAL_SAMPLE_SECONDS := 0.25
const TradeBase = Balance.TradeBase
const BuyerWalk = preload("res://gameplay/buyer_walk_route.gd")
const MARKET_HOLDING_POINTS := TradeBase.HOLDING_POINTS
const JUMP_SPEED := 4.9
const GRAVITY := 14.0
const DOCK_ENTRY_MS := BuyerWalk.DOCK_TRAVEL_MS
var survey_mask := 0
var plot_lots := BuildLots.initial()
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
var ferry_cycle := FerryCycle.start()
var ferry_settled_recent: Array = []
var _ferry_channel: Node
var _ferry_push_ms := 0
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
var _hands: Array = [Hand.new(), Hand.new()]
var _hand_channel: Node
var _hand_input_serial:=0
var _hand_guest_serial:=0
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
# Transient, never persisted. Only the host integrates height and velocity.
var feet_y := {}
var _vertical_speed := {}
var _jump_channel: JumpChannel
var _day_clock: DayClockChannel
var _plot_lot_channel: PlotLotChannel
var _postcard_channel: PostcardChannel
var _postcard := Postcard.initial()
var _postcard_remote_enabled := false
var _postcard_rx_ms := [-1000, -1000]
var _postcard_rx_generation := [-1, -1]
var _postcard_generation := 0
var _postcard_ack_site := -1
var _postcard_ack_ms := 0
var _postcard_ack_at := -1000
var _resident_market_channel: ResidentMarketChannel
var resident_market_tracks := {}
var resident_market_tickets := {}
var _resident_demand := ResidentDemand.initial()
var _resident_jobs := {}
var _resident_meals := {}
var _resident_market_position_provider: Callable
var _resident_market_revision := 0
var _resident_market_pulse := 0.0
var _resident_market_scan := 0.0
var _resident_market_fraction_ms := 0.0
var _resident_market_food_scan := 0.0
var _obstacle_key: Array = []
var _obstacles: Array = []
var freight := preload("res://voyage/channel.gd").new()
var directions := {}
var last_drink := {}
var peer: ENetMultiplayerPeer
var elapsed := 0.0
var input_elapsed := 0.0
var connecting := false
var connection_time := 0.0

func _ready() -> void:
	_washer_channel = WasherChannel.new()
	_washer_channel.name = &"RegisterWasher"
	add_child(_washer_channel)
	freight.name = "SeaFreight"
	add_child(freight)
	_hand_channel = HandChannel.new()
	_hand_channel.name = "IslandHands"
	add_child(_hand_channel)
	_day_clock = DayClockChannel.new()
	_day_clock.name = "IslandDayClock"
	add_child(_day_clock)
	_day_clock.close_clock()
	_jump_channel = JumpChannel.new()
	_jump_channel.name = "IslandJump"
	add_child(_jump_channel)
	_plot_lot_channel = PlotLotChannel.new()
	_plot_lot_channel.name = "IslandBuildLots"
	add_child(_plot_lot_channel)
	_postcard_channel = PostcardChannel.new()
	_postcard_channel.name = "IslandPostcard"
	add_child(_postcard_channel)
	_ferry_channel = FerryChannel.new()
	_ferry_channel.name = "IslandFerry"
	add_child(_ferry_channel)
	_resident_market_channel = ResidentMarketChannel.new()
	_resident_market_channel.name = "IslandResidentMarket"
	add_child(_resident_market_channel)
	multiplayer.peer_connected.connect(_joined)
	multiplayer.peer_disconnected.connect(_left)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(func(): close("Не удалось подключиться. Проверьте адрес, порт и VPN."))
	multiplayer.server_disconnected.connect(func(): close("Хост завершил сеанс."))

func open(host: bool, address: String, port: int, storage: WorldStore = null, resume := false, start_trade := false, local_room_only := false) -> void:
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
	if host and local_room_only:
		peer.set_bind_ip("127.0.0.1")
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
		_restore_hands(saved.get("hand_layout"))
		wardrobe = Wardrobe.restore(saved.get(Wardrobe.KEY)) if trade_mode else Wardrobe.initial()
		wardrobe_supported = trade_mode
		cargo = saved.get("cargo", [0, 0])
		freight.reset(saved.get(freight.SAVE_KEY),saved.get("freight_berth_v1"))
		tank_units = saved.get("tank_units", 0)
		tank_level = saved.get("tank_level", 0)
		market = saved.get("market", Growth.initial()) if trade_mode else Growth.initial()
		tourism = saved.get("tourism", Tourism.initial()) if trade_mode else Tourism.initial()
		resort = saved.get("resort", Infrastructure.initial()) if trade_mode else Infrastructure.initial()
		resort_credits = int(saved.get("resort_credits", 0)) if trade_mode else 0
		survey_mask = int(saved.get("survey_mask", 0)) if trade_mode else 0
		plot_lots = BuildLots.normalize(saved.get("plot_lots"), trade_mode)
		_postcard = Postcard.initial(saved.get("postcard_mask") if trade_mode else 0)
		courier_done = int(saved.get("courier_done", 0)) if trade_mode else 0
		odd_orders = OddOrders.normalize(saved.get("odd_orders", OddOrders.initial())) if trade_mode else OddOrders.initial()
		attractions = Attractions.normalize(saved.get("attractions", Attractions.initial())) if trade_mode else Attractions.initial()
		resident_ship_level = ResidentFerry.normalize_level(saved.get("resident_ship_level", 0)) if trade_mode else 0
		spicy_stall_level = SpicyFood.normalize_level(saved.get("spicy_stall_level", 0)) if trade_mode else 0
		residents.assign(saved.get("residents", []) if trade_mode else [])
		ferry_cycle = FerryCycle.recover(saved.get("ferry_state"), residents.size(), tourism, resident_ship_level) if trade_mode else FerryCycle.start()
		resident_voyage_ms = int(ferry_cycle.left_ms) if int(ferry_cycle.phase) == FerryCycle.APPROACH else 0
		register_tokens = saved.get("register_tokens", 0)
		served_count = saved.get("served_count", 0)
		if trade_mode: washer.restore(saved.get(Washer.SAVE))
		var fresh_arrivals := BuyerArrivalRules.initial(served_count)
		fresh_arrivals["version"] = 1
		arrival_snapshot = saved.get("arrival_snapshot", fresh_arrivals)
		_refresh_queue_preview()
		fullness = saved.get("fullness", [0, 0])
		cups = saved.get("cups", [false, false])
		_island_events.configure(event_seed, ISLAND_EVENT_SITES)
		positions[1] = Balance.TradeBase.SPAWNS[0] if trade_mode else Vector2(-1, -1)
		if trade_mode: freight.rejoin(1)
		if trade_mode and _day_clock != null:
			_day_clock.start_host(saved.get("day_clock_ms"))
			ufo_raid.restore(saved.get(UfoRaid.SAVE))
		status.emit("Мир восстановлен." if resume else "Мир создан. Ожидание гостя.")
		if store and not resume and not _save_session_world():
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
	if store and not _save_session_world():
		message = "Не удалось записать последнее сохранение."
	store = null
	freight.reset(null)
	pending_peer = 0
	guest_profile = ""
	connecting = false
	if peer:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		peer.close()
		peer = null
	if _day_clock != null:
		_day_clock.close_clock()
	ufo_raid.restore(null)
	washer.restore(null)
	positions.clear()
	feet_y.clear()
	_vertical_speed.clear()
	directions.clear()
	last_drink.clear()
	tokens = 0
	pump_built = false
	buckets = [false, false]
	trade_tool_tiers = [0, 0]
	scoop_masks = [0, 0]
	scoop_equipped = [0, 0]
	_hands = [Hand.new(),Hand.new()]
	_hand_input_serial=0
	_hand_guest_serial=0
	market = Growth.initial()
	tourism = Tourism.initial()
	resort = Infrastructure.initial()
	resort_credits = 0
	_dock_eta_ms.clear()
	survey_mask = 0
	plot_lots = BuildLots.initial()
	_postcard = Postcard.initial()
	_postcard_remote_enabled = false
	_postcard_rx_ms = [-1000, -1000]
	_postcard_rx_generation = [-1, -1]
	_postcard_generation = 0
	_postcard_ack_site = -1
	_postcard_ack_ms = 0
	_postcard_ack_at = -1000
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
	ferry_cycle = FerryCycle.start()
	ferry_settled_recent.clear()
	_reset_resident_market()
	_ferry_push_ms = 0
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
	wardrobe=Wardrobe.initial()
	wardrobe_supported=false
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
		if store and not _save_session_world():
			guest_profile = ""
			slot_result.rpc_id(id, "Хосту не удалось сохранить привязку профиля.")
			return
	pending_peer = 0
	_hand_guest_serial=0 # serial belongs to this admitted connection
	positions[id] = Balance.TradeBase.SPAWNS[1] if trade_mode else Vector2(1, -1)
	if trade_mode:freight.rejoin(id)
	slot_result.rpc_id(id, "")
	status.emit("Гость в игре.")
	_send_world()
	if trade_mode: freight.publish()
	apply_island_state.rpc_id(id, island_event, island_tide_mm)
	if trade_mode and _ferry_channel != null:
		_ferry_channel.snapshot.rpc_id(id, ferry_cycle, ferry_settled_recent)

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
		if _day_clock != null:
			_day_clock.forget_peer(id)
		freight.forget(id)
		positions.erase(id)
		feet_y.erase(id)
		_vertical_speed.erase(id)
		directions.erase(id)
		last_drink.erase(id)
		Postcard.cancel(_postcard, 1)
		_postcard_rx_ms[1] = -1000
		_postcard_rx_generation[1] = -1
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

func _trade_obstacles() -> Array:
	var key := [market.ad, tourism.port, tourism.beach, tourism.cabins, attractions.statue, attractions.tower, attractions.fountain, spicy_stall_level, plot_lots.duplicate()]
	if key != _obstacle_key:
		_obstacle_key = key
		_obstacles = HarborObstacles.obstacles(market, tourism)
		_obstacles.append_array(ResortObstacles.obstacles(tourism, attractions, spicy_stall_level))
		_obstacles.append_array(BuildLots.movement_shapes(plot_lots))
	return _obstacles

func actor_foot_y(id: int) -> float:
	if feet_y.has(id):
		return float(feet_y[id])
	return OpenMap.foot_y(positions.get(id, Vector2.ZERO))

func actor_airborne(id: int) -> bool:
	return _vertical_speed.has(id)

func jump_local() -> void:
	if not peer or connecting or not trade_mode or not positions.has(multiplayer.get_unique_id()):
		return
	if multiplayer.is_server():
		_start_jump(1)
	else:
		_jump_channel.request_jump.rpc_id(1)

func _start_jump(id: int) -> bool:
	if freight.aboard(id): return false
	if not trade_mode or not positions.has(id) or _vertical_speed.has(id) or booth_users.has(slot(id)):
		return false
	var at: Vector2 = positions[id]
	var height := actor_foot_y(id) - OpenMap.foot_y(at)
	if ActorContact.ceiling(at, _trade_obstacles(), height) <= height + 0.001:
		return false
	_vertical_speed[id] = JUMP_SPEED
	return true

func _move_trade_actor(id: int, intent: Vector2, delta: float, surface: float) -> void:
	if intent.is_zero_approx() and not _vertical_speed.has(id) and not feet_y.has(id):
		return
	var shapes := _trade_obstacles()
	var at: Vector2 = positions[id]
	var ground_before := OpenMap.foot_y(at)
	var y := float(feet_y.get(id, ground_before))
	var above := y - ground_before
	if not intent.is_zero_approx():
		var target := at + intent * 3.5 * delta * OpenMap.walk_speed(at, surface)
		at = OpenMap.walk(at, target, surface, shapes, above)
		positions[id] = at
	var ground := OpenMap.foot_y(at)
	var floor_y := ground
	if above > 0.0 or _vertical_speed.has(id):
		# On a sloping approach the top remains the same *local* offset even
		# when the absolute ground has risen or fallen during this step.
		var probe := y-ground if _vertical_speed.has(id) else above
		floor_y += ActorContact.support(at, shapes, probe)
	if not _vertical_speed.has(id):
		var same_surface := above > 0.0 and absf((floor_y - ground) - above) < 0.006
		if not feet_y.has(id) or same_surface or y - floor_y < 0.012:
			if floor_y > ground + 0.001:
				feet_y[id] = floor_y
			else:
				feet_y.erase(id)
			return
		_vertical_speed[id] = 0.0 # walked off a raised surface
	var v := float(_vertical_speed[id])
	var next_y := y + v*delta - 0.5*GRAVITY*delta*delta
	var next_v := v - GRAVITY*delta
	if v > 0.0:
		var limit := ground + ActorContact.ceiling(at, shapes, y-ground)
		var rise_time := minf(delta, v/GRAVITY)
		if y + v*rise_time - 0.5*GRAVITY*rise_time*rise_time >= limit:
			next_y = minf(next_y, limit)
			next_v = minf(next_v, 0)
	if next_y <= floor_y and next_v <= 0.0:
		_vertical_speed.erase(id)
		if floor_y > ground + 0.001:
			feet_y[id] = floor_y
		else:
			feet_y.erase(id)
	else:
		feet_y[id] = maxf(next_y, ground)
		_vertical_speed[id] = next_v

func _physics_process(delta: float) -> void:
	if peer and not multiplayer.is_server() and trade_mode:
		ufo_raid.advance_visual(delta)
		washer.visual_tick(delta)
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
	if trade_mode: freight.tick(delta)
	for id in positions:
		if freight.aboard(id):continue
		if booth_users.has(slot(id)):
			continue
		var intent: Vector2 = directions.get(id, Vector2.ZERO)
		if trade_mode:
			_move_trade_actor(id, intent, delta, _local_water_surface())
		elif not intent.is_zero_approx():
			positions[id] = (Vector2(positions[id]) + intent * 3.5 * delta).clamp(-LIMIT,LIMIT)
	for i in booth_users.size():
		if booth_users[i] >= 0:
			booth_time[i] -= delta
			if booth_time[i] <= 0.0:
				fullness[booth_users[i]] = 0
				booth_users[i] = -1
				_send_world()
	# Progress for this physics step uses the existing rate, never a boost
	# activated by a photo resolving at the end of the same step.
	if trade_mode:
		if washer.tick_host(delta): _send_world()
		_tick_resident_market(delta)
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
			apply_positions.rpc(positions, feet_y, _vertical_speed.keys())
		changed.emit()

func trade_sea_surface_y() -> float:
	return SeaLevel.surface_y(ocean_used_km3,ocean_used_ml,island_tide_mm)

func trade_sea_drawdown_m() -> float:
	return SeaLevel.drawdown_m(ocean_used_km3,ocean_used_ml)

func _local_water_surface() -> float:
	return trade_sea_surface_y()

func day_clock_save_ms() -> int:
	return _day_clock.saved_ms() if _day_clock != null else DayClockChannel.Clock.START_MS

func visual_day_ms() -> float:
	return _day_clock.visual_ms() if _day_clock != null else float(DayClockChannel.Clock.START_MS)

func washer_save() -> Array:
	return washer.persist()

func washer_available() -> bool:
	return trade_mode and peer != null and not connecting and (multiplayer.is_server() or washer.offered)

func washer_facing(at: Vector2, foot_y: float, look: Vector3) -> bool:
	if not look.is_finite() or not at.is_finite() or not is_finite(foot_y) or absf(look.length_squared()-1.0)>0.03: return false
	var eye := Vector3(at.x,foot_y+1.65,at.y)
	var spot := Vector3(TradeBase.CHECKOUT_FRAME.x - .2, OpenMap.ground_y(TradeBase.CHECKOUT_FRAME)+.83, TradeBase.CHECKOUT_FRAME.y+.49)
	return look.dot(eye.direction_to(spot)) >= .62

func washer_operator_ready(id: int) -> bool:
	if freight.aboard(id):return false
	if not positions.has(id): return false
	var seat := slot(id)
	return Washer.legal_operator(seat, booth_users.has(seat), int(cargo[seat]), actor_airborne(id))

func washer_trigger_local(look: Vector3) -> void:
	if not washer_available(): return
	if multiplayer.is_server(): washer_receive(1,washer.serial,look)
	else: _washer_channel.trigger.rpc_id(1,washer.serial,look)

func washer_receive(id: int, expected: int, look: Vector3) -> void:
	if not washer_available() or not multiplayer.is_server() or not positions.has(id): return
	var seat := slot(id)
	var pos: Vector2 = positions[id]
	if not washer_operator_ready(id) or not Washer.at_station(pos) or not washer_facing(pos,actor_foot_y(id),look): return
	var debit := washer.pay_pulse(seat,expected,tank_units,trade_quote_ml())
	if debit == 0: return
	tank_units -= debit
	market_pipe_ready_ml = mini(market_pipe_ready_ml,tank_units)
	_send_world()

func ufo_save_calendar() -> Array:
	return ufo_raid.calendar()

func _tick_island(delta: float) -> void:
	if _day_clock != null:
		var old_clock := _day_clock.saved_ms()
		_day_clock.tick_host(delta, positions.size() > 1)
		var prev_rev := ufo_raid.revision
		if ufo_raid.active() or old_clock < UfoRaid.START_AT and _day_clock.saved_ms() >= UfoRaid.START_AT:
			# Preserve at least one current order and the early-game first litre.
			var reserve := maxi(1000, trade_quote_ml(served_count))
			var eligible_count := served_count
			if not ufo_raid.active():
				var other := get_node_or_null("../NessieEvent")
				if other != null and other.has_method("is_active") and other.call("is_active"):
					eligible_count = 0 # consume this night's opportunity without a second event
			var debit := ufo_raid.advance(old_clock, _day_clock.saved_ms(), delta, event_seed, eligible_count, tank_units, reserve)
			tank_units -= debit
			market_pipe_ready_ml = mini(market_pipe_ready_ml, tank_units)
		else:
			ufo_raid.advance(old_clock, _day_clock.saved_ms(), delta, event_seed, served_count, tank_units, 1000)
		if ufo_raid.revision != prev_rev:
			_send_world()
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
	var water := SeaLevel.surface_y(ocean_used_km3,ocean_used_ml,next_tide)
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
	if int(snapshot.get("kind", 0)) == IslandEvents.Kind.GULL_SWARM:
		if washer.consider_gull(int(snapshot.id),served_count,visual_day_ms()): _send_world(false)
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
func apply_positions(snapshot: Dictionary, elevations: Dictionary = {}, airborne: Array = []) -> void:
	positions = snapshot
	feet_y = elevations
	_vertical_speed.clear()
	for id in airborne:
		_vertical_speed[id] = 0.0 # replica uses membership for animation, never integrates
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
	if freight.aboard(id):return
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

func _restore_hands(layout: Variant) -> void:
	if Hand.validate(layout,scoop_masks,trade_tool_tiers,scoop_equipped):
		_hands=Hand.unpack(layout)
	else:
		_hands=[]
		for seat in 2:
			_hands.append(Hand.from_legacy(scoop_masks[seat], trade_tool_tiers[seat], scoop_equipped[seat]))

func hand_slots(seat:int)->Array:
	return _hands[seat].row.duplicate() if seat==0 or seat==1 else []
func hand_active_slot(seat:int)->int:
	return _hands[seat].active if seat==0 or seat==1 else -1
func hand_item_owned(seat:int,item:int)->bool:
	return trade_mode and (seat==0 or seat==1) and Hand.owns(scoop_masks[seat],trade_tool_tier(seat),item)
func trade_holding_compass(seat:int)->bool:
	return trade_mode and hand_active_slot(seat)==0
func trade_can_pour(seat:int)->bool:
	return trade_mode and (seat==0 or seat==1) and not trade_holding_compass(seat) and cargo[seat]>0 and tank_units<tank_capacity()
func hand_slot_local(index:int)->void:
	_hand_local(index,-1)
func hand_assign_local(index:int,item:int)->void:
	if item>=0 and item<=4:
		_hand_local(index,item)
func _hand_local(index:int,item:int)->void:
	if not trade_mode or not peer or connecting or not positions.has(multiplayer.get_unique_id()): return
	var id:=multiplayer.get_unique_id()
	var rev:int=_hands[slot(id)].revision
	if multiplayer.is_server():
		_hand_request(id,index,item,rev)
	elif item==-1:
		if index<0 or index>Hand.SLOTS:return
		var represented:int=Hand.COMPASS if index==0 else _hands[slot(id)].row[index-1]
		if represented==Hand.EMPTY:return
		_hand_input_serial+=1
		_hand_channel.quick_select.rpc_id(1,index,represented,rev,_hand_input_serial)
	else:
		_hand_channel.request.rpc_id(1,index,item,rev)
func _hand_quick_select(id:int,index:int,expected_item:int,seen_revision:int,serial:int)->void:
	if not peer or not multiplayer.is_server() or not trade_mode or not positions.has(id) or slot(id)!=1:return
	# Reliable order + increasing connection-local serial means a burst may
	# cross older key selections, never an intervening bind/ownership change.
	if serial<=_hand_guest_serial or index<0 or index>Hand.SLOTS:return
	_hand_guest_serial=serial
	var h=_hands[1]
	if seen_revision<h.last_binding_revision or seen_revision>h.revision:return
	var represented:int=Hand.COMPASS if index==0 else h.row[index-1]
	if expected_item!=represented or represented==Hand.EMPTY:return
	_hand_request(id,index,-1,h.revision)
func _hand_request(id:int,index:int,item:int,expected_rev:int)->void:
	if not peer or not multiplayer.is_server() or not trade_mode or not positions.has(id):return
	var seat:=slot(id)
	var h=_hands[seat]
	if h.revision!=expected_rev:return
	var held:int=trade_scoop_kit(seat)
	var previous=h.packed()
	if item==-1:
		if not h.select_slot(index,held,int(cargo[seat])):return
	else:
		if Vector2(positions[id]).distance_to(Balance.TRADE_SHOP)>Balance.TRADE_INTERACT_RADIUS:return
		if not h.assign(index,item,held,scoop_masks[seat],trade_tool_tier(seat),cargo[seat]):return
	if h.active>0:
		scoop_equipped[seat]=int(h.row[h.active-1])-1
	elif not h.row.has(held+1):
		scoop_equipped[seat]=ScoopGear.BASE
	# Persist edits immediately. Hotkeys are cheap: no disk write for each
	# glance at the compass. Normal autosave / quit stores selection and cargo.
	if item!=-1 and store and not _save_session_world():
		for j in Hand.SLOTS:h.row[j]=int(previous[j+1])
		h.active=previous[0]
		scoop_equipped[seat]=held
		status.emit("Не удалось сохранить назначение слота.")
		return
	h.revision+=1
	if item!=-1:h.last_binding_revision=h.revision
	_send_world(false)

func trade_can_fill(player: int) -> bool:
	return not trade_holding_compass(player) and trade_vessel_can_fill(player)

func trade_vessel_can_fill(player:int)->bool:
	if not trade_mode or player < 0 or player >= cargo.size():
		return false
	var tier := trade_tool_tier(player)
	return trade_ocean_can_draw() and int(cargo[player]) < trade_carry_capacity(player) and (cargo[player] == 0 or ScoopGear.permits_refill(tier, trade_scoop_kit(player)))

# Host passes the admitted mover's own position; Main uses that same
# replicated position for the prompt. Water height and hit are never client claims.
func trade_intake_probe(at: Vector2, player: int) -> Dictionary:
	if not trade_mode or freight.Routes.GANGWAY.has_point(at) or not at.is_finite() or player < 0 or player >= cargo.size():
		return {"ok": false, "reason": ShoreIntake.RESULT_POSITION, "edge": Vector2.INF, "target": Vector3.INF}
	for actor in positions:
		var id := int(actor)
		var known: Vector2 = positions[id]
		if slot(id) == player and known.is_equal_approx(at):
			return ShoreIntake.evaluate(known, _local_water_surface(), trade_scoop_kit(player),
				not actor_airborne(id), actor_foot_y(id), _trade_obstacles())
	return {"ok": false, "reason": ShoreIntake.RESULT_POSITION, "edge": Vector2.INF, "target": Vector3.INF}

func trade_can_draw_at(at: Vector2, player: int) -> bool:
	return trade_can_fill(player) and bool(trade_intake_probe(at, player).ok)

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
		_reserve_resident_market_order()
		arrival_snapshot = BuyerArrivalRules.advance(arrival_snapshot, elapsed_ms, _visitor_arrival_percent(), roundi(100.0*washer.buyer_rate()))
	_refresh_queue_preview()
	if trade_queue_visible > old_visible and int(tourism.port) > 0:
		for i in range(old_visible, trade_queue_visible):
			if not resident_market_tickets.has(served_count + i):
				_dock_eta_ms[served_count + i] = DOCK_ENTRY_MS
		if old_visible == 0 and not resident_market_tickets.has(served_count):
			_market_head_wait = DOCK_ENTRY_MS
	elif old_visible == 0 and trade_queue_visible > 0 and int(market.stall) > 0 and not resident_market_tickets.has(served_count):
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
	var current := served_count if order_id < 0 else order_id
	var ticket: Dictionary = resident_market_tickets.get(current,{})
	if not ticket.is_empty():
		return int(ticket.style)
	return TradeRules.buyer_index(current, trade_intro_enabled)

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
	if freight.aboard(id):return # No workshop/wardrobe transactions from a moving deck.
	if not trade_mode or not positions.has(id):
		return
	var location: Vector2 = positions[id]
	# The laptop is a physical workshop station; no external network is used.
	var station := Tourism.AD_TERMINAL_SITE if item == "advertising" else Balance.TRADE_SHOP
	var radius := Tourism.AD_TERMINAL_RADIUS if item == "advertising" else Balance.TRADE_INTERACT_RADIUS
	if location.distance_to(station) > radius:
		return
	var player := slot(id)
	if item.begins_with("wardrobe_"):
		var outfit := Wardrobe.ITEMS.find(item)
		var proposal := Wardrobe.propose(wardrobe, player, outfit, expected_level, tokens, TradeRules.SUBUNITS_PER_TOKEN)
		if proposal.is_empty(): return
		var old_row:=wardrobe
		var old_wallet:=tokens
		wardrobe = proposal.row
		tokens = proposal.wallet
		if not _save_session_world():
			wardrobe=old_row
			tokens=old_wallet
			return
		_send_world(false)
		return
	elif item.begins_with("scoop_buy_") or item.begins_with("scoop_equip_"):
		if not _buy_or_equip_scoop(player, item, expected_level):
			return
	elif item == "bucket" or item == "tool":
		var tier := trade_tool_tier(player)
		if cargo[player] != 0: return # never resize a filled personal vessel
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
		_hands[player].add_owned(kit+1)
		_hands[player].revision+=1
		_hands[player].last_binding_revision=_hands[player].revision
	else:
		if not ScoopGear.can_equip(mask,tier,kit) or (int(cargo[player])!=0 and kit!=expected):
			return false
		var h=_hands[player]
		if not h.row.has(kit+1):h.add_owned(kit+1)
		var dest:int=h.row.find(kit+1)+1
		if dest<1 or h.active==dest:return false
		h.active=dest
		h.revision+=1
		h.last_binding_revision=h.revision
		scoop_equipped[player] = kit
	return true

func costume_id(seat:int)->int:
	return Wardrobe.chosen(wardrobe,seat)

func costume_save()->Array:
	return wardrobe.duplicate()

func _visitor_arrival_percent() -> int:
	# Weather and completed meals apply to the real resident lane only.
	var base := Growth.ad_arrival_percent(int(market.ad)) + Tourism.bonus_percent(tourism) + Infrastructure.arrival_bonus_percent(resort) + Attractions.arrival_bonus_percent(attractions) + BuildLots.arrival_bonus_percent(plot_lots)
	return Wardrobe.adjusted_rate(base,wardrobe,positions.size()>1,washer.buyer_rate())

func trade_head_ready() -> bool:
	return _resident_market_slot_ready() and ((int(market.stall) == 0 and int(tourism.port) == 0) or _market_head_wait <= 0.0)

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
	if freight.aboard(id):return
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
	if not trade_mode or not is_finite(delta) or delta <= 0.0 or int(tourism.port) < 1:
		return
	_resident_ferry_fraction_ms += clampf(delta, 0.0, 60.0) * 1000.0
	var elapsed_ms := floori(_resident_ferry_fraction_ms)
	if elapsed_ms == 0:
		return
	_resident_ferry_fraction_ms -= elapsed_ms
	var old_seconds := ceili(resident_voyage_ms / 1000.0)
	var events := FerryCycle.tick(ferry_cycle, elapsed_ms, residents.size(), tourism, resident_ship_level, event_seed)
	var enrolled := false
	for event in events:
		if event.type != &"settled":
			continue
		var ticket: Dictionary = event.ticket
		var resident_index := residents.size()
		residents.append(int(ticket.style))
		ferry_settled_recent.append({"ticket": int(ticket.id), "resident": resident_index})
		if ferry_settled_recent.size() > ResidentFerry.MAX_RESIDENTS:
			ferry_settled_recent.pop_front()
		enrolled = true
	resident_voyage_ms = int(ferry_cycle.left_ms) if int(ferry_cycle.phase) == FerryCycle.APPROACH else 0
	_ferry_push_ms += elapsed_ms
	if _ferry_push_ms >= 250 or not events.is_empty():
		_ferry_push_ms = 0
		if positions.size() > 1 and _ferry_channel != null:
			_ferry_channel.snapshot.rpc(ferry_cycle, ferry_settled_recent)
		ferry_changed.emit()
	if enrolled:
		_send_world()
	elif old_seconds != ceili(resident_voyage_ms / 1000.0):
		_publish_resident_clock()

func apply_ferry_snapshot(state: Dictionary, recently_settled: Array) -> void:
	if not trade_mode:
		return
	ferry_cycle = state
	ferry_settled_recent = recently_settled
	ferry_changed.emit()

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

func postcard_is_available() -> bool:
	return trade_mode and not connecting and peer != null and (multiplayer.is_server() or _postcard_remote_enabled)

func postcard_mask() -> int:
	return int(_postcard.mask)

func postcard_progress_local(site: int) -> int:
	if not postcard_is_available() or Postcard.has_shot(postcard_mask(), site):
		return 0
	if multiplayer.is_server():
		return Postcard.progress_for(_postcard, 0, site)
	return _postcard_ack_ms if _postcard_ack_site == site and Time.get_ticks_msec()-_postcard_ack_at <= Postcard.SAMPLE_GAP_MS else 0

func postcard_sample_local(site: int, look: Vector3) -> void:
	if not postcard_is_available():
		return
	if multiplayer.is_server():
		_postcard_take_sample(1, site, look, _postcard_generation)
	else:
		_postcard_channel.lens.rpc_id(1, site, look, _postcard_generation)

func postcard_release_local() -> void:
	_postcard_generation += 1
	_postcard_ack_site = -1
	_postcard_ack_ms = 0
	if not postcard_is_available():
		return
	if multiplayer.is_server():
		Postcard.cancel(_postcard, 0)
	else:
		# Ordered with aim. The next press also carries the new generation,
		# so it resets focus even if the release packet was lost.
		_postcard_channel.lens.rpc_id(1, -1, Vector3.ZERO, _postcard_generation)

func _postcard_take_sample(id: int, site: int, look: Vector3, generation: int) -> void:
	if freight.aboard(id):return
	if not trade_mode or not positions.has(id):
		return
	var player := slot(id)
	if generation < 0 or generation < int(_postcard_rx_generation[player]):
		return
	if generation > int(_postcard_rx_generation[player]):
		_postcard_rx_generation[player] = generation
		Postcard.cancel(_postcard, player)
	if site < 0:
		Postcard.cancel(_postcard, player)
		return
	if site >= Postcard.SITE_COUNT:
		return
	var now := Time.get_ticks_msec()
	if now - int(_postcard_rx_ms[player]) < POSTCARD_RX_MIN_MS:
		return
	_postcard_rx_ms[player] = now
	var at: Vector2 = positions[id]
	var eye := Postcard.player_eye(at, actor_foot_y(id))
	var before := postcard_mask()
	var grounded := not actor_airborne(id) and not booth_users.has(player)
	var result := Postcard.sample(_postcard, player, site, eye, look, now, grounded)
	if id != 1:
		# Only a peer already using the opted-in RPC ever receives a reply.
		_postcard_channel.exposure.rpc_id(id, site, int(result.held_ms))
	if not bool(result.recorded):
		return
	var reward := int(result.tokens) * TradeRules.SUBUNITS_PER_TOKEN
	var wallet := tokens
	if reward > MAX_TRADE_COUNTER-wallet:
		_postcard.mask = before
		_postcard_save_failed(id, site, "Кошелёк заполнен. Освободите место для награды.")
		return
	tokens += reward
	# The mask and exact reward commit together, including the last frame.
	# _save_session_world also canonicalizes temporary resident queue entries.
	if not _save_session_world():
		_postcard.mask = before
		tokens = wallet
		_postcard_save_failed(id, site, "Кадр не сохранился. Жетоны не начислены.")
		return
	_send_world(false)

func _postcard_save_failed(id: int, site: int, message: String) -> void:
	if id == 1:
		postcard_notice.emit(message)
	else:
		_postcard_channel.exposure.rpc_id(id, site, 0)
		_postcard_channel.notice.rpc_id(id, message)

func _postcard_apply_exposure(site: int, held_ms: int) -> void:
	if postcard_is_available() and site >= 0 and site < Postcard.SITE_COUNT:
		_postcard_ack_site = site
		_postcard_ack_ms = clampi(held_ms, 0, Postcard.HOLD_MS)
		_postcard_ack_at = Time.get_ticks_msec()

func lot_near(at: Vector2) -> int:
	return BuildLots.near(at) if trade_mode else -1

func lot_quote(plot_id: int) -> Dictionary:
	if not trade_mode or not BuildLots.valid_id(plot_id):
		return {}
	@warning_ignore("integer_division")
	var whole_tokens := tokens / TradeRules.SUBUNITS_PER_TOKEN
	return BuildLots.quote(plot_id, int(plot_lots[plot_id]), survey_mask, whole_tokens)

func lot_action_local(plot_id: int, kind: int, expected_revision: int) -> void:
	if not peer or connecting or not trade_mode:
		lot_result.emit(plot_id, false, "Стройка доступна только в открытом мире торговли.")
		return
	if multiplayer.is_server():
		_lot_action(1, plot_id, kind, expected_revision)
	else:
		_plot_lot_channel.request.rpc_id(1, plot_id, kind, expected_revision)

func _lot_action(id: int, plot_id: int, kind: int, expected_revision: int) -> void:
	if freight.aboard(id):return
	# Admission and physical location are checked against the host position,
	# never coordinates provided by the caller or a panel that was left open.
	if not positions.has(id):
		return
	if not trade_mode or not BuildLots.valid_id(plot_id) or BuildLots.near(positions[id]) != plot_id or booth_users.has(slot(id)):
		_reply_lot(id, plot_id, false, "Подойдите к табличке нужного участка.")
		return
	var current := int(plot_lots[plot_id])
	if expected_revision != current:
		_reply_lot(id, plot_id, false, "Участок уже изменился. Откройте свежий план.")
		return
	@warning_ignore("integer_division")
	var wallet := tokens / TradeRules.SUBUNITS_PER_TOKEN
	var reason := BuildLots.action_issue(current, BuildLots.surveyed(plot_id, survey_mask), wallet, kind)
	if not reason.is_empty():
		_reply_lot(id, plot_id, false, reason)
		return
	if kind != BuildLots.NONE:
		for at in positions.values():
			if BuildLots.blocks_new_build(plot_id, kind, at):
				_reply_lot(id, plot_id, false, "Сначала освободите место под зданием.")
				return
	var cost := BuildLots.action_cost(kind) * TradeRules.SUBUNITS_PER_TOKEN
	var prior_tokens := tokens
	tokens -= cost
	plot_lots[plot_id] = BuildLots.CLEARED if kind == BuildLots.NONE else kind + 1
	# Persist the resulting wallet and plot together. If this commit fails,
	# restore both, so a failed request never leaves an unpaid building.
	if store and not _save_session_world():
		tokens = prior_tokens
		plot_lots[plot_id] = current
		_reply_lot(id, plot_id, false, "Не удалось сохранить стройку. Жетоны не списаны.")
		return
	_send_world(false)
	var message := "Участок расчищен." if kind == BuildLots.NONE else "Построено: %s." % BuildLots.BUILDING_NAMES[kind]
	_reply_lot(id, plot_id, true, message)

func _reply_lot(id: int, plot_id: int, ok: bool, message: String) -> void:
	if id == 1:
		lot_result.emit(plot_id, ok, message)
	else:
		_plot_lot_channel.result.rpc_id(id, plot_id, ok, message)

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
	if freight.aboard(id):return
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
	if freight.aboard(id):return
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
		elif player == 0 and trade_can_recover_guest_water() and bool(trade_intake_probe(location, player).ok):
			# Emergency return only, not a second dispenser on the old dry station.
			_change_trade_ocean_used(-int(cargo[1]))
			cargo[1] = 0
		else:
			return
	elif trade_can_draw_at(location, player):
		var missing := trade_carry_capacity(player) - int(cargo[player])
		var amount := mini(trade_ocean_available_bounded_ml(), missing)
		cargo[player] += amount
		_change_trade_ocean_used(amount)
	elif location.distance_to(Balance.TRADE_TANK) <= radius and trade_can_pour(player):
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
	var settled_ticket := ResidentDemand.finish_committed_sale(_resident_demand,order,served_count)
	if not settled_ticket.is_empty():
		_resident_start_return(int(settled_ticket.id))
		_host_update_market_snapshot()
	_dock_eta_ms.erase(order)
	_market_head_wait = maxf(_market_head_wait, float(_dock_eta_ms.get(served_count, 0.0)))
	if settled_ticket.is_empty():
		_maybe_offer_buyer_event(order, buyer) # a departing resident is not cloned as a scripted visitor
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
	if freight.aboard(id):return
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
	if freight.aboard(id):return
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
	if freight.aboard(id):return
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

func set_resident_market_position_provider(provider: Callable) -> void:
	_resident_market_position_provider = provider

func _reset_resident_market() -> void:
	if _resident_market_channel != null:
		_resident_market_channel.compact.reset()
	_resident_demand = ResidentDemand.initial()
	_resident_jobs.clear()
	_resident_meals.clear()
	resident_market_tracks.clear()
	resident_market_tickets.clear()
	_resident_market_revision = 0
	_resident_market_pulse = 0.0
	_resident_market_scan = 0.0
	_resident_market_fraction_ms = 0.0
	_resident_market_food_scan = 0.0

func _save_session_world() -> bool:
	if not store:
		return true
	var active := arrival_snapshot
	if trade_mode and not _resident_demand.orders.is_empty():
		# Save the unchanged visitor prefix before the first ephemeral resident
		# visit. Keep all completed sales, accounting, events and queue work.
		# Trailing visitors re-enter normally after resume; no resident silently
		# turns into a different paid quote within a saved queue.
		arrival_snapshot = active.duplicate()
		for id in _resident_demand.orders:
			arrival_snapshot.visible = mini(int(arrival_snapshot.visible),maxi(0,int(id)-served_count))
	var saved := store.save_world(self)
	arrival_snapshot = active
	return saved

func _resident_home_count() -> int:
	@warning_ignore("integer_division")
	var homes := int(tourism.cabins)/2
	return clampi(homes,1,4)

func _market_queue_slot(index: int) -> Vector2:
	# Matches TradeIsland's origin and spacing; literal slot, not a head shortcut.
	return TradeBase.queue_slot(clampi(index,0,BuyerArrivalRules.MAX_VISIBLE-1))

func _resident_market_slot_ready() -> bool:
	var ticket: Dictionary = resident_market_tickets.get(served_count,{})
	if ticket.is_empty():
		return true
	var track: Dictionary = resident_market_tracks.get(int(ticket.id),{})
	return (not track.is_empty() and int(track.stage)==MARKET_TRACK_WAITING
		and Vector2(track.at).distance_to(_market_queue_slot(0))<=MARKET_SLOT_EPS)

func _market_heading(from: Vector2, to: Vector2, prior: float) -> float:
	var shift := to-from
	return atan2(shift.x,shift.y) if shift.length_squared()>0.000001 else prior

func _position_for_market(id: int) -> Vector2:
	if _resident_market_position_provider.is_valid():
		var value: Variant = _resident_market_position_provider.call(id)
		if value is Vector2 and value.is_finite():
			return value
	return ResidentRoute.home_anchor(id,_resident_home_count())

func _resident_meal_point_clear(point: Vector2) -> bool:
	if not point.is_finite() or not OpenMap.walkable(point,_local_water_surface()):
		return false
	for obstacle: Dictionary in _trade_obstacles():
		if float(obstacle.get("bottom",0.0))<ActorContact.BODY_HEIGHT and float(obstacle.get("top",0.0))>0.0:
			if ActorContact._distance(point,obstacle)<-0.002:
				return false
	return true

func _tick_resident_meals(delta: float) -> void:
	# These are real host-observed visits. No player proximity, ownership bit,
	# queue timer, or wharf arrival can itself invent a meal or a drinking order.
	if not _resident_market_position_provider.is_valid():
		return
	_resident_market_food_scan += delta
	if _resident_market_food_scan < MARKET_MEAL_SAMPLE_SECONDS:
		return
	var sampled := minf(0.50,_resident_market_food_scan)
	_resident_market_food_scan = 0.0
	for id: int in _resident_demand.residents:
		var state: Dictionary = _resident_demand.residents[id]
		if int(state.stage)!=ResidentDemand.Stage.HOME or _resident_jobs.has(id):
			_resident_meals.erase(id)
			continue
		var point_value: Variant = _resident_market_position_provider.call(id)
		if not point_value is Vector2 or not _resident_meal_point_clear(point_value):
			_resident_meals.erase(id)
			continue
		var point := Vector2(point_value)
		var place := Vector2.INF
		var venue := 0
		var rank := 0
		var place_id := -1
		if spicy_stall_level>0 and point.distance_to(SpicyFood.STALL_AT)<=ResidentDemand.MEAL_RADIUS:
			place = SpicyFood.STALL_AT
			venue = ResidentDemand.Venue.SPICY_KIOSK
			rank = spicy_stall_level
		else:
			for plot_id in BuildLots.PLOT_COUNT:
				var kind := BuildLots.building_for(int(plot_lots[plot_id]))
				if kind not in [BuildLots.CAFE,BuildLots.RESTAURANT]:
					continue
				var station: Vector2 = BuildLots.STATIONS[plot_id]
				if point.distance_to(station)>ResidentDemand.MEAL_RADIUS:
					continue
				place = station
				place_id = plot_id
				venue = ResidentDemand.Venue.CAFE if kind==BuildLots.CAFE else ResidentDemand.Venue.RESTAURANT
				rank = 1 # These are built types, not ten free food upgrade ranks.
				break
		if venue==0:
			_resident_meals.erase(id)
			continue
		var prior: Dictionary = _resident_meals.get(id,{})
		if int(prior.get("venue",0))!=venue or int(prior.get("place",-2))!=place_id:
			prior = {"venue":venue,"place":place_id,"dwell":0.0,"used":false}
			_resident_meals[id] = prior
		prior.dwell += sampled
		if not bool(prior.used) and float(prior.dwell)>=MARKET_MEAL_DWELL_SECONDS:
			var accepted := ResidentDemand.record_meal(_resident_demand,id,int(_resident_demand.clock),venue,rank,point,place)
			if accepted:
				prior.used = true

func _start_resident_jobs() -> void:
	if trade_available_ml()<=0:
		return
	var homes := _resident_home_count()
	var ground := _local_water_surface()
	var solids := _trade_obstacles()
	for req: Dictionary in ResidentDemand.route_requests(_resident_demand,ResidentDemand.MAX_IN_FLIGHT):
		var id := int(req.id)
		if _resident_jobs.has(id):
			continue
		var here := _position_for_market(id)
		if here.distance_to(ResidentRoute.home_anchor(id,homes))>1.20:
			continue # Finish the real ambient walk first, rather than snapping it home.
		var plan := ResidentRoute.make_plan(id,homes,here,ground,solids)
		if plan.is_empty():
			ResidentDemand.cancel_route(_resident_demand,id,int(req.seq))
			return
		if ResidentDemand.start_route(_resident_demand,id,int(req.seq),int(plan.travel_ms)):
			_resident_jobs[id] = {"path":plan,"at":here,"angle":0.0,"seq":int(req.seq),
				"return":false,"blocked_s":0.0,"holding":-1}
		return # One terrain validation per scan, never seven in the same frame.

func _resident_holding_point(job: Dictionary) -> Vector2:
	var held := int(job.get("holding",-1))
	if held<0:
		for i in MARKET_HOLDING_POINTS.size():
			var available := true
			for other: Dictionary in _resident_jobs.values():
				if int(other.get("holding",-1))==i:
					available = false
					break
			if available:
				held = i
				job.holding = i
				break
	return Vector2(MARKET_HOLDING_POINTS[held]) if held>=0 else ResidentRoute.APPROACH

func _resident_reverse_job(job: Dictionary, from: Vector2) -> Dictionary:
	var old: Dictionary = job.path
	var points: PackedVector2Array = old.points
	if points.is_empty():
		return {}
	if bool(old.arrived) and from.distance_to(ResidentRoute.APPROACH)<=1.55:
		return ResidentRoute.make_return(old,from)
	var reversed := PackedVector2Array([from])
	for i in range(clampi(int(old.index)-1,0,points.size()-1),-1,-1):
		if not reversed[-1].is_equal_approx(points[i]):
			reversed.append(points[i])
	return {"points":reversed,"index":1,"at":from,"distance":float(old.distance),
		"travel_ms":int(old.travel_ms),"via":int(old.via),"arrived":false,"blocked":false}

func _resident_start_return(id: int) -> void:
	if not _resident_jobs.has(id):
		return
	var job: Dictionary = _resident_jobs[id]
	if bool(job["return"]):
		return
	job.path = _resident_reverse_job(job,Vector2(job.at))
	job["return"] = true
	job.blocked_s = 0.0
	var state: Dictionary = _resident_demand.residents[id]
	state.stage = ResidentDemand.Stage.RETURNING
	state.since = int(_resident_demand.clock)

func _cancel_unserved_resident(order_id: int) -> void:
	var ticket: Dictionary = _resident_demand.orders.get(order_id,{})
	if ticket.is_empty():
		return
	# Dynamic blockage: resident walks back; this unserved position can accept
	# an ordinary replacement visitor. No counter, water, or cash changes.
	_resident_demand.orders.erase(order_id)
	var id := int(ticket.id)
	var state: Dictionary = _resident_demand.residents[id]
	state.order = -1
	_resident_start_return(id)
	_dock_eta_ms[order_id] = DOCK_ENTRY_MS
	if order_id==served_count:
		_market_head_wait = maxf(_market_head_wait,DOCK_ENTRY_MS)

func _host_update_market_snapshot() -> void:
	resident_market_tracks.clear()
	for id: int in _resident_jobs:
		var job: Dictionary = _resident_jobs[id]
		var state: Dictionary = _resident_demand.residents.get(id,{})
		var stage := MARKET_TRACK_RETURNING if bool(job["return"]) else MARKET_TRACK_OUTBOUND
		if stage!=MARKET_TRACK_RETURNING and int(state.get("stage",-1)) in [ResidentDemand.Stage.READY,ResidentDemand.Stage.QUEUED]:
			stage = MARKET_TRACK_WAITING
		resident_market_tracks[id] = {"at":Vector2(job.at),"heading":float(job.angle),"stage":stage,
			"queued":int(state.get("stage",-1))==ResidentDemand.Stage.QUEUED}
	resident_market_tickets = _resident_demand.orders.duplicate(true)

func _tick_resident_market(delta: float) -> void:
	if residents.is_empty() or not buckets.has(true) or delta<=0.0 or not is_finite(delta):
		return
	ResidentDemand.sync_settled_styles(_resident_demand,residents)
	_resident_market_fraction_ms += minf(delta,0.12)*1000.0
	var duration := floori(_resident_market_fraction_ms)
	_resident_market_fraction_ms -= duration
	ResidentDemand.advance(_resident_demand,duration,thirst_weather==SpicyFood.HEAT)
	_tick_resident_meals(delta)
	_resident_market_scan += delta
	if _resident_market_scan>=0.60:
		_resident_market_scan = 0.0
		_start_resident_jobs()
	var ground := _local_water_surface()
	var solids := _trade_obstacles()
	var changed_tickets := false
	for id: int in _resident_jobs.keys():
		var job: Dictionary = _resident_jobs[id]
		var state: Dictionary = _resident_demand.residents[id]
		var at := Vector2(job.at)
		var after := at
		if bool(job["return"]):
			if job.path.is_empty():
				_resident_jobs.erase(id)
				continue
			ResidentRoute.advance(job.path,delta,ground,solids)
			after = Vector2(job.path.at)
			if bool(job.path.arrived):
				ResidentDemand.returned_home(_resident_demand,id,int(job.seq),after,job.path.points[-1])
				_resident_jobs.erase(id)
				continue
		elif int(state.stage)==ResidentDemand.Stage.WALKING:
			ResidentRoute.advance(job.path,delta,ground,solids)
			after = Vector2(job.path.at)
			if bool(job.path.arrived):
				ResidentDemand.arrive_at_market(_resident_demand,id,int(job.seq),after,ResidentRoute.APPROACH)
			elif bool(job.path.blocked):
				job.blocked_s += delta
				if float(job.blocked_s)>MARKET_BLOCK_SECONDS:
					job.at = after
					_resident_start_return(id)
					continue
			else:
				job.blocked_s = 0.0
		elif int(state.stage)==ResidentDemand.Stage.READY:
			var waiting_target := _resident_holding_point(job)
			after = OpenMap.walk(at,at.move_toward(waiting_target,ResidentRoute.SPEED*minf(delta,0.12)),ground,solids)
		elif int(state.stage)==ResidentDemand.Stage.QUEUED:
			job.holding = -1
			var target := _market_queue_slot(int(state.order)-served_count)
			var want := at.move_toward(target,ResidentRoute.SPEED*minf(delta,0.12))
			after = OpenMap.walk(at,want,ground,solids)
			if after.distance_to(want) > ResidentRoute.POSITION_EPS:
				job.blocked_s += delta
			else:
				job.blocked_s = 0.0
			if float(job.blocked_s)>MARKET_BLOCK_SECONDS:
				job.at = after
				_cancel_unserved_resident(int(state.order))
				changed_tickets = true
				continue
		elif int(state.stage)==ResidentDemand.Stage.HOME:
			_resident_start_return(id) # timed-out earlier visit returns without a sale
			continue
		job.at = after
		job.angle = _market_heading(at,after,float(job.angle))
		if int(state.stage)==ResidentDemand.Stage.QUEUED and after.distance_to(_market_queue_slot(int(state.order)-served_count))<=MARKET_SLOT_EPS:
			job.angle = -0.22
	_host_update_market_snapshot()
	_resident_market_pulse += delta
	if _resident_market_pulse>=MARKET_SYNC_SECONDS:
		_resident_market_pulse = 0.0
		if positions.size()>1 and _resident_market_channel != null:
			_resident_market_channel.send_motion(resident_market_tracks,_resident_market_revision)
		resident_market_changed.emit()
	if changed_tickets:
		_send_world()

func _reserve_resident_market_order() -> bool:
	if _resident_jobs.is_empty():
		return false
	var ticket := ResidentDemand.reserve_next(_resident_demand,served_count,int(arrival_snapshot.visible),
		trade_intro_enabled,buckets.has(true),trade_available_ml()>0)
	if ticket.is_empty():
		return false
	arrival_snapshot.visible = int(arrival_snapshot.visible)+1
	if int(arrival_snapshot.visible)>=BuyerArrivalRules.MAX_VISIBLE:
		arrival_snapshot.work = 0
	_host_update_market_snapshot()
	return true

func apply_resident_market_snapshot(tracks: Dictionary, tickets: Dictionary, revision: int) -> void:
	if revision<_resident_market_revision:
		return
	_resident_market_revision = revision
	resident_market_tracks = tracks
	resident_market_tickets = tickets
	# Existing reliable apply_world follows on the same lane and emits changed
	# with the correct queue bounds; never redraw a new ticket with stale bounds.

func apply_resident_market_motion(tracks: Dictionary, revision: int) -> void:
	if revision!=_resident_market_revision:
		return
	var was_ready := _resident_market_slot_ready()
	resident_market_tracks = tracks
	resident_market_changed.emit()
	if was_ready!=_resident_market_slot_ready():
		changed.emit()

func _send_world(persist := true) -> void:
	_refresh_queue_preview()
	if persist and store and not _save_session_world():
		status.emit("Не удалось записать автосохранение.")
	if positions.size() > 1:
		if _resident_market_channel != null:
			_resident_market_revision += 1
			_resident_market_channel.snapshot.rpc(resident_market_tracks,resident_market_tickets,_resident_market_revision)
		# Existing peers treat this as their ordinary market dictionary; only
		# feature-aware peers consume the optional key. Never persist the advert.
		var wire_market := market.duplicate()
		var tourism_wire := tourism.duplicate(false)
		if trade_mode:
			tourism_wire[Washer.WIRE] = washer.wire()
			wire_market[POSTCARD_WIRE_KEY] = postcard_mask()
			# Send stock in transit alongside tank+wallet to prevent a false sale on a single frame.
			tourism_wire[freight.SAVE_KEY]=freight.ledger.duplicate()
			tourism_wire[Wardrobe.KEY] = wardrobe.duplicate()
			tourism_wire[Hand.WIRE] = [Hand.pack(_hands), _hands[0].revision,_hands[1].revision]
			if ufo_raid.id > 0:
				tourism_wire[UfoRaid.WIRE] = ufo_raid.wire()
			if _day_clock != null:
				tourism_wire["_day_clock_v1"] = _day_clock.offer()
			var nessie := get_node_or_null("../NessieEvent")
			if nessie and nessie.is_active():tourism_wire["_nessie_v1"]=nessie.snapshot()
			if _resident_market_channel != null:
				tourism_wire[ResidentMarketChannel.Compact.OFFER] = true
		apply_world.rpc(water, tokens, fullness, cups, booth_users, pump_built, buckets, cargo, trade_mode, tank_units, tank_level, register_tokens, served_count, trade_quota_ml, register_level, intro_grant_paid, trade_intro_enabled, event_order_id, event_kind, event_remaining_ms, ocean_used_km3, ocean_used_ml, trade_queue_visible, trade_queue_wait_ms, photo_participants_mask, trade_photo_boost_percent, trade_photo_remaining_ms, trade_scientist_target_ml(), [trade_tool_tier(0), trade_tool_tier(1)], wire_market, market_pipe_ready_ml, _market_head_wait, survey_mask, courier_done, courier_remaining_ms, tourism_wire, resort, resort_credits, scoop_masks, scoop_equipped, odd_orders, odd_remaining_ms, odd_attempt, attractions, residents, resident_ship_level, resident_voyage_ms, spicy_stall_level, thirst_weather, plot_lots)
	changed.emit()

@rpc("authority", "call_remote", "reliable")
func apply_world(amount: int, wallet: int, levels: Array, equipment: Array, booths: Array, pump: bool, containers: Array, loads: Array, trade: bool, tank: int, upgrade: int, till: int, served: int, quota: int, till_level: int, grant_paid: bool, use_intro: bool, pending_order: int, pending_kind: int, remaining_ms: int, ocean_km3: int, ocean_ml: int, visible: int, wait_ms: int, photo_mask: int, boost_percent: int, boost_remaining_ms: int, scientist_target: int, personal_tiers: Array, market_state: Dictionary, line_ml: int, head_wait: float, surveyed: int, delivered: int, delivery_ms: int, tourism_state: Dictionary, resort_state: Dictionary, resort_funds: int, owned_scoops: Array, equipped_scoops: Array, odd_state: Dictionary, odd_clock: int, odd_ticket: int, attraction_levels: Dictionary, resident_styles: Array, ship_level: int, ferry_clock: int, food_level: int, weather_id: int, lot_stages: Array) -> void:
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
	var manifest:Variant=tourism_state.get(freight.SAVE_KEY)
	if trade and freight.Routes.valid(manifest):freight.ledger=manifest.duplicate()
	wardrobe_supported = trade and Wardrobe.valid(tourism_state.get(Wardrobe.KEY))
	wardrobe = Wardrobe.restore(tourism_state.get(Wardrobe.KEY)) if wardrobe_supported else Wardrobe.initial()
	var hands_wire:Variant=tourism_state.get(Hand.WIRE)
	if trade and hands_wire is Array and hands_wire.size()==3 and hands_wire[1] is int and hands_wire[2] is int and Hand.validate(hands_wire[0],scoop_masks,personal_tiers,scoop_equipped):
		_hands=Hand.unpack(hands_wire[0])
		_hands[0].revision=hands_wire[1]
		_hands[1].revision=hands_wire[2]
	else:
		_restore_hands(null)
	washer.accept(tourism_state.get(Washer.WIRE) if trade else null)
	var advertised: Variant = market_state.get(POSTCARD_WIRE_KEY)
	_postcard_remote_enabled = trade and Postcard.valid_mask(advertised)
	_postcard.mask = Postcard.normalize_mask(advertised) if _postcard_remote_enabled else 0
	market = market_state.duplicate()
	market.erase(POSTCARD_WIRE_KEY)
	if trade and _resident_market_channel != null:
		_resident_market_channel.compact.accept_offer(tourism_state.get(ResidentMarketChannel.Compact.OFFER))
	# Day data is an independent optional feature; the ordinary codec
	# strips it from the stored tourism ranks.
	if trade and _day_clock != null:
		_day_clock.accept_offer(tourism_state.get("_day_clock_v1"))
	if trade:
		ufo_raid.accept_wire(tourism_state.get(UfoRaid.WIRE))
	var nessie := get_node_or_null("../NessieEvent")
	if nessie:nessie.apply_offer(tourism_state.get("_nessie_v1") if trade else null,self)
	tourism = Tourism.normalize(tourism_state) if trade else Tourism.initial()
	resort = Infrastructure.normalize(resort_state) if trade else Infrastructure.initial()
	resort_credits = Infrastructure.normalize_credits(resort_funds) if trade else 0
	market_pipe_ready_ml = line_ml
	_market_head_wait = head_wait
	survey_mask = surveyed
	plot_lots = BuildLots.normalize(lot_stages, trade)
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
