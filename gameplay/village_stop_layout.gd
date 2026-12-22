extends RefCounted
## Pure placement contract for render, deterministic scenery and movement.
const AT := Vector2(5.95, 41.02)
const YAW := PI
const CLEARANCE := 2.19
const STANDING := Vector2(5.95, 40.36)
const APPROACH: Array[Vector2] = [Vector2(5.95, 38.35), Vector2(5.95, 39.55), STANDING]
const BENCH := Vector2(0.0, -0.49)
const BOARD := Vector2(1.66, 0.81)
const LAMP := Vector2(-1.63, 0.03)
const PLANT := Vector2(1.43, -0.63)
const POSTS: Array[Vector2] = [Vector2(-1.21,-.65), Vector2(1.21,-.65),
	Vector2(-1.21,.69), Vector2(1.21,.69)]

static func to_island(offset: Vector2) -> Vector2:
	return AT + offset.rotated(-YAW)

static func obstacles() -> Array:
	var result := []
	for p in POSTS:
		result.append({"center":to_island(p), "half":Vector2(.078,.078), "yaw":YAW, "top":2.19})
	result.append({"center":to_island(BENCH), "half":Vector2(.88,.255), "yaw":YAW, "top":.75})
	result.append({"center":to_island(BOARD), "half":Vector2(.37,.080), "yaw":YAW, "top":1.70})
	result.append({"center":to_island(LAMP), "radius":.085, "top":2.72})
	result.append({"center":to_island(PLANT), "radius":.19, "top":.44})
	result.append({"center":to_island(Vector2(-.14,.79)), "half":Vector2(.775,.047), "yaw":YAW, "bottom":1.83, "top":2.11})
	result.append({"center":AT, "half":Vector2(1.54,.95), "yaw":YAW, "bottom":2.02, "top":2.41})
	return result
