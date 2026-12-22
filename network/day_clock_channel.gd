extends Node
## A separate child keeps Session's stable admission RPC table compatible
## across versions. Host has the only authoritative clock. Guest prediction
## approaches periodic samples smoothly and never runs time backwards.
const Clock=preload("res://gameplay/isle_day_clock.gd")
const SNAPSHOT_SECONDS := 2.0
var _host_ms := float(Clock.START_MS)
var _display_ms := float(Clock.START_MS)
var _target_ms := float(Clock.START_MS)
var _real_seconds := Clock.DEFAULT_REAL_SECONDS
var _outgoing := 0.0
var _last_received := -1
var _serial := 0
var _subscribed := 0
var _host_running := false
var _guest_synced := false

func close_clock() -> void:
	_host_ms=float(Clock.START_MS)
	_display_ms=_host_ms
	_target_ms=_host_ms
	_outgoing=0.0
	_last_received=-1
	_serial=0
	_subscribed=0
	_host_running=false
	_guest_synced=false
	set_process(false)

func start_host(saved_ms: Variant) -> void:
	close_clock()
	_real_seconds=Clock.seconds_configured()
	_host_ms=float(Clock.initial_ms(saved_ms))
	_display_ms=_host_ms
	_host_running=true

func saved_ms() -> int:
	return floori(_host_ms) if _host_running else Clock.START_MS

func visual_ms() -> float:
	return _host_ms if _host_running else _display_ms

func _rate() -> float:
	return Clock.DAY_MS / _real_seconds

func tick_host(delta: float, has_guest: bool) -> void:
	if not _host_running or not multiplayer.is_server() or not is_finite(delta) or delta<=0.0:
		return
	_host_ms=Clock.wrap_ms(_host_ms+delta*_rate())
	if has_guest and _subscribed > 1:
		_outgoing+=delta
		if _outgoing>=SNAPSHOT_SECONDS:
			_outgoing=fmod(_outgoing,SNAPSHOT_SECONDS)
			_serial+=1
			snapshot_periodic.rpc_id(_subscribed,saved_ms(),_serial)

func offer() -> Array:
	# Advertise with the ordinary reliable world packet, before its scene is
	# activated. Old guests drop this optional tourism metadata normally.
	return [saved_ms(),_real_seconds,_serial]

func accept_offer(value: Variant) -> void:
	if multiplayer.is_server() or _guest_synced or not value is Array or value.size()!=3:
		return
	var ms: Variant=value[0]
	var duration: Variant=value[1]
	var serial: Variant=value[2]
	if not Clock.valid_ms(ms) or not (duration is int or duration is float) or not serial is int or serial<0:
		return
	if not is_finite(float(duration)) or float(duration)<Clock.MIN_REAL_SECONDS or float(duration)>Clock.MAX_REAL_SECONDS:
		return
	_real_seconds=float(duration)
	_guest_synced=true
	_last_received=int(serial)
	_target_ms=float(ms)
	_display_ms=_target_ms
	set_process(true)
	# By construction this runs only after a host has advertised support for
	# this child. A p24 build without the feature never receives this RPC.
	subscribe.rpc_id(1)

@rpc("any_peer","call_remote","reliable")
func subscribe() -> void:
	if not multiplayer.is_server() or not _host_running:
		return
	var id:=multiplayer.get_remote_sender_id()
	if id>1 and get_parent().positions.has(id):
		_subscribed=id
		_outgoing=0.0

func forget_peer(id: int) -> void:
	if id==_subscribed:
		_subscribed=0
		_outgoing=0.0
@rpc("authority","call_remote","unreliable_ordered",5)
func snapshot_periodic(ms: int,serial: int) -> void:
	# A periodic packet can arrive first on a distinct ENet channel. Reliable
	# initial goes first to the game, and later samples can never rewind it.
	if multiplayer.is_server() or not _guest_synced or _last_received>=serial or not Clock.valid_ms(ms):
		return
	_last_received=serial
	_target_ms=float(ms)

func _process(delta: float) -> void:
	if not _guest_synced or not is_finite(delta) or delta<=0.0:
		return
	# No pause or abrupt wrap visually. A positive or negative correction is
	# capped to 28% of the forward rate so the sun never reverses or teleports.
	var step:=delta*_rate()
	_target_ms=Clock.wrap_ms(_target_ms+step)
	var error:=Clock.offset(_display_ms,_target_ms)
	var correction:=clampf(error*(1.0-exp(-delta*1.72)),-step*.28,step*.28)
	_display_ms=Clock.wrap_ms(_display_ms+step+correction)
