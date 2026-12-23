extends Node


signal cue_played(event: StringName)
const Balance = preload("res://economy/balance.gd")
const Map = preload("res://gameplay/open_map.gd")
const Confirmed = preload("res://gameplay/remote_crew_actions.gd")
const Clock = preload("res://gameplay/isle_day_clock.gd")
const Weather = preload("res://economy/isle_spicy_food.gd")
const SOURCES: = {
	&"menu_press": ["res://gameplay/audio/assets/ui/menu_press.wav"], 
	&"gear_select": ["res://gameplay/audio/assets/ui/gear_select.wav"], 
	&"scoop": ["res://gameplay/audio/assets/actions/scoop_01.ogg", "res://gameplay/audio/assets/actions/scoop_02.ogg"], 
	&"pour": ["res://gameplay/audio/assets/actions/pour_01.ogg", "res://gameplay/audio/assets/actions/pour_02.ogg"], 
	&"pipe_flush": ["res://gameplay/audio/assets/actions/pipe_flush_01.ogg"], 
	&"cash_sale": ["res://gameplay/audio/assets/actions/cash_sale.wav"], 
	&"cash_collect": ["res://gameplay/audio/assets/actions/cash_collect.wav"], 
	&"shop_purchase": ["res://gameplay/audio/assets/actions/shop_purchase.wav"], 
	&"ferry_moor": ["res://gameplay/audio/assets/footsteps/moor_01.wav"], 
	&"gull": ["res://assets/audio/island/gulls/gull_a.ogg", "res://assets/audio/island/gulls/gull_b.ogg", "res://assets/audio/island/gulls/gull_c.ogg"], 
}
const LEVEL: = {&"menu_press": -20.0, &"gear_select": -20.0, &"cash_sale": -4.0, &"cash_collect": -4.0, &"shop_purchase": -4.0, &"scoop": -3.0, &"pour": -3.0, &"pipe_flush": -4.0, &"gull": -5.0, &"ferry_moor": -7.0}
const POOL: = 6
var gull_position: = Callable()
var _last_bird_ms: = -1.0
const SURF_OFFSET: = 1.65
const ShoreGeometry = preload("res://gameplay/shore_intake_geometry.gd")
const Steps = preload("res://gameplay/audio/island_footsteps.gd")
var active: = false
var _streams: = {}
var _last_pick: = {}
var _flat: Array[AudioStreamPlayer] = []
var _spatial: Array[AudioStreamPlayer3D] = []
var _flat_idx: = 0
var _spatial_idx: = 0
var _before: = PackedInt64Array()
var _old_cash: = PackedInt64Array()
var _ferry_phase: = -1
var _ferry_trip: = -1
var _player_peer: = -1
var _other_peer: = -1
var _shore: Node
var _step_tracks: = {}
var _since_mix: = 0.0
var _last_clock: = -1.0
var _rng: = RandomNumberGenerator.new()
var _listener: = Vector2.INF
var _night: = 0.0

func _ready() -> void :
	name = "IslandAudio"
	_rng.randomize()
	for k in SOURCES:
		var available: Array[AudioStream] = []
		for path in SOURCES[k]:
			if ResourceLoader.exists(path): available.append(load(path) as AudioStream)
		_streams[k] = available
	for i in POOL:
		var p: = AudioStreamPlayer.new();p.bus = &"SFX";add_child(p);_flat.append(p)
		var p3: = AudioStreamPlayer3D.new();p3.bus = &"SFX";p3.unit_size = 3.2;p3.max_distance = 30.0;p3.max_db = 0.0;add_child(p3);_spatial.append(p3)
	_shore = _optional("res://gameplay/audio/ShoreAmbience.gd")
	if _shore: _shore.set_active(false)

func _optional(path: String) -> Node:
	if not ResourceLoader.exists(path): return null
	var obj: = (load(path) as Script).new() as Node
	add_child(obj)
	return obj

func set_active(on: bool) -> void :
	if active == on: return
	active = on
	_before.clear();_old_cash.clear();_player_peer = -1;_other_peer = -1
	_ferry_phase = -1;_ferry_trip = -1
	_since_mix = 0.0;_last_bird_ms = -1.0;_last_clock = -1.0;_listener = Vector2.INF
	for p in _spatial: p.stop()
	for p in _flat: p.stop()
	if _shore: _shore.set_active(on)
	for track in _step_tracks.values():
		track.reset_tracking();track.queue_free()
	_step_tracks.clear()

