extends RefCounted
## Pure, local island weather and spicy-food demand. The host supplies elapsed
## play seconds; there are no wall-clock, Internet, or random weather inputs.
const CALM := 0
const HEAT := 1
const BREEZE := 2
const WEATHER_NAMES := ["Тихая погода", "Жара", "Морской бриз"]
const NAMES_WEATHER := WEATHER_NAMES
const MAX_RANK := 10
const HEAT_PERCENT := 25
const FOOD_PERCENT_PER_RANK := 4
const MAX_ARRIVAL_BONUS_PERCENT := HEAT_PERCENT + MAX_RANK * FOOD_PERCENT_PER_RANK
const OPENING_SECONDS := 75.0
const PHASE_SECONDS := [64.0, 42.0, 63.0, 43.0]
const PHASES := [HEAT, CALM, BREEZE, CALM]
const CYCLE_SECONDS := 212.0
const STALL_AT := Vector2(6.2, 2.0)
const NAMES := [
	"Без фастфуда", "Перечный киоск", "Острые тосты", "Чили-фри",
	"Шаурма «Прибой»", "Острый берег", "Бургер «Горячий песок»",
	"Кухня трёх перцев", "Перечная набережная", "Огненный дворик", "Перечный терминал"
]
const PRICES := [4, 9, 15, 24, 36, 51, 71, 96, 127, 163]

static func initial() -> int:
	return 0

static func normalize_level(value: Variant) -> int:
	if value is int:
		return clampi(value, 0, MAX_RANK)
	if value is float and is_finite(value):
		return int(clampf(value, 0.0, float(MAX_RANK)))
	return 0

static func normalize_weather(value: Variant) -> int:
	if value is int:
		return value if value >= CALM and value <= BREEZE else CALM
	if value is float and is_finite(value) and value >= float(CALM) and value <= float(BREEZE) and floorf(value) == value:
		return int(value)
	return CALM

static func weather_id(elapsed_seconds: float) -> int:
	if not is_finite(elapsed_seconds) or elapsed_seconds < OPENING_SECONDS:
		return CALM
	var offset := fposmod(elapsed_seconds - OPENING_SECONDS, CYCLE_SECONDS)
	for i in PHASE_SECONDS.size():
		if offset < PHASE_SECONDS[i]:
			return PHASES[i]
		offset -= PHASE_SECONDS[i]
	return CALM

static func weather_remaining_seconds(elapsed_seconds: float) -> float:
	if not is_finite(elapsed_seconds):
		return OPENING_SECONDS
	if elapsed_seconds < OPENING_SECONDS:
		return OPENING_SECONDS - maxf(elapsed_seconds, 0.0)
	var offset := fposmod(elapsed_seconds - OPENING_SECONDS, CYCLE_SECONDS)
	for phase: float in PHASE_SECONDS:
		if offset < phase:
			return phase - offset
		offset -= phase
	return 0.0

static func weather_bonus_percent(weather: int) -> int:
	return HEAT_PERCENT if weather == HEAT else 0

static func food_bonus_percent(rank: int) -> int:
	return normalize_level(rank) * FOOD_PERCENT_PER_RANK

static func arrival_bonus_percent(weather: int, rank: int) -> int:
	return weather_bonus_percent(weather) + food_bonus_percent(rank)

static func price(current: int) -> int:
	return PRICES[current] if current >= 0 and current < MAX_RANK else -1

static func required_beach(current: int) -> int:
	return maxi(1, current) if current >= 0 and current < MAX_RANK else -1

static func can_upgrade(tourism: Dictionary, rank: int) -> bool:
	var requirement := required_beach(rank)
	return requirement >= 1 and normalize_level(tourism.get("beach", 0)) >= requirement
