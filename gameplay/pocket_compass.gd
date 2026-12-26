extends Node3D
## Standalone camera-local artifact. The host chooses the hand slot; this code
## only draws it. The original island's north is +Z, geographical east is +X.
signal readout_changed(text:String)
const Hands=preload("res://gameplay/crew_hands.gd")
const DIRECTIONS:=["С","СВ","В","ЮВ","Ю","ЮЗ","З","СЗ"]
const REST:=Vector3(-.205,-.117,-.455)
const Prop=preload("res://gameplay/pocket_compass_prop.gd")
var _equipped:=false
var _target:=Vector2.INF
var _title:=""
var _distance:=-1.
var _seat:=0
var _face:=Prop.new()
var _palm:=Hands.new()
var _bearing_pos:=0.
var _north_pos:=0.
var _fresh:=true
var _last_forward:=Vector2(0,-1)
var _readout:=""
var _clock:=0.
var _step_pos:=Vector2.ZERO
var _step_weight:=0.
var _step_phase:=0.
var _have_anchor:=false
var _station_use:=false
var _station_blend:=0.

func set_station_use(on:bool)->void:
	_station_use=on

func _ready()->void:
	name=&"PocketCompass";position=REST;rotation_degrees=Vector3(32,0,-4)
	_face.name=&"TideCompassProp";add_child(_face)
	_palm.name=&"CompassSupportHand";add_child(_palm)
	_palm.set_crew_slot(_seat)
	_palm.set_compass_grip()
	set_equipped(_equipped)

func set_costume(id:int)->void:
	if is_instance_valid(_palm) and _palm.is_node_ready(): _palm.set_costume(id)

func set_crew_slot(seat:int)->void:
	_seat=clampi(seat,0,1)
	if _palm.is_node_ready():_palm.set_crew_slot(_seat)

func set_equipped(on:bool)->void:
	_fresh=_fresh or (on and not _equipped)
	if on!=_equipped:
		_have_anchor=false;_step_weight=0.;_station_blend=1. if _station_use else 0.
	_equipped=on;visible=on;set_process(on)
	if is_node_ready() and on:_update(0.)

func set_target(waypoint:Vector2,label:String,remaining_metres:float=-1.0)->void:
	if not waypoint.is_finite():clear_target();return
	_target=waypoint;_title=label.strip_edges();_distance=remaining_metres

func clear_target()->void:
	_target=Vector2.INF;_title="";_distance=-1.

func direction_readout()->String:return _readout

func _process(delta:float)->void:
	if _equipped and is_visible_in_tree():_update(delta)

func _update(delta:float)->void:
	var cam:=get_parent() as Camera3D
	if not cam:return
	# Ignore pitch and camera roll. If looking straight up/down, keep last yaw.
	var look:=-cam.global_basis.z
	var f:=Vector2(look.x,look.z)
	if f.length_squared()>.0001:_last_forward=f.normalized()
	f=_last_forward
	var right:=Vector2(-f.y,f.x)
	var north:=Vector2(0,1)
	var at:=Vector2(cam.global_position.x,cam.global_position.z)
	if delta>0.:
		var travel:=at.distance_to(_step_pos) if _have_anchor else 0.
		_step_pos=at;_have_anchor=true
		if travel>1.:travel=0.;_step_weight=0.
		_step_phase=fposmod(_step_phase+travel*TAU/1.06,TAU)
		_step_weight=lerpf(_step_weight,clampf((travel/delta-.08)/1.2,0.,1.),1.-exp(-12.*delta))
		_station_blend=lerpf(_station_blend,1. if _station_use else 0.,1.-exp(-12.*delta))
	# Keep the compass readable on the move. Sway body + hand together;
	# north and the target vector remain computed from camera yaw only.
	position=REST+_step_weight*Vector3(.004*sin(_step_phase),.003*cos(2.*_step_phase),0.)+_station_blend*Vector3(-.018,-.205,.022)
	rotation_degrees=Vector3(32,0,-4)+_step_weight*Vector3(.4*cos(2.*_step_phase),0.,.6*sin(_step_phase))+_station_blend*Vector3(-16,0,-8)
	var offset:=_target-at if _target.is_finite() else north
	var close:=offset.length_squared()<.04
	var want:=north if close else offset.normalized()
	var bearing:=-atan2(want.dot(right),want.dot(f))
	var north_rel:=-atan2(north.dot(right),north.dot(f))
	var blend:=1.0 if _fresh else 1.-exp(-12.*minf(delta,.12))
	_bearing_pos=lerp_angle(_bearing_pos,bearing,blend);_north_pos=lerp_angle(_north_pos,north_rel,blend)
	_face.set_bearings(_bearing_pos,_north_pos)
	_clock+=delta
	if _clock<.13 and not _fresh:return
	_clock=0.;_fresh=false
	var degrees:=posmod(roundi(rad_to_deg(atan2(f.x,f.y))),360)
	var next:="%s · курс %03d°"%[DIRECTIONS[posmod(roundi(degrees/45.),8)],degrees]
	if _target.is_finite() and not _title.is_empty():
		var absolute:=posmod(roundi(rad_to_deg(atan2(want.x,want.y))/45.),8)
		next=_title+" · "+("рядом" if close and _distance<=1. else String(DIRECTIONS[absolute]))
		if _distance>=0.0:next+=" · %d м"%roundi(_distance)
	if next!=_readout:
		_readout=next;readout_changed.emit(_readout)

