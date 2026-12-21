extends RefCounted
## Visual waypoints in island-local X/Z; the caller samples the actual ground.
## East and inland meet outside the checkout lane, without cutting through its props.

static func entrance(ticket: int, short_approach := false) -> PackedVector2Array:
	if short_approach:
		return PackedVector2Array([Vector2(5.62 + float(posmod(ticket, 2)) * 0.24, 1.83), Vector2(5.73, 0.22), Vector2(5.57, -1.04)])
	if posmod(ticket, 2) == 0:
		return PackedVector2Array([
			Vector2(10.24, 3.38), Vector2(7.85, 4.47), Vector2(6.6, 3.9),
			Vector2(5.56, 2.45), Vector2(5.70, 0.26), Vector2(5.57, -1.04),
		])
	return PackedVector2Array([
		Vector2(1.92, 5.85), Vector2(2.30, 4.1), Vector2(3.43, 4.47),
		Vector2(5.04, 4.46), Vector2(5.61, 2.61), Vector2(5.70, 0.26),
		Vector2(5.57, -1.04),
	])

# Visitors from the ferry use the existing dry pier deck. From the landing
# they enter the queue from its usual east end, not through the service desk.
static func harbor_entrance() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(3.88,-6.18), Vector2(3.89,-4.55), Vector2(3.93,-3.22),
		Vector2(4.03,-2.62), Vector2(4.87,-2.45), Vector2(5.63,-1.62),
		Vector2(5.57,-1.04)
	])

static func departure() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(4.01, 0.21), Vector2(3.41, 1.03), Vector2(2.27, 1.55),
		Vector2(1.48, 2.70), Vector2(2.30, 4.10), Vector2(1.92, 5.85),
		Vector2(0.65, 7.60),
	])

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
