extends Node3D
## Optional trade-island encounter. Only the server chooses origin and locks each
## shot. Clients render the same tuple. Never writes saves, cargo, wallet or sea.
const Map = preload("res://gameplay/open_map.gd")
const FX = preload("res://events/nessie/nessie_fx.gd")
const Feedback=preload("res://events/nessie/nessie_feedback.gd")
const SCENE = "res://events/art/nessie.tscn"
const VOICE_DIR = "res://events/voice/"
const CUES = ["nessie_claim","nessie_spit","nessie_grumble"]
const LINES = ["Это моя вода, блядь! Моя!","Хрен вам, а не океан!","С ведром припёрлись, охренеть!"]
const FINISH := 12.0
const SPIT_1 := 3.2
const SPIT_2 := 7.0
const FLIGHT := 0.82
const CUE_RANGE := 27.0
var _session:Node
var _connection:MultiplayerPeer
var _event:Dictionary = {}
var _serial:=0
var _age:=0.0
var _next:=70.0
var _spoken:=false
var _last_impact:=0
var _rng:=RandomNumberGenerator.new()
var monster:Node3D
var projectile:=FX.new()
var _voice:=AudioStreamPlayer3D.new()
var _effect:=AudioStreamPlayer3D.new()
var _caption:=Label3D.new()
var _feedback:=Feedback.new()
var _feedback_shot:=0
var _caption_until:=-1.0
var _cache:Dictionary = {}

func _ready()->void:
	add_child(projectile)
	add_child(_voice);add_child(_effect)
	for audio:AudioStreamPlayer3D in [_voice,_effect]:
		audio.bus=&"SFX" if AudioServer.get_bus_index(&"SFX")>=0 else &"Master"
		audio.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		audio.unit_size=3.0
		audio.max_distance=CUE_RANGE
		audio.panning_strength=1.0
		audio.volume_db=-3.0 if audio==_voice else -7.0
	if ResourceLoader.exists(SCENE):
		monster=(load(SCENE) as PackedScene).instantiate()
		add_child(monster);monster.hide()
	add_child(_caption)
	add_child(_feedback)
	_caption.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	_caption.pixel_size=.0024;_caption.font_size=42;_caption.outline_size=9
	_caption.modulate=Color(1.0,1.0,1.0,0.0);_caption.outline_modulate=Color(0,0,0,0)
	_caption.hide()
	set_physics_process(true)

func is_active()->bool:
	return not _event.is_empty()

func snapshot()->Dictionary:
	if not is_active():return {}
	var s:=_event.duplicate()
	s.age=_age
	return s

func _clear_event()->void:
	_event={};_age=0.0;_spoken=false;_last_impact=0;_feedback_shot=0
	_feedback.reset()
	if monster:monster.hide()
	projectile.reset();_caption.hide();_caption_until=-1
	_voice.stop();_effect.stop()

func _bind(session:Node)->void:
	_session=session
	var p:MultiplayerPeer=session.peer
	if _connection!=p:
		_clear_event();_connection=p;_serial=0
		_rng.randomize()
		_next=_rng.randf_range(42.0,85.0)

func _physics_process(dt:float)->void:
	var s:Node=get_parent().get_node_or_null("Session")
	if s==null:return
	_bind(s)
	if s.peer==null or s.connecting or not s.trade_mode:return
	if not s.positions.has(multiplayer.get_unique_id()):return
	var server:=multiplayer.is_server()
	if not is_active():
		if server:
			_next-=dt
			if _next<=0.0:
				_next=_rng.randf_range(17.0,35.0)
				var ids:Array=s.positions.keys()
				if ids.size()>1 and _rng.randi_range(0,1)==1:ids.reverse()
				for id in ids:
					if host_begin_near(int(id)):break
		return
	_age+=dt
	if server:
		# A disconnected participant isn't a target. A launched spit still hits the
		# original WORLD point; it never homes in on a player who already dodged.
		if _age>=FINISH:
			_clear_event();_next=_rng.randf_range(150.0,300.0)
			_publish()
			return
		if int(_event.shot)>0 and int(_event.get("resolved",0))<int(_event.shot) and _age-float(_event.at)>=FLIGHT*float(_event.get("stop_u",1.0)):
			_resolve_impact()
		if _age>=SPIT_1 and int(_event.shot)==0:
			_launch(1)
		elif _age>=SPIT_2 and int(_event.shot)==1:
			_launch(2)
	elif _age>=FINISH:
		# Reliable host close is authoritative; don't repeat old cues while waiting.
		if monster:monster.hide()
		projectile.reset();_caption.hide();_feedback.reset()
		return
	_present()

