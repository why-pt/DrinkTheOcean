extends RefCounted
## Pure navigator. Only Session's Shore.evaluate at the actual actor can authorise E.
## Navigator caches a local route suggestion; it cannot change water, input or missions.
const Shore=preload("res://gameplay/shore_intake_geometry.gd")
const Map=Shore.Map
var _source:=Vector2.INF
var _last_level:=INF
var _last_kit:=-1
var _last_obstacles:Array=[]
var _cache:Dictionary={}

func _segment(a:Vector2,b:Vector2,level:float,obs:Array)->bool:
	var span:=a.distance_to(b)
	if span<.001:return true
	var mid:=(a+b)*.5
	var obstacles:=Shore._nearby(mid,span*.5+Map.ActorContact.RADIUS+.1,obs)
	if Map.ActorContact.solve(a,b,obstacles).distance_to(b)>.012:return false
	var steps:=maxi(1,ceili(span/.38))
	for i in range(1,steps+1):
		var p:=a.lerp(b,float(i)/steps)
		if not Map.walkable(p,level):return false
	return true

func _candidate(a:Vector2,b:Vector2,level:float,kit:int,obs:Array)->Dictionary:
	if not b.is_finite() or not Map.walkable(b,level) or Map.PIER.has_point(b):return {}
	var near:=Shore._nearby(b,2.8,obs)
	for ob:Dictionary in near:
		if Map.ActorContact._distance(b,ob)<.005:return {}
	var hit:=Shore.evaluate(b,level,kit,true,Map.foot_y(b),near)
	if not hit.ok:return {}
	return {"position":b,"waypoint":b}

func _store(at:Vector2,level:float,kit:int,obstacles:Array,result:Dictionary)->Dictionary:
	_source=at;_last_level=level;_last_kit=kit;_last_obstacles=obstacles;_cache=result
	return result

func guide(at:Vector2,level:float,kit:int,obstacles:Array)->Dictionary:
	if at.distance_squared_to(_source)<.60*.60 and absf(_last_level-level)<.001 and _last_kit==kit and is_same(_last_obstacles,obstacles) and not _cache.is_empty() and at.distance_squared_to(_cache.waypoint)>.32*.32:
		return _cache
	var radius:=-level/Map.SHORE_SLOPE
	var choices:Array[Vector2]=[]
	var a:Vector2=Map.DRY_RIM.back()
	for b:Vector2 in Map.DRY_RIM:
		var e:=b-a;var length:=e.length();var tangent:=e/length;var out:=Vector2(tangent.y,-tangent.x)
		var t:=clampf((at-a).dot(tangent),0,length)
		# Project onto the real segment, also sample to either side of queues,
		# rocks or a dock. Curved convex endcaps need the radial projection.
		for offset:float in [0.,1.4,-1.4,3.8,-3.8]:
			var p:=a+tangent*clampf(t+offset,0.,length)+out*radius
			choices.append(p)
		var radial:=at-b
		if radial.length_squared()>.001:choices.append(b+radial.normalized()*radius)
		a=b
	choices.sort_custom(func(x:Vector2,y:Vector2)->bool:return at.distance_squared_to(x)<at.distance_squared_to(y))
	var checked:Dictionary={}
	var usable:Array[Vector2]=[]
	for p:Vector2 in choices:
		var q:=Vector2i((p*10.).round())
		if checked.has(q):continue
		checked[q]=true
		# Concave corners may be inside the NEIGHBOURING arm of the island.
		# They cannot become guidance targets simply because one segment is near.
		if absf(Map.coast_distance(p)-radius)>.012:continue
		var candidate:=_candidate(at,p,level,kit,obstacles)
		if candidate.is_empty():continue
		if _segment(at,p,level,obstacles):
			return _store(at,level,kit,obstacles,candidate)
		usable.append(p)
		if usable.size()>=12:break
	# A tree, cabin, or pier can obstruct an otherwise good straight line.
	# Pick a real, walkable intermediate bend. If none exists, the caller
	# retains the authored route to the marked beginner descent.
	for p:Vector2 in usable:
		var base:=p-at;var side:=Vector2(-base.y,base.x).normalized()
		for t:float in [.22,.5,.75]:
			for offset:float in [1.4,-1.4,3.,-3.,6.,-6.,10.,-10.]:
				var turn:=at+base*t+side*offset
				if _segment(at,turn,level,obstacles) and _segment(turn,p,level,obstacles):
					return _store(at,level,kit,obstacles,{"position":p,"waypoint":turn})
	return _store(at,level,kit,obstacles,{})
