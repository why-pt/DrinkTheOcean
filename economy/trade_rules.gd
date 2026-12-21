extends RefCounted

const SUBUNITS_PER_TOKEN := 10000
const PRICE_PER_ML := 20
const START_COVE_ML := 120000
const COCONUT_ML := 500
const BUCKET_ML := 3000
# Equipment and shared infrastructure both start at stored index 0.
const TOOL_NAMES := [
	"Кокос", "Ведро", "Канистра", "Походный бак", "Затыкнутый сапог",
	"Самовар на лямке", "Бочка на колёсах", "Бак из маршрутки",
	"Рюкзак-цистерна", "Карманный водовоз",
]
const TOOL_CAPACITIES_ML := [COCONUT_ML, BUCKET_ML, 8000, 18000, 32000, 48000, 72000, 100000, 140000, 200000]
const TOOL_PRICES := [16, 32, 72, 108, 148, 196, 250, 320, 400]
# Indexed by current tier; used for the next upgrade.
const TOOL_REQUIRED_TANK := [0, 0, 1, 2, 3, 4, 5, 6, 7]
const TOOL_REFILL_TIER := 2
const TANK_CAPACITIES_ML := [12000, 24000, 48000, 96000, 192000, 256000, 384000, 512000, 768000, 1024000]
const TILL_CAPACITIES := [24, 64, 128, 256, 512, 768, 1024, 1536, 2048, 3072]
const TILL_PRICES := [12, 36, 84, 168, 204, 256, 320, 400, 480]
const INTRO_GRANT_UNITS := 80000
const INTRO_ROSTER := [0, 8, 1, 2]
const BUYER_VOLUMES_ML := [500, 1000, 2000, 3000, 4000, 1500, 750, 2500, 500, 5000]

static func buyer_index(order_id: int, intro: bool) -> int:
	if intro and order_id < INTRO_ROSTER.size():
		return INTRO_ROSTER[maxi(0, order_id)]
	return posmod(order_id - (INTRO_ROSTER.size() if intro else 0), BUYER_VOLUMES_ML.size())