func _spawn_near(pos:Vector2,sea:float)->Vector3:
	# Test actual submerged space around the ENTIRE footprint, including ebb.
	# Pick a broad-water approach rather than placing a neck on a sand slope.
	for distance:float in [7.6,10.5,14.0,18.0,21.0]:
		var best:=Vector3.INF;var depth:=0.0
		for i in 32:
			var dir:=Vector2.from_angle(float(i)*TAU/32.)
			var q:=pos+dir*distance
			if Map.PIER.grow(2.4).has_point(q):continue
			var d:=100.0
			for offset:Vector2 in [Vector2.ZERO,Vector2(1.7,0),Vector2(-1.7,0),Vector2(0,1.7),Vector2(0,-1.7)]:
				d=minf(d,sea-Map.ground_y(q+offset))
			if d>1.0 and d>depth:
				best=Vector3(q.x,sea,q.y);depth=d
		if best.is_finite():return best
	return Vector3.INF

func host_begin_near(peer_id:int=1)->bool:
	var s:Node=get_parent().get_node_or_null("Session")
	if s==null:return false
	_bind(s)
	if not s.peer or s.connecting or not s.trade_mode or not multiplayer.is_server() or not s.positions.has(peer_id) or is_active():return false
	if "ufo_raid" in s and s.ufo_raid!=null and s.ufo_raid.has_method("active") and s.ufo_raid.active():return false
	var at:Vector2=s.positions[peer_id]
	var spawn:=_spawn_near(at,s.trade_sea_surface_y())
	if not spawn.is_finite():return false
	_serial+=1
	var target:=Vector3(at.x,s.actor_foot_y(peer_id)+.94,at.y)
	_event={"id":_serial,"origin":spawn,"target_peer":peer_id,"first_peer":peer_id,"target":target,
		"shot":0,"mouth":spawn+Vector3.UP*2.35,"at":0.0,"line":_rng.randi_range(0,2),
		"resolved":0,"result":"","impact":target,"stop_u":1.0}
	_age=0.0;_spoken=false;_last_impact=0
	_show_model();_sfx("nessie_emerge",spawn)
	_publish()
	return true

func _show_model()->void:
	if monster:
		monster.position=_event.origin
		monster.show()
		_pose()

func _aim_peer(n:int)->int:
	var current:int=_event.first_peer
	if n==2:
		for id:int in _session.positions:
			if id!=current:
				var p:Vector2=_session.positions[id]
				if p.distance_to(Vector2(_event.origin.x,_event.origin.z))<CUE_RANGE:
					return id
	if _session.positions.has(current):return current
	return 1

func _launch(n:int)->void:
	var id:=_aim_peer(n)
	if not _session.positions.has(id):return
	var p:Vector2=_session.positions[id]
	var height:=float(_session.actor_foot_y(id))+.94
	var hit:=Vector3(p.x,height,p.y)
	# If someone ran inland after the warning, cap the throw at its actual reach.
	var from:Vector3=_event.origin
	if Vector2(hit.x,hit.z).distance_to(Vector2(from.x,from.z))>CUE_RANGE:
		var limit:=Vector2(from.x,from.z).move_toward(Vector2(hit.x,hit.z),CUE_RANGE)
		hit=Vector3(limit.x,maxf(float(_session.trade_sea_surface_y()),Map.ground_y(limit))+.12,limit.y)
	_event.target_peer=id;_event.target=hit;_event.shot=n;_event.at=_age
	_pose()
	_event.mouth=monster.get_mouth_position() if monster and monster.has_method("get_mouth_position") else from+Vector3.UP*2.35
	_event.stop_u=_stop_fraction(_event.mouth,hit,_session._trade_obstacles())
	_event.impact=FX.arc(_event.mouth,hit,_event.stop_u)
	_event.result=""
	_publish()

