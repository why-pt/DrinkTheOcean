extends RefCounted
## Mainland village coordinates only. These carry no save identity or new rank:
## a legacy cabins purchase is still the same stage, now rendered here.
const RouteBoard = preload("res://gameplay/northland_route_board.gd")
const Stop = preload("res://gameplay/village_stop_layout.gd")
const SITES: Array[Vector2] = [Vector2(5.0,35.6), Vector2(9.5,35.0), Vector2(14.2,36.4), Vector2(10.4,41.9)]
const YAW := [3.04, 2.98, 2.66, 0.10]
const OLD_SITES: Array[Vector2] = [Vector2(8.4,8.0), Vector2(12.0,7.8), Vector2(14.1,10.3), Vector2(10.3,11.6)]
const JUNCTION := Vector2(-2.44,40.12)
const STREET: Array[Vector2] = [JUNCTION, Vector2(1.60,39.55), Vector2(4.85,38.35),
	Vector2(8.20,38.25), Vector2(10.35,38.65), Vector2(12.12,38.92),
	Vector2(14.83,39.50), Vector2(16.40,40.10)]
const TAPS := [2, 4, 6, 4]
const SIGN := Vector2(-1.85,41.3)
# From the pre-existing east-cove / dock junction to the new village turn.
const FROM_SOUTH: Array[Vector2] = [Vector2(7.85,4.47),Vector2(4.55,4.81),
	Vector2(2.62,4.23),Vector2(2.3,5.85),Vector2(.65,7.6),Vector2(-.15,9.18),
	Vector2(-2,10.8),Vector2(-4.65,12.62),Vector2(-8,14),Vector2(-8.6,19),
	Vector2(-8,25),Vector2(-7.23,30),Vector2(-6.98,34.05),JUNCTION]

static func local_point(index: int, offset: Vector2) -> Vector2:
	return SITES[index] + offset.rotated(-float(YAW[index]))

static func home_anchor(site: int, resident := 0) -> Vector2:
	# Outside both the door tread and the optional rank-10 porch posts.
	var jx := .18 * float(resident % 3 - 1)
	var jz := .16 * float(resident % 2)
	return local_point(site, Vector2(jx, -2.03-jz))

static func routes() -> Array:
	var links := [STREET]
	for i in SITES.size():
		var walk: Array[Vector2] = [STREET[int(TAPS[i])], home_anchor(i, 1)]
		links.append(walk)
	return links

static func scenery_clearance() -> Array[Vector3]:
	var circles: Array[Vector3] = []
	for i in SITES.size():
		var site := SITES[i]
		circles.append(Vector3(site.x, site.y, 2.75))
		var door := home_anchor(i, 1)
		circles.append(Vector3(door.x, door.y, .95))
	circles.append(Vector3(SIGN.x, SIGN.y, .65))
	circles.append(Vector3(Stop.AT.x, Stop.AT.y, Stop.CLEARANCE))
	circles.append(Vector3(RouteBoard.SITE.x, RouteBoard.SITE.y, 1.10))
	return circles

static func from_junction(site: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(1, int(TAPS[site]) + 1):
		out.append(STREET[i])
	return out

static func to_junction(site: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(int(TAPS[site]), -1, -1):
		out.append(STREET[i])
	return out
