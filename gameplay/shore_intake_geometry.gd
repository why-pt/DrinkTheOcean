extends RefCounted
## Pure shore geometry for trade-water collection. No Session dependency,
## network message, water credit or save state. The caller supplies authoritative
## actor/sea heights and obstacles. The shore itself shifts with the sea.
const Map = preload("res://gameplay/open_map.gd")
const Gear = preload("res://economy/isle_scoop_gear.gd")
const Balance = preload("res://economy/balance.gd")
const CENTER_X := -3.64
const HALF_WIDTH := 0.63
const NORTH_LIMIT := -3.54
const SOUTH_SEARCH_LIMIT := -17.8
const WET_SAMPLE_DEPTH := 0.055
const HAND_EDGE_GAP := 0.60
const HOSE_EDGE_GAP := 1.10
const MAX_BANK_SLOPE := 0.51
const POST_SITE := Vector2(-4.90,-3.38)
const ROAD_AHEAD := Vector2(-3.64,-3.54)
const RESULT_OK := &"ok"
const RESULT_POSITION := &"away"
const RESULT_DRY := &"shore_moved"
const RESULT_AIR := &"air"
const RESULT_ACCESS := &"blocked"
const RESULT_NO_SURFACE := &"no_surface"

# Guidance may remain visible along the retreating wet strip; unlike the action
# it extends slightly onto the dry approach so players can find their way down.
static func on_approach(at: Vector2) -> bool:
	return at.is_finite() and absf(at.x-CENTER_X)<=HALF_WIDTH+0.80 and at.y<=NORTH_LIMIT+1.35 and at.y>=SOUTH_SEARCH_LIMIT

static func edge_at_x(x: float, surface_y: float, depth: float=0.0) -> Vector2:
	if not is_finite(x) or not is_finite(surface_y) or absf(x-CENTER_X)>HALF_WIDTH+0.001:
		return Vector2.INF
	var target_height:=surface_y-maxf(0.0,depth)
	var land:=NORTH_LIMIT
	var sea:=SOUTH_SEARCH_LIMIT
	if Map.ground_y(Vector2(x,land)) < target_height or Map.ground_y(Vector2(x,sea)) > target_height:
		return Vector2.INF
	# On this narrow starter shore the terrain is monotone across the sloping bank.
	for step in 13:
		var mid:float=(land+sea)*0.5
		if Map.ground_y(Vector2(x,mid)) > target_height:
			land=mid
		else:
			sea=mid
	return Vector2(x,sea)

# The renderer and mover share Map.ground_y. Outside the dry rim their beach
# is the -SHORE_SLOPE * signed-distance surface. Projection only proposes a
# direction; the sampled wet endpoint and line of reach below decide the hit.
static func _outward(at:Vector2, distance:float)->Vector2:
	var best:=INF
	var v:=Vector2.ZERO
	var a:Vector2=Map.DRY_RIM.back()
	for b:Vector2 in Map.DRY_RIM:
		var e:=b-a
		var q:=a+e*clampf((at-a).dot(e)/e.length_squared(),0.0,1.0)
		var d:=at.distance_squared_to(q)
		if d<best:
			best=d
			v=(at-q).normalized()*(1.0 if distance>=0 else -1.0) if d>.0000001 else Vector2(e.y,-e.x).normalized()
		a=b
	return v

static func _nearby(at:Vector2, span:float, obstacles:Array)->Array:
	var near:Array=[]
	for ob:Dictionary in obstacles:
		var extent:float=float(ob.radius) if ob.has("radius") else Vector2(ob.get("half",Vector2.ZERO)).length()
		if Vector2(ob.get("center",Vector2.INF)).distance_squared_to(at)<=pow(span+extent,2):near.append(ob)
	return near

static func _directional(at:Vector2, dir:Vector2, delta:float, radius:float, gap:float, reach:float, feet:float, water:float, obstacles:Array)->Dictionary:
	# SDF is 1-Lipschitz. Move at least the missing distance, sampling again at
	# concave bays where the nearest piece of coast may change. Never clamp a
	# dry endpoint into a synthetic water hit.
	var edge:=at+dir*delta
	if absf(Map.coast_distance(edge)-radius)>.005:
		var near:=at;var far:=at+dir*(gap if delta>=0 else -Map.WADING_DEPTH/Map.SHORE_SLOPE-.04)
		if (Map.coast_distance(far)-radius)*signf(delta)<-.002:return {}
		for i in 8:
			var mid:Vector2=(near+far)*.5
			if (Map.coast_distance(mid)-radius)*signf(delta)<0.0:near=mid
			else:far=mid
		edge=far
	if delta>=0 and at.distance_to(edge)>gap+.002:return {}
	var span:=maxf(.10,(edge-at).dot(dir)+WET_SAMPLE_DEPTH/Map.SHORE_SLOPE)
	var needed:=radius+WET_SAMPLE_DEPTH/Map.SHORE_SLOPE
	if span>reach+.0001:return {}
	var wet:=at+dir*span
	if Map.coast_distance(wet)<needed-.001:
		# In narrow coves the closest bank changes along the reach. The SDF
		# need not increase monotonically all the way to the end of the arm.
		# Sample the short physical reach and refine its FIRST underwater hit.
		var last:=span
		var reached:=false
		while last<reach-.0001:
			var step:=minf(reach,last+.065)
			if Map.coast_distance(at+dir*step)>=needed-.001:
				for i in 5:
					var mid:=(last+step)*.5
					if Map.coast_distance(at+dir*mid)<needed:last=mid
					else:step=mid
				wet=at+dir*step;reached=true;break
			last=step
		if not reached:return {}
	if Map.ground_y(wet)>water-WET_SAMPLE_DEPTH+.001 or not _safe_bank(at,wet) or not _clear_line(at,feet,wet,water,obstacles):
		return {}
	return {"ok":true,"reason":RESULT_OK,"edge":edge,"target":Vector3(wet.x,water+.012,wet.y)}

