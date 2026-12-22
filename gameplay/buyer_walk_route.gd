extends RefCounted
## Visual waypoints in island-local X/Z; the caller samples the actual ground.
## East and inland meet outside the checkout lane, without cutting through its props.

const TradeBase = preload("res://gameplay/trade_base_layout.gd")
const SPEED := 1.65
const DOCK_TRAVEL_MS := 10900.0
# Only an actual ferry manifest creates people on the gangway. Ordinary
# port-enabled shoppers join from the public East Cove lookout, already ashore.
# The walk to the unchanged FIFO still fits the existing 10.9s host gate.
const PROMENADE_LEG: Array[Vector2] = [Vector2(15.80,5.92),Vector2(14.95,4.0),
	Vector2(13.55,3.34),Vector2(12.54,3.03),Vector2(10.24,3.38),Vector2(7.85,4.47),
	Vector2(4.55,4.81),Vector2(3.43,4.47),Vector2(2.5,4.69),TradeBase.APPROACH]

static func entrance(ticket: int, short_approach := false) -> PackedVector2Array:
	var east := posmod(ticket,2)==0
	if short_approach:
		return PackedVector2Array([Vector2(2.5,4.69) if east else Vector2(2.3,5.85),TradeBase.APPROACH])
	if east:
		return PackedVector2Array([Vector2(10.24,3.38),Vector2(7.85,4.47),Vector2(4.55,4.81),
			Vector2(3.43,4.47),Vector2(2.5,4.69),TradeBase.APPROACH])
	return PackedVector2Array([Vector2(.65,7.6),Vector2(1.92,5.85),TradeBase.APPROACH])

static func harbor_entrance() -> PackedVector2Array:
	return PackedVector2Array(PROMENADE_LEG)

static func departure() -> PackedVector2Array:
	return PackedVector2Array([Vector2(1.31,5.05),Vector2(1.67,6.10),Vector2(1.40,7.10),Vector2(.65,7.6)])

static func to_local(route: PackedVector2Array, origin: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for point in route:
		points.append(point - origin)
	return points

## Maintains remaining movement through corners even after a slow frame.
static func step(point: Vector2, route: PackedVector2Array, index: int, budget: float) -> Dictionary:
	while index < route.size():
		var length := point.distance_to(route[index])
		if length > budget:
			point = point.move_toward(route[index], budget)
			break
		point = route[index]
		budget -= length
		index += 1
	return {"point": point, "index": index, "remaining": budget}
