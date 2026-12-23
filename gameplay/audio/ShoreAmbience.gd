extends Node


const SHORE = preload("res://gameplay/audio/assets/shore/shorewash.ogg")
const WIND = preload("res://gameplay/audio/assets/shore/dune_breeze.ogg")
const BUS: StringName = &"Ambience"
const FLOOR_DB: = -70.0
const EPS_DB: = 0.045
const MOVE_EPS_SQ: = 0.0004
const CHANGE_BANK_SQ: = 49.0
var _waves: AudioStreamPlayer3D
var _wind: AudioStreamPlayer
var _wet_target: = -25.0
var _wind_target: = -29.0
var _active: = true
var _sampled: = false
var _shore: = Vector3.INF
var _swap_bank: = false

func _ready() -> void :
	var bus: = BUS if AudioServer.get_bus_index(BUS) >= 0 else &"Master"
	_waves = AudioStreamPlayer3D.new()
	_waves.name = &"ShoreWash"
	_waves.top_level = true
	_waves.bus = bus
	_waves.stream = _loop(SHORE)


	_waves.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	_waves.panning_strength = 1.15
	_waves.max_distance = 55.0
	_waves.max_db = 0.0
	_waves.volume_db = FLOOR_DB
	add_child(_waves)
	_wind = AudioStreamPlayer.new()
	_wind.name = &"DuneBreeze"
	_wind.bus = bus
	_wind.stream = _loop(WIND)
	_wind.volume_db = FLOOR_DB
	add_child(_wind)
	set_process(false)
	_refresh()

func _loop(stream: AudioStreamOggVorbis) -> AudioStreamOggVorbis:
	var local_stream: = stream.duplicate() as AudioStreamOggVorbis
	local_stream.loop = true
	local_stream.loop_offset = 0.0
	return local_stream

func set_environment(distance_to_water_metres: float, night_amount: float = 0.0, wind_amount: float = 0.0, shore_world: Vector3 = Vector3.INF) -> void :
	if not is_finite(distance_to_water_metres) or not is_finite(night_amount) or not is_finite(wind_amount):
		return
	var distance: = maxf(0.0, distance_to_water_metres)
	var inland: = smoothstep(1.0, 29.0, distance)
	var night: = clampf(night_amount, 0.0, 1.0)
	var breeze: = clampf(wind_amount, 0.0, 1.0)
	var coastal_db: = lerpf(-3.0, -23.0, inland) - 2.0 * night + breeze * 1.2
	_wet_target = lerpf(coastal_db, FLOOR_DB, smoothstep(29.0, 43.0, distance))
	_wind_target = lerpf(-15.0, -5.0, inland) - 2.5 * night + breeze * 4.0
	_shore = shore_world if shore_world.is_finite() and distance < 43.0 else Vector3.INF
	_sampled = true
	_refresh()

func set_active(on: bool) -> void :
	if _active == on:
		return
	_active = on
	_refresh()

func _refresh() -> void :
	if not is_instance_valid(_waves) or not is_instance_valid(_wind):
		return
	var live: = _active and _sampled
	var wet: = live and _shore.is_finite()
	if live and not _wind.playing:
		_wind.play()
	if wet:
		if not _waves.playing:
			_waves.global_position = _shore
			_swap_bank = false
			_waves.play()
		else:


			_swap_bank = _waves.global_position.distance_squared_to(_shore) > CHANGE_BANK_SQ
	else:
		_swap_bank = false
	var w: = _wet_target if wet and not _swap_bank else FLOOR_DB
	var v: = _wind_target if live else FLOOR_DB
	var move: = wet and _waves.global_position.distance_squared_to(_shore) > MOVE_EPS_SQ
	set_process(move or _swap_bank or absf(_waves.volume_db - w) > EPS_DB or absf(_wind.volume_db - v) > EPS_DB or ( not wet and _waves.playing) or ( not live and _wind.playing))

func _process(delta: float) -> void :
	var live: = _active and _sampled
	var wet: = live and _shore.is_finite()
	var w: = _wet_target if wet and not _swap_bank else FLOOR_DB
	var v: = _wind_target if live else FLOOR_DB
	_wind.volume_db = lerpf(_wind.volume_db, v, 1.0 - exp( - delta * (4.0 if live else 8.0)))
	_waves.volume_db = lerpf(_waves.volume_db, w, 1.0 - exp( - delta * (18.0 if _swap_bank else (4.0 if wet else 8.0))))
	if _swap_bank and wet and _waves.volume_db <= -61.0:
		_waves.global_position = _shore
		_swap_bank = false
		return
	if wet and not _swap_bank:
		_waves.global_position = _waves.global_position.lerp(_shore, 1.0 - exp( - delta * 8.0))
	if absf(_wind.volume_db - v) <= EPS_DB and absf(_waves.volume_db - w) <= EPS_DB and not _swap_bank:
		if wet and _waves.global_position.distance_squared_to(_shore) > MOVE_EPS_SQ:
			return
		_wind.volume_db = v
		_waves.volume_db = w
		if wet:
			_waves.global_position = _shore
		elif _waves.playing:
			_waves.stop()
		if not live:
			_wind.stop()
		set_process(false)
