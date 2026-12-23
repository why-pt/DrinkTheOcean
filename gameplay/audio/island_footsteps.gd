extends Node


const World = preload("res://gameplay/open_map.gd")
const Turf = preload("res://gameplay/isle_grass_cover.gd")
const PATH: = "res://gameplay/audio/assets/footsteps/%s_%02d.wav"
const KINDS: = [&"sand", &"grass", &"wood", &"wade"]
const COUNTS: = [4, 3, 3, 3]
signal step_played(material: StringName, landing: bool)
signal contact_played(material: StringName, action: StringName, world_at: Vector3)
const REFERENCE_M: = 2.2
const SILENT_M: = 23.0
var _last_at: = Vector2.INF
var _was_airborne: = false
var _airtime: = 0.0
var _distance: = 0.0
var _since: = 10.0
var _rng: = RandomNumberGenerator.new()
var _banks: = {}
var _last_pick: = {}
var _voices: Array[AudioStreamPlayer3D] = []
var _foot_y: = INF
var _motion_age: = 0.0
var _speed_est: = 2.2
var _voice: = 0

func _ready() -> void :
	_rng.randomize()
	for k in KINDS.size():
		var samples: Array[AudioStream] = []
		for i in int(COUNTS[k]):
			var path: = PATH % [KINDS[k], i + 1]
			if ResourceLoader.exists(path): samples.append(load(path) as AudioStream)
		_banks[KINDS[k]] = samples
	for i in 2:
		var voice: = AudioStreamPlayer3D.new()
		voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		voice.unit_size = REFERENCE_M
		voice.max_distance = SILENT_M
		voice.max_db = 0.0
		voice.panning_strength = 0.92
		voice.attenuation_filter_cutoff_hz = 13000.0
		voice.attenuation_filter_db = -12.0
		voice.bus = &"SFX"
		add_child(voice)
		_voices.append(voice)

func reset_tracking() -> void :
	_last_at = Vector2.INF
	_was_airborne = false
	_airtime = 0.0
	_distance = 0.0
	_since = 10.0
	_motion_age = 0.0;_speed_est = 2.2;_foot_y = INF
	for voice in _voices: voice.stop()

func material_at(at: Vector2, water_y: float) -> StringName:

	if World.PIER.has_point(at): return &"wood"
	if water_y - World.ground_y(at) > 0.015: return &"wade"

	if Turf.sample(Turf._cached, at) >= 0.25: return &"grass"
	return &"sand"

func advance(at: Vector2, airborne: bool, water_y: float, delta: float, enabled: = true, foot_y: float = INF) -> StringName:
	if not enabled or not at.is_finite() or not is_finite(water_y) or delta <= 0.0 or delta > 0.35:
		reset_tracking()
		return &""
	_foot_y = foot_y
	if not _last_at.is_finite():
		_last_at = at
		_was_airborne = airborne
		return &""
	var moved: = _last_at.distance_to(at)
	_last_at = at
	_since += delta
	_motion_age += delta
	if moved > minf(1.65, 0.56 + _motion_age * 5.0):
		_distance = 0.0;_airtime = 0.0;_was_airborne = airborne;_motion_age = 0.0
		return &""
	if moved > 0.002:

		_speed_est = lerpf(_speed_est, clampf(moved / maxf(delta, _motion_age), 0.0, 4.5), 1.0 - exp(-8.0 * _motion_age))
		_motion_age = 0.0
	if airborne:
		if not _was_airborne: _sound(material_at(at, water_y), &"takeoff")
		_was_airborne = true;_airtime += delta;_distance = 0.0
		return &""
	if _was_airborne:
		var land: = _airtime >= 0.11
		_was_airborne = false;_airtime = 0.0;_distance = 0.0
		if land:
			return _sound(material_at(at, water_y), &"land")
	if moved <= 0.002:
		if _motion_age > 0.45: _distance = 0.0
		return &""
	_distance += moved


	var stride: = clampf(0.7 + 0.17 * _speed_est, 0.75, 1.29)
	if _distance < stride or _since < 0.22: return &""
	_distance = fmod(_distance, stride)
	return _sound(material_at(at, water_y), &"run" if _speed_est >= 2.6 else &"walk")

func _sound(kind: StringName, action: StringName) -> StringName:
	var land: = action == &"land"
	var samples: Array = _banks.get(kind, [])
	if samples.is_empty() or _voices.is_empty(): return &""
	var i: = _rng.randi_range(0, samples.size() - 1)
	if samples.size() > 1 and i == int(_last_pick.get(kind, -1)):
		i = (i + _rng.randi_range(1, samples.size() - 1)) % samples.size()
	_last_pick[kind] = i
	var p: = _voices[_voice];_voice = 1 - _voice
	p.stop();p.stream = samples[i]
	var height: = _foot_y if is_finite(_foot_y) else World.foot_y(_last_at)
	p.global_position = Vector3(_last_at.x, height + 0.08, _last_at.y)
	var gain: = -3.2 if land else (-9.0 if action == &"takeoff" else (-5.5 if action == &"run" else -6.8))
	p.volume_db = gain + _rng.randf_range( - 0.8, 0.4)
	p.pitch_scale = _rng.randf_range(0.915, 0.962) if land else _rng.randf_range(0.97, 1.035) + (0.025 if action == &"takeoff" else 0.0)
	p.play();_since = 0.0
	if action != &"takeoff": step_played.emit(kind, land)
	contact_played.emit(kind, action, p.global_position)
	return kind