func _pick(event: StringName, variation: int) -> AudioStream:
	var clips: Array = _streams.get(event, [])
	if clips.is_empty(): return null
	if variation >= 0: return clips[variation % clips.size()]
	var i: = _rng.randi_range(0, clips.size() - 1)
	if event == &"gull" and i == 2 and _rng.randf() < 0.6: i = _rng.randi_range(0, 1)
	if clips.size() > 1 and i == int(_last_pick.get(event, -1)): i = (i + 1) % clips.size()
	_last_pick[event] = i
	return clips[i]

func play_cue(event: StringName, at: = Vector2.INF, height: = 1.15, variation: = -1) -> void :
	if not active and event != &"menu_press": return
	if event != &"menu_press" and not at.is_finite(): return
	var clip: = _pick(event, variation)
	if clip == null: return
	var level: = float(LEVEL.get(event, -10.0))
	if at.is_finite():
		var radius: = 42.0 if event == &"gull" else (32.0 if event == &"ferry_moor" else 25.0)
		if _listener.is_finite() and _listener.distance_squared_to(at) > radius * radius: return
		var p: = _spatial[_spatial_idx];_spatial_idx = (_spatial_idx + 1) % POOL
		p.stop();p.bus = &"Ambience" if event == &"gull" else &"SFX";p.stream = clip;p.volume_db = level
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.max_distance = radius;p.unit_size = 3.0 if event == &"gull" else 1.8;p.max_db = 0.0
		p.panning_strength = 1.0;p.attenuation_filter_cutoff_hz = 13500.0;p.attenuation_filter_db = -12.0
		p.global_position = Vector3(at.x, height, at.y);p.play()
	else:
		var p: = _flat[_flat_idx];_flat_idx = (_flat_idx + 1) % POOL
		p.stop();p.stream = clip;p.volume_db = level;p.play()
	cue_played.emit(event)

func menu_press() -> void :
	play_cue(&"menu_press")

func observe_ferry(state: Dictionary, surface: float) -> void :
	if not active: return
	var phase: = int(state.get("phase", -1)); var trip: = int(state.get("trip", -1))
	if phase == 2 and _ferry_phase == 1 and trip == _ferry_trip:
		var retreat: = maxf(0.0, Map.TIDE_FULL - surface - 0.09) / Map.SHORE_SLOPE
		play_cue(&"ferry_moor", Vector2(3.35, -6.05 - retreat), surface + 0.4)
	_ferry_phase = phase;_ferry_trip = trip

func _rank_sum(s) -> int:


	var n: int = s.tank_level + s.register_level + s.trade_tool_tier(0) + s.trade_tool_tier(1) + s.spicy_stall_level + s.resident_ship_level
	n += int(s.market.stall) + int(s.market.ad) + int(s.market.filter) + int(s.scoop_masks[0]) + int(s.scoop_masks[1])
	for levels: Dictionary in [s.attractions, s.tourism, s.resort]:
		for k in levels: n += int(levels[k])
	return n