static func evaluate(at: Vector2, surface_y: float, kit: int, grounded: bool, feet_height: float, obstacles: Array=[]) -> Dictionary:
	if not at.is_finite() or not is_finite(surface_y) or not is_finite(feet_height) or at!=at.clamp(Map.VIEW_MIN,Map.VIEW_MAX):return _refused(RESULT_POSITION)
	var radius:=-surface_y/Map.SHORE_SLOPE
	if radius<=0:return _refused(RESULT_NO_SURFACE)
	var d:=Map.coast_distance(at)
	var delta:=radius-d
	var gap:=HOSE_EDGE_GAP if kit==Gear.HOSE else HAND_EDGE_GAP
	# Far from any shore: a cheap refusal. No west-entrance or X/Z whitelist.
	if delta>gap+.002:return _refused(RESULT_DRY if delta<3.0 else RESULT_POSITION)
	if at.distance_to(Balance.TRADE_TANK)<=Balance.TRADE_INTERACT_RADIUS or at.distance_to(Balance.TRADE_REGISTER)<=Balance.TRADE_INTERACT_RADIUS:return _refused(RESULT_POSITION)
	if Map.PIER.has_point(at) or Map.FREIGHT_GANGWAY.has_point(at) or not Map.walkable(at,surface_y):return _refused(RESULT_ACCESS)
	var terrain:=Map.terrain_height(at,d)
	if not grounded or absf(feet_height-terrain)>.11:return _refused(RESULT_AIR)
	var dir:=_outward(at,d)
	if dir.is_zero_approx():return _refused(RESULT_NO_SURFACE)
	var reach:=Gear.reach(kit,Balance.TRADE_INTERACT_RADIUS)
	var near:=_nearby(at,reach+.20,obstacles)
	# Try the shortest dip first. At a concave corner or the side of a post a
	# second valid dip may go AROUND it, never through it.
	for angle:float in [0.0,.38,-.38,.83,-.83,1.19,-1.19,1.39,-1.39,1.57,-1.57,1.72,-1.72]:
		var probe:=_directional(at,dir.rotated(angle),delta,radius,gap,reach,feet_height,surface_y,near)
		if not probe.is_empty():return probe
	return _refused(RESULT_ACCESS)

static func _refused(reason: StringName, edge: Vector2=Vector2.INF) -> Dictionary:
	return {"ok":false,"reason":reason,"edge":edge,"target":Vector3.INF}

static func _safe_bank(at: Vector2, target: Vector2) -> bool:
	var steps:=maxi(3,ceili(at.distance_to(target)/.14))
	var near:=at
	var h:=Map.ground_y(at)
	for i in range(1,steps+1):
		var next:=at.lerp(target,float(i)/steps)
		var lower:=Map.ground_y(next)
		if absf(h-lower)>MAX_BANK_SLOPE*near.distance_to(next):
			return false
		near=next
		h=lower
	return true

static func _clear_line(at: Vector2, feet: float, to: Vector2, water_y: float, obstacles: Array) -> bool:
	var subdivisions:=maxi(4,ceili(at.distance_to(to)/.07))
	for i in range(0,subdivisions+1):
		var f:=float(i)/subdivisions
		var point:=at.lerp(to,f)
		var ray_y:=lerpf(feet+1.23,water_y+.012,f)
		if Map._blocked_by_rock(point) or Map.PIER.has_point(point) or Map.FREIGHT_GANGWAY.has_point(point) or Map.ground_y(point)>ray_y-.015:
			return false
		for ob: Dictionary in obstacles:
			var center:Vector2=ob.get("center",Vector2.INF)
			if not center.is_finite():
				continue
			var offset:=point-center
			var inside:=false
			if ob.has("radius"):
				inside=offset.length_squared()<pow(float(ob.radius)+.015,2)
			elif ob.has("half"):
				var half:=Vector2(ob.half)+Vector2.ONE*.015
				offset=offset.rotated(float(ob.get("yaw",0.0))).abs()
				inside=offset.x < half.x and offset.y < half.y
			if inside:
				var local_y:=ray_y-Map.ground_y(center)
				if local_y>=float(ob.get("bottom",0.0))-.015 and local_y<=float(ob.get("top",INF))+.015:
					return false
	return true
