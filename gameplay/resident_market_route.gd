extends RefCounted
## Host-only mainland footpath. Ending a route does not book an order by itself.
## Then the demand scheduler still checks resident ID, leg token, elapsed and radius.
const Map = preload("res://gameplay/open_map.gd")
const Housing = preload("res://gameplay/isle_housing_layout.gd")
const SPEED := 1.18
const TradeBase = preload("res://gameplay/trade_base_layout.gd")
const APPROACH := TradeBase.APPROACH # Waiting yard, not the checkout's head.
const VALIDATION_STEP := 0.205
const POSITION_EPS := 0.023
const MAX_FRAME := 0.12
const MIN_WALK_MS := 4000

static func home_anchor(resident_id: int, occupied_sites: int) -> Vector2:
	var site := posmod(resident_id,clampi(occupied_sites,1,Housing.SITES.size()))
	return Housing.home_anchor(site,resident_id)

static func _design_route(resident_id: int, occupied_sites: int, via: int) -> PackedVector2Array:
	var site := posmod(resident_id,clampi(occupied_sites,1,Housing.SITES.size()))
	var points := PackedVector2Array([Housing.home_anchor(site,resident_id)])
	points.append_array(Housing.to_junction(site))
	var branch := 3 if via == 0 else 2
	for i in range(Housing.FROM_SOUTH.size()-2,branch-1,-1):
		points.append(Housing.FROM_SOUTH[i])
	# Peel off the mainland path on its west shoulder, before the port branch.
	if via != 0:
		points.append(Vector2(2.40,4.85))
	points.append(APPROACH)
	return points

static func _validate_leg(a: Vector2,b: Vector2,surface: float,obstacles: Array) -> bool:
	var steps := maxi(1,ceili(a.distance_to(b)/VALIDATION_STEP))
	if not Map.walkable(a,surface) or not Map.walkable(b,surface):
		return false
	var at := a
	for i in range(1,steps+1):
		var next := a.lerp(b,float(i)/float(steps))
		if Map.walk(at,next,surface,obstacles).distance_to(next)>POSITION_EPS:
			return false
		at = next
	return true

## Accept a real actor position near its checked home exit; no teleport from a
## faraway attraction or unsettled boat. The caller can finish its current errand first.
static func make_plan(resident_id: int, occupied_sites: int, current: Vector2, surface: float = Map.TIDE_FULL, obstacles: Array = []) -> Dictionary:
	if resident_id < 0 or not current.is_finite() or not is_finite(surface):
		return {}
	if current.distance_to(home_anchor(resident_id,occupied_sites)) > 1.20:
		return {}
	for variant in 2:
		var points := _design_route(resident_id,occupied_sites,variant)
		if not current.is_equal_approx(points[0]):
			points.insert(0,current)
		var ok := true
		var travel_s := 0.0
		var travel_m := 0.0
		for i in range(1,points.size()):
			var a := points[i-1]
			var b := points[i]
			if not _validate_leg(a,b,surface,obstacles):
				ok = false
				break
			var length := a.distance_to(b)
			travel_m += length
			travel_s += length/(SPEED*maxf(0.7,Map.walk_speed(a.lerp(b,0.5),surface)))
		if ok and points[-1].is_equal_approx(APPROACH):
			return {"points":points,"index":1,"at":current,"distance":travel_m,
				"travel_ms":maxi(MIN_WALK_MS,ceili(travel_s*1000.0)),"via":variant,
				"arrived":false,"blocked":false}
	return {}

static func make_return(completed: Dictionary, position: Vector2) -> Dictionary:
	if completed.is_empty() or not bool(completed.arrived) or not position.is_finite() or position.distance_to(APPROACH) > 1.55:
		return {}
	var points: PackedVector2Array = completed.points.duplicate()
	points.reverse()
	if not position.is_equal_approx(points[0]):
		points.insert(0,position)
	return {"points":points,"index":1,"at":position,"distance":float(completed.distance),
		"travel_ms":int(completed.travel_ms),"via":int(completed.via),"arrived":false,"blocked":false}

## Walk sequentially through terrain and collision, never skip a blocked waypoint.
## Mutates an authority-owned plan. `blocked` allows caller to replan or cancel.
static func advance(job: Dictionary, delta: float, surface: float = Map.TIDE_FULL, obstacles: Array = []) -> void:
	if job.is_empty() or bool(job.arrived) or not is_finite(delta) or delta <= 0.0 or not is_finite(surface):
		return
	var at: Vector2 = job.at
	var path: PackedVector2Array = job.points
	var step := int(job.index)
	var budget := minf(MAX_FRAME,delta) * SPEED * Map.walk_speed(at,surface)
	job.blocked = false
	while budget > 0.00001 and step < path.size():
		var target := path[step]
		if at.distance_squared_to(target) <= 0.000002:
			step += 1
			continue
		var want := at.move_toward(target,budget)
		var next := Map.walk(at,want,surface,obstacles)
		if next.distance_to(want) > POSITION_EPS:
			job.blocked = true
			at = next
			break
		var used := at.distance_to(next)
		if used <= 0.00001:
			job.blocked = true
			break
		at = next
		budget -= used
		if at.distance_squared_to(target) <= 0.000002:
			step += 1
	job.at = at
	job.index = step
	job.arrived = step >= path.size()
