extends RefCounted

## Stall ID 0 is visible level 1 and comes free. Ads/filters use ID 0 as
## off/default, so their ten upgrades are the paid identifiers 1 through 10.
## All price/requirement arrays are indexed by the CURRENT level before purchase.
const STALL_NAMES := [
	"Пляжная лавка", "Торговый навес", "Береговой рынок", "Лавка купца",
	"Водный павильон", "Пункт розлива", "Цех воды", "Гавань воды",
	"Терминал", "Океанская станция",
]
const STALL_PRICES := [20, 75, 150, 260, 420, 650, 950, 1380, 1950]
const MAX_STALL_LEVEL := 9

const AD_NAMES := [
	"Без рекламы", "Вывеска у причала", "Листовки на острове", "Флаги на тропах",
	"Курьер с афишами", "Объявление на маяке", "Дежурный зазывала",
	"Островное радио", "Гаванная ярмарка", "Реклама архипелага", "Океанская кампания",
]
const AD_PRICES := [10, 30, 70, 120, 190, 290, 430, 620, 890, 1250]
const AD_REQUIRED_STALL := [1, 1, 2, 3, 4, 5, 6, 7, 8, 9]
const AD_ARRIVAL_PERCENT := [100, 125, 155, 190, 218, 248, 281, 316, 350, 386, 420]
const MAX_AD_LEVEL := 10
const MAX_AD_ARRIVAL_PERCENT := 420

const FILTER_NAMES := [
	"Без фильтра", "Сетчатая вставка", "Двойная сетка", "Кварцевый картридж",
	"Циклонный сепаратор", "Керамический блок", "Промывной каскад",
	"Спиральный модуль", "Фильтровальная станция", "Морская мембрана", "Океанский каскад",
]
const FILTER_PRICES := [12, 32, 55, 90, 135, 205, 310, 460, 680, 990]
const FILTER_REQUIRED_STALL := [0, 0, 2, 3, 4, 5, 6, 7, 8, 9]
const FILTER_FLOW_BONUS_ML := [0, 390, 780, 1140, 1460, 1770, 2070, 2340, 2570, 2780, 2970]
const MAX_FILTER_LEVEL := 10

const ROUTE_NAMES := ["Прямой", "Береговой"]
const ROUTES := [
	[Vector2(-2.5,-1), Vector2(-2.2,0.2), Vector2(-0.1,0.4), Vector2(1.6,0.35), Vector2(2.5,-1)],
	[Vector2(-2.5,-1), Vector2(-2.6,-2.8), Vector2(-0.4,-3.3), Vector2(1.55,-3.25), Vector2(2.5,-1)]
]
const PIPE_PRICES := [[4, 5, 5, 6], [3, 4, 4, 5]]

static func initial() -> Dictionary:
	return {"stall": 0, "ad": 0, "route": -1, "built": 0, "filter": 0, "pressure": 100}

static func max_ad_arrival_percent() -> int:
	return MAX_AD_ARRIVAL_PERCENT

static func ad_arrival_percent(level: int) -> int:
	return int(AD_ARRIVAL_PERCENT[clampi(level, 0, MAX_AD_LEVEL)])

static func pipe_rate_ml_per_second(route: int, tier: int, pressure: int) -> int:
	# At zero pressure Session already stops the pipe entirely. For all original
	# active pairs (tier 0–2, pressure 1–100) preserve the exact old floor.
	if not valid_route(route) or pressure <= 0 or tier < 0 or tier > MAX_FILTER_LEVEL:
		return 0
	var rated := (850 if route == 0 else 620) + int(FILTER_FLOW_BONUS_ML[tier])
	return maxi(100, floori(rated * (0.32 + float(mini(pressure, 100)) * 0.0068)))

static func pipe_wear_per_sale(route: int, tier: int, volume_ml: int) -> int:
	if not valid_route(route) or tier < 0 or tier > MAX_FILTER_LEVEL or volume_ml <= 0:
		return 0
	return maxi(1, ceili(float(volume_ml) / 1000.0) + route - tier)

static func valid_route(route: int) -> bool:
	return route >= 0 and route < ROUTES.size()

static func route_length(route: int) -> int:
	return PIPE_PRICES[route].size() if valid_route(route) else 0

static func route_complete(route: int, built: int) -> bool:
	return valid_route(route) and built == route_length(route)

static func next_segment_price(route: int, built: int) -> int:
	return int(PIPE_PRICES[route][built]) if valid_route(route) and built >= 0 and built < route_length(route) else -1

static func route_total_price(route: int) -> int:
	if not valid_route(route):
		return 0
	var sum := 0
	for price: int in PIPE_PRICES[route]:
		sum += price
	return sum