# Only the host traces the short arc against cheap deterministic scene proxies.
# Dynamic decorative vegetation is non-solid; existing solid roof/wall shapes
# and terrain stop the shot. Abort before the first intersection.
static func _stop_fraction(mouth:Vector3,target:Vector3,obstacles:Array)->float:
	var steps:=maxi(24,ceili(mouth.distance_to(target)/.12))
	# Cache nearby obstacle heights relative to their center; avoid rebuilding
	# or raycasting at every render frame.
	var touching: Array=[]
	for o:Dictionary in obstacles:
		var q:=Vector2(o.center)
		var r:=float(o.get("radius",0.0))+Vector2(o.get("half",Vector2.ZERO)).length()
		var a:=Vector2(mouth.x,mouth.z);var b:=Vector2(target.x,target.z)
		var closest:=Geometry2D.get_closest_point_to_segment(q,a,b)
		if closest.distance_to(q)<=r+.16:
			var base:=Map.ground_y(q)
			touching.append([o,base+float(o.get("bottom",0.0)),base+float(o.get("top",99.0))])
	for i in range(1,steps+1):
		var u:=float(i)/steps
		var point:=FX.arc(mouth,target,u)
		var at:=Vector2(point.x,point.z)
		if point.y<Map.ground_y(at)+.025:return u
		for row:Array in touching:
			if point.y<float(row[1])-.035 or point.y>float(row[2])+.035:continue
			var shape:Dictionary=row[0]
			var delta:=at-Vector2(shape.center)
			if shape.has("radius"):
				if delta.length()<=float(shape.radius)+.03:return u
			else:
				var h:=Vector2(shape.half)+Vector2.ONE*.03
				var d:=delta.rotated(float(shape.get("yaw",0.0))).abs()
				if d.x<=h.x and d.y<=h.y:return u
	return 1.0

func _resolve_impact()->void:
	var shot:=int(_event.shot)
	if shot<=int(_event.get("resolved",0)):return
	_event.resolved=shot
	var who:=int(_event.target_peer)
	if not _session.positions.has(who):
		_event.result="departed"
	elif float(_event.get("stop_u",1.0))<.99999:
		_event.result="blocked"
	else:
		var at:Vector2=_session.positions[who]
		var chest:=Vector3(at.x,_session.actor_foot_y(who)+.94,at.y)
		# Player can sidestep or jump. Cosmetic only; no water or money change.
		_event.result="hit" if chest.distance_to(_event.impact)<=.40 else "dodge"
	_publish()

func _publish()->void:
	# One reliable snapshot on arrival, each throw and departure. This uses the
	# existing optional tourism dictionary (including on admission), no new RPC.
	if _session.positions.size()>1:_session._send_world(false)

