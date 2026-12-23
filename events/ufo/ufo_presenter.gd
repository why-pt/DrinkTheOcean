extends Node3D
## Presentation only: never changes tank, market, saves or the authoritative raid.
const Base = preload("res://gameplay/trade_base_layout.gd")
const Ground = preload("res://gameplay/open_map.gd")
const ART := "res://events/art/ufo_arrival.tscn"
const VOICE := "res://events/voice/"
const PLACEMENT := Vector2(-1.38, 0.25)
const LINES := {&"approach": "Блядь, опять эта планета!", &"drain": "Качай, блядь, пока не спалили!", &"leave": "Всё, сваливаем нахуй!"}
const SPOKEN := {&"approach": "ufo_arrival", &"drain": "ufo_steal", &"leave": "ufo_depart"}
var session
var craft: Node3D
var hum := AudioStreamPlayer3D.new()
var pump := AudioStreamPlayer3D.new()
var shout := AudioStreamPlayer3D.new()
var _clips := {}
var _fades := {}
var _serial := -1
var _phase: StringName = &"idle"
var _beam := Vector3.ZERO

func _ready() -> void:
	name = "UfoTankRaid"
	var at := Base.TANK + PLACEMENT
	position = Vector3(at.x, Ground.ground_y(at), at.y)
	_beam = Vector3(Base.TANK.x, Ground.ground_y(Base.TANK) + 1.08, Base.TANK.y)
	for player in [hum, pump, shout]:
		player.bus = &"SFX"
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		player.unit_size = 3.0
		player.max_distance = 36.0 if player == shout else 27.0
		add_child(player)
	shout.position = Vector3(0, 0.92, 0)
	hum.position = Vector3(0, 2.45, 0)
	pump.global_position = _beam
	for clip: String in ["ufo_hover", "ufo_pump", "ufo_arrival", "ufo_steal", "ufo_depart"]:
		var path := VOICE + clip + ".wav"
		if ResourceLoader.exists(path):
			var stream: AudioStream = load(path)
			if clip in ["ufo_hover", "ufo_pump"] and stream is AudioStreamWAV:
				var looping: AudioStreamWAV = stream.duplicate()
				looping.loop_mode = AudioStreamWAV.LOOP_FORWARD
				looping.loop_begin = 0
				looping.loop_end = roundi(looping.get_length() * looping.mix_rate)
				stream = looping
			_clips[clip] = stream
	visible = false

func _play(player: AudioStreamPlayer3D, key: String, db: float) -> void:
	if not _clips.has(key):
		return
	if _fades.has(player):
		var pending: Tween = _fades[player]
		if pending != null and pending.is_valid(): pending.kill()
		_fades.erase(player)
	player.bus = &"SFX"
	player.stream = _clips[key]
	player.volume_db = -60.0 if player != shout else db
	player.play()
	if player != shout:
		var tween := create_tween()
		tween.tween_property(player, "volume_db", db, 0.12)
		_fades[player] = tween

func _fade_stop(player: AudioStreamPlayer3D) -> void:
	if not player.playing: return
	if _fades.has(player):
		var old: Tween = _fades[player]
		if old != null and old.is_valid(): old.kill()
	var tween := create_tween()
	tween.tween_property(player, "volume_db", -60.0, 0.12)
	tween.tween_callback(player.stop)
	_fades[player] = tween

func _clear() -> void:
	visible = false
	_fade_stop(hum)
	_fade_stop(pump)
	shout.stop()
	_serial = -1
	_phase = &"idle"

func _process(_delta: float) -> void:
	if not session or not session.peer or not session.trade_mode or not session.ufo_raid.active():
		if _serial != -1: _clear()
		return
	var raid = session.ufo_raid
	# Scene is reused between visits. No hidden node/stream churn in normal play.
	if craft == null and ResourceLoader.exists(ART):
		var g: PackedScene = load(ART)
		if g != null:
			craft = g.instantiate()
			add_child(craft)
	visible = true
	var ph: StringName = raid.phase
	if is_instance_valid(craft):
		craft.call("set_beam_target", _beam)
		craft.call("set_pose", String(ph), raid.progress())
		# The hum and radio physically follow the saucer; during the robbery the
		# radio voice comes from a crew member beside the actual tank.
		var ship: Node3D = craft.get("ship")
		if is_instance_valid(ship):
			hum.global_position = ship.global_position
			var crew: Array = craft.get("crew")
			if not crew.is_empty() and is_instance_valid(crew[0]) and crew[0].visible:
				shout.global_position = crew[0].global_position + Vector3.UP * .65
			else:
				shout.global_position = ship.global_position
	if _serial == int(raid.id) and _phase == ph:
		return
	var fresh_visit := _serial != int(raid.id)
	_serial = raid.id
	_phase = ph
	if fresh_visit:
		_play(hum, "ufo_hover", -12.0)
	if ph == &"drain": _play(pump, "ufo_pump", -11.0)
	else: _fade_stop(pump)
	var cam := get_viewport().get_camera_3d()
	var nearby := cam != null and cam.global_position.distance_squared_to(global_position) <= 36.0 * 36.0
	# A player joining late sees current pose/loops, never a replay of old dialogue.
	if SPOKEN.has(ph) and (not fresh_visit or float(raid.age) < 1.0):
		_play(shout, SPOKEN[ph], -3.0)
		if nearby:
			var line := "Пришелец: «%s»" % LINES[ph]
			if ph == &"drain": line += "  •  НЛО откачивает воду из бака."
			elif ph == &"leave": line += "  •  Похищено: %s л." % ("%.3f" % (float(raid.total_ml) / 1000.0)).replace(".", ",")
			session.status.emit(line)