func observe(s, id: int) -> void :
	if not active or not s.peer or s.connecting or not s.positions.has(id): return
	var seat: int = s.slot(id)
	var other_id: = 0
	for pid in s.positions:
		if pid != id: other_id = int(pid);break
	_listener = s.positions[id]
	var row: = PackedInt64Array([s.cargo[0], s.cargo[1], s.tank_units, s.ocean_used_km3, s.ocean_used_ml, s.served_count, s.trade_tool_tier(0), s.trade_scoop_kit(0), s.trade_tool_tier(1), s.trade_scoop_kit(1)])
	var cash: = PackedInt64Array([s.register_tokens, s.tokens, s.market.pressure, s.market.filter, s.market.built, s.market.route, s.resort_credits, s.hand_active_slot(0), _rank_sum(s), s.hand_active_slot(1), s.market.ad])
	if _before.size() == 10 and _player_peer == id and _old_cash.size() == 11:
		for who in 2:
			if who != seat and (other_id == 0 or other_id != _other_peer): continue
			var pid: int = id if who == seat else other_id
			var player_at: Vector2 = s.positions[pid]
			var hand_index: = 7 if who == 0 else 9
			if cash[hand_index] != _old_cash[hand_index]:
				play_cue(&"gear_select", player_at, s.actor_foot_y(pid) + 1.08)
			var act: = Confirmed.compare(_before, row, who)
			if act == Confirmed.SCOOP:


				var wet: Vector3 = s.trade_intake_probe(player_at, who).get("target", Vector3.INF)
				if not wet.is_finite(): wet = Vector3(player_at.x, s.trade_sea_surface_y(), player_at.y)
				play_cue(&"scoop", Vector2(wet.x, wet.z), wet.y, who + int(row[4] / 500))
			elif act == Confirmed.POUR:
				play_cue(&"pour", Balance.TRADE_TANK, Map.ground_y(Balance.TRADE_TANK) + 0.81, who + int(row[2] / 500))
		if row[5] == _before[5] + 1 and cash[0] > _old_cash[0] and row[2] < _before[2]:
			play_cue(&"cash_sale", Balance.TRADE_REGISTER)
		elif cash[0] < _old_cash[0] and cash[1] - _old_cash[1] == _old_cash[0] - cash[0]:
			play_cue(&"cash_collect", Balance.TRADE_REGISTER)
		elif cash[1] < _old_cash[1] or cash[6] < _old_cash[6]:

			if cash[4] == _old_cash[4] and cash[8] > _old_cash[8]:
				var station: Vector2 = Balance.TradeBase.LAPTOP if cash[10] > _old_cash[10] else Balance.TRADE_SHOP
				play_cue(&"shop_purchase", station, Map.ground_y(station) + 0.91)
		if cash[2] == 100 and _old_cash[2] < 100 and cash[3] == _old_cash[3] and cash[5] == _old_cash[5] and s.market_pipe_complete():
			var valve: Vector2 = s.market_work_position()
			if valve.is_finite(): play_cue(&"pipe_flush", valve, Map.ground_y(valve) + 0.22)
	_before = row;_old_cash = cash;_player_peer = id;_other_peer = other_id

func tick(s, id: int, pos: Vector2, delta: float, free_walk: bool) -> void :
	if not active: return
	_listener = pos
	var surface: float = s.trade_sea_surface_y()
	for pid in _step_tracks.keys():
		if not s.positions.has(pid):
			_step_tracks[pid].reset_tracking();_step_tracks[pid].queue_free();_step_tracks.erase(pid)
	for pid in s.positions:
		if not _step_tracks.has(pid):
			var tracker: = Steps.new();add_child(tracker);_step_tracks[pid] = tracker
		var where: Vector2 = s.positions[pid]
		_step_tracks[pid].advance(where, s.actor_airborne(pid), surface, delta, free_walk if pid == id else true, s.actor_foot_y(pid))
	_since_mix -= delta
	if _since_mix <= 0.0:
		_since_mix = 0.25
		_night = 1.0 - smoothstep( - 0.19, 0.47, Clock.sun_direction(s.visual_day_ms()).y)
		var d: = Map.coast_distance(pos)
		var dir: = ShoreGeometry._outward(pos, d)
		var edge: = pos + dir * ( - surface / Map.SHORE_SLOPE - d)
		var foam: = edge + dir * SURF_OFFSET


		var src: = Vector3(foam.x, surface + 0.05, foam.y) if Map.ground_y(foam) < surface else Vector3.INF
		if _shore: _shore.set_environment(pos.distance_to(edge), _night, 1.0 if s.thirst_weather == Weather.BREEZE else 0.15, src)
	_tick_gull(s.visual_day_ms())

func _tick_gull(ms: float) -> void :


	var day_ms: = Clock.wrap_ms(ms)
	var last: = _last_clock
	_last_clock = day_ms
	if last < 0 or absf(Clock.offset(last, day_ms)) > 240000.0: return
	const PERIOD: = 1800000.0
	var cell: = floori(day_ms / PERIOD)
	var call_ms: = float(cell) * PERIOD + float(90000 + posmod(cell * 409901, 530000))
	if last > day_ms or last >= call_ms or day_ms < call_ms or _last_bird_ms == call_ms: return
	_last_bird_ms = call_ms
	if Clock.sun_direction(day_ms).y < - 0.12 or not gull_position.is_valid(): return
	var at: Vector3 = gull_position.call(posmod(cell * 7, 3))
	if at.is_finite(): play_cue(&"gull", Vector2(at.x, at.z), at.y, 2 if cell % 7 == 0 else cell % 2)