func apply_offer(data:Variant,s:Node)->void:
	if s.peer==null or multiplayer.is_server():return
	_bind(s)
	if not data is Dictionary or data.is_empty():
		_clear_event();return
	for k in ["id","shot","line","target_peer","first_peer"]:
		if not data.get(k) is int:return
	for k in ["age","at"]:
		if not (data.get(k) is float or data.get(k) is int) or not is_finite(float(data[k])):return
	for k in ["origin","target","mouth"]:
		if not data.get(k) is Vector3 or not (data[k] as Vector3).is_finite():return
	if data.id<=0 or data.shot not in [0,1,2] or data.line not in [0,1,2] or data.age<0 or data.age>FINISH+.5 or data.at<0 or data.at>data.age+.02:return
	# Additional fields use the same reliable host-only wire. Old state defaults
	# to inert feedback; malformed extensions never trigger on-screen effects.
	if data.has("resolved"):
		if not data.resolved is int or data.resolved<0 or data.resolved>data.shot or not data.result in ["","hit","dodge","blocked","departed"] or not data.impact is Vector3 or not (data.impact as Vector3).is_finite():return
		if not (data.stop_u is float or data.stop_u is int) or not is_finite(float(data.stop_u)) or data.stop_u<=0.0 or data.stop_u>1.0:return
	var is_new:bool=not is_active() or int(data.id)!=int(_event.id)
	if not is_new and (data.shot<_event.shot or float(data.age)<float(_event.get("wire_age",0.0))-.001):return
	if is_new:
		_clear_event()
		_age=float(data.age)
		# Late join: skip settled sounds and previous salvos, retain only the live visual.
		_spoken=_age>2.2
		_last_impact=data.shot if data.shot>0 and _age-data.at>FLIGHT*float(data.get("stop_u",1.0))+.15 else maxi(0,int(data.shot)-1)
		_feedback_shot=int(data.get("resolved",0)) # late join never replays verdict
	else:
		_age=maxf(_age,float(data.age))
	_event=data.duplicate()
	_event.wire_age=float(data.age)
	_show_model()
	if is_new and _age<.5:_sfx("nessie_emerge",_event.origin)
	_present()

func _pose()->void:
	if not monster:return
	var goal:Vector3=_event.target
	var facing:=Vector3(goal.x,_event.origin.y,goal.z)
	if monster.position.distance_squared_to(facing)>.001:monster.look_at(facing,Vector3.UP)
	if not monster.has_method("set_pose"):return
	var phase:="aim";var f:=0.0
	if _age<1.6:
		phase="rise";f=_age/1.6
	elif _age>9.2:
		phase="sink";f=(_age-9.2)/(FINISH-9.2)
	elif _event.shot>0 and _age-float(_event.at)<.85:
		phase="spit";f=(_age-float(_event.at))/.85
	else:
		f=clampf((_age-1.6)/1.6,0.0,1.0)
	monster.set_pose(phase,clampf(f,0.0,1.0))

func _present()->void:
	_pose()
	if not _spoken and _age>=1.15:
		_spoken=true
		var point:Vector3=monster.get_mouth_position() if monster and monster.has_method("get_mouth_position") else _event.origin+Vector3.UP*2.2
		_voice_at(int(_event.line),point)
	if int(_event.shot)>0:
		var t:=_age-float(_event.at)
		var stop:=float(_event.get("stop_u",1.0))
		var arrival:=FLIGHT*stop
		projectile.draw_shot(_event.mouth,_event.target,t,FLIGHT,stop)
		if _last_impact<int(_event.shot) and t>=arrival:
			_last_impact=int(_event.shot)
			if t<arrival+.26:_sfx("nessie_splash",_event.get("impact",_event.target))
		var resolved:=int(_event.get("resolved",0))
		if resolved>_feedback_shot and resolved==int(_event.shot):
			_feedback_shot=resolved
			if _event.target_peer==multiplayer.get_unique_id():_feedback.verdict(str(_event.get("result","")),_age)
	if _caption.visible and _age>=_caption_until:_caption.hide()
	_feedback.tick(_age,get_parent().trade_active and not get_parent()._trade_modal_open())

func _stream(key:String)->AudioStream:
	if _cache.has(key):return _cache[key]
	for ext:String in [".wav",".ogg"]:
		var path:=VOICE_DIR+key+ext
		if ResourceLoader.exists(path):
			_cache[key]=load(path);return _cache[key]
	return null

func _sfx(key:String,point:Vector3)->void:
	var stream:=_stream(key)
	if stream:
		_effect.global_position=point
		_effect.stream=stream;_effect.play()

func _voice_at(index:int,point:Vector3)->void:
	var stream:=_stream(CUES[index])
	if stream:
		_voice.global_position=point;_voice.stream=stream;_voice.play()
	var camera:=get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_to(point)<=CUE_RANGE:
		_caption.global_position=point+Vector3.UP*.58
		_caption.text=LINES[index];_caption.show()
		_caption_until=_age+clampf(stream.get_length() if stream else 3.2,2.4,4.6)
		_feedback.say(LINES[index],_age,_caption_until-_age)

