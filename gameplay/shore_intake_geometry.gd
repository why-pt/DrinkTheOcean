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

static func evaluate(at: Vector2, surface_y: float, kit: int, grounded: bool, feet_height: float, obstacles: Array=[]) -> Dictionary:
	if not at.is_finite() or not is_finite(surface_y) or not is_finite(feet_height):
		return _refused(RESULT_POSITION)
	if absf(at.x-CENTER_X)>HALF_WIDTH or at.y>NORTH_LIMIT or at.y<SOUTH_SEARCH_LIMIT:
		return _refused(RESULT_POSITION)
	if at.distance_to(Balance.TRADE_TANK)<=Balance.TRADE_INTERACT_RADIUS or at.distance_to(Balance.TRADE_REGISTER)<=Balance.TRADE_INTERACT_RADIUS:
		return _refused(RESULT_POSITION)
	var terrain:=Map.ground_y(at)
	if not grounded or absf(feet_height-terrain)>.11:
		return _refused(RESULT_AIR)
	if not Map.walkable(at,surface_y):
		return _refused(RESULT_ACCESS)
	var edge:=edge_at_x(at.x,surface_y)
	var wet:=edge_at_x(at.x,surface_y,WET_SAMPLE_DEPTH)
	if not edge.is_finite() or not wet.is_finite():
		return _refused(RESULT_NO_SURFACE)
	var edge_gap:=HOSE_EDGE_GAP if kit==Gear.HOSE else HAND_EDGE_GAP
	if at.y-edge.y>edge_gap:
		return _refused(RESULT_DRY,edge)
	# Probe the wet side, never a sandy point that merely lies close to it.
	wet.y=minf(wet.y,at.y-.11)
	var reach:=Gear.reach(kit,Balance.TRADE_INTERACT_RADIUS)
	if at.distance_to(wet)>reach or Map.ground_y(wet)>surface_y-WET_SAMPLE_DEPTH+0.004:
		return _refused(RESULT_DRY,edge)
	if not _safe_bank(at,wet) or not _clear_line(at,feet_height,wet,surface_y,obstacles):
		return _refused(RESULT_ACCESS,edge)
	return {"ok":true,"reason":RESULT_OK,"edge":edge,"target":Vector3(wet.x,surface_y+.012,wet.y)}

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
	for i in range(1,subdivisions):
		var f:=float(i)/subdivisions
		var point:=at.lerp(to,f)
		var ray_y:=lerpf(feet+1.23,water_y+.012,f)
		if Map.ground_y(point)>ray_y-.015:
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
