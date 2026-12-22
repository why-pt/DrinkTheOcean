extends RefCounted
## Physical anchor agreement for retail mode, independent of Classic.
const REGISTER := Vector2(-.85,4.60)
# XZ metres: arrivals to the east, production to the west, housing to the north.
const TANK := Vector2(-6.80,1.55)
const TANK_FRONT := Vector2(-6.29,1.61)
const WORKSHOP := Vector2(-9.00,-2.20)
const START_BOARD := Vector2(-2.44,-2.36)
const SPAWNS: Array[Vector2] = [Vector2(-3.95,-.35),Vector2(-3.33,-.35)]
const LAPTOP := WORKSHOP + Vector2(1.02,-.20)
const PROMO_BOARD := WORKSHOP + Vector2(-1.14,.89)
const CHECKOUT_FRAME := REGISTER + Vector2(.45,-.30)
const WORKSHOP_FRAME := WORKSHOP + Vector2(0,.75)
const LEGACY_REGISTER := Vector2(2.5,-1)
const WORKSHOP_SHIFT := WORKSHOP-Vector2(0,2)
const QUEUE_HEAD := REGISTER + Vector2(1.71,.18)
const QUEUE_STEP := Vector2(-.20,.95)
const QUEUE_FACING := -1.93
const APPROACH := Vector2(1.28,5.43)
# Separate waiting yard on the west shoulder. This is not a second FIFO.
const HOLDING_POINTS: Array[Vector2] = [Vector2(-.34,5.91),Vector2(-1.48,5.98),
	Vector2(-2.63,6.04),Vector2(-.48,7.57),Vector2(-1.65,7.63),Vector2(-2.84,7.66),Vector2(-1.55,9.00)]
const LOOKOUT_BENCH := Vector2(-11.95,-1.62)
const AT_SPLIT := Vector2(1.10,3.60)
# Sand ribbons stop on the dry lip. Fresh and depleted seas use the same lip
# and a moving, independently calculated wet edge; this is not a magic tap.
const START_TO_SHORE: Array[Vector2] = [Vector2(-3.64,-.35),Vector2(-3.64,-1.34),
	Vector2(-3.64,-2.0),Vector2(-3.64,-3.27),Vector2(-3.64,-3.54)]
const WATER_TO_TANK: Array[Vector2] = [Vector2(-3.64,-3.27),Vector2(-3.65,-2.0),
	Vector2(-4.34,-.88),Vector2(-5.68,.04),Vector2(-6.15,.85),TANK_FRONT]
const WATER_TO_MARKET: Array[Vector2] = [TANK_FRONT,Vector2(-6.26,3.48),
	Vector2(-5.53,4.31),Vector2(-3.72,4.99),Vector2(-2.31,5.17),Vector2(-1.37,5.05)]
const TANK_TO_WORKSHOP: Array[Vector2] = [TANK_FRONT,Vector2(-5.95,.36),Vector2(-6.25,-1.30),
	Vector2(-7.20,-2.76),Vector2(-8.14,-3.20),WORKSHOP+Vector2(0,-.72)]
const WORKSHOP_TO_BEACON: Array[Vector2] = [WORKSHOP+Vector2(0,-.72),
	Vector2(-10.56,-3.26),Vector2(-11.49,-2.87),Vector2(-11.96,-2.42)]
const ARRIVAL_TO_JUNCTION: Array[Vector2] = [Vector2(3.92,-3.08),Vector2(3.83,-2.62),
	Vector2(3.02,-1.82),Vector2(2.07,-1.20),Vector2(1.65,-.42),Vector2(1.63,.65),
	Vector2(1.83,1.94),Vector2(2.14,3.60),Vector2(2.30,4.10)]
const PUBLIC_MARKET_SPUR: Array[Vector2] = [Vector2(2.30,4.10),Vector2(2.25,4.87),APPROACH]
const INLAND_SPUR: Array[Vector2] = [Vector2(2.30,4.10),Vector2(1.92,5.85),
	Vector2(.65,7.6),Vector2(-.15,9.18),Vector2(-.03,9.75)]
const COVE_SPUR: Array[Vector2] = [Vector2(2.30,4.10),Vector2(4.55,4.81),
	Vector2(7.85,4.47),Vector2(10.24,3.38),Vector2(12.54,3.03)]
const PIPE_STRAIGHT: Array[Vector2] = [TANK,Vector2(-5.65,2.52),
	Vector2(-3.55,3.38),Vector2(-2.16,3.64),REGISTER]
const PIPE_SHORE: Array[Vector2] = [TANK,Vector2(-6.13,-.04),
	Vector2(-4.42,-.49),Vector2(-2.34,1.14),REGISTER]

static func queue_slot(index: int) -> Vector2:
	return QUEUE_HEAD+QUEUE_STEP*index

static func in_start_base(at: Vector2) -> bool:
	# The first-bucket hint belongs in the work yard, not the distant village.
	return Rect2(-11.5,-4.0,13.8,10.2).has_point(at) or at.distance_squared_to(REGISTER)<10.24
