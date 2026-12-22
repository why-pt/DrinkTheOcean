extends RefCounted
## Pure local astronomical clock; coordinates are simulated milliseconds since
## midnight, independent of how fast a real-time world advances.
const DAY_MS := 86_400_000
const START_MS := 28_800_000 # 08:00
const HOUR_MS := 3_600_000
const DEFAULT_REAL_SECONDS := 1440.0 # 24 minutes
const MIN_REAL_SECONDS := 360.0
const MAX_REAL_SECONDS := 7200.0
const SETTING := "island/day_length_seconds"

static func valid_ms(value: Variant) -> bool:
	return value is int and value >= 0 and value < DAY_MS

static func initial_ms(value: Variant) -> int:
	return int(value) if valid_ms(value) else START_MS

static func seconds_configured() -> float:
	var seconds: Variant = ProjectSettings.get_setting(SETTING,DEFAULT_REAL_SECONDS)
	if not (seconds is float or seconds is int) or not is_finite(float(seconds)):
		return DEFAULT_REAL_SECONDS
	return clampf(float(seconds),MIN_REAL_SECONDS,MAX_REAL_SECONDS)

static func wrap_ms(ms: float) -> float:
	return fposmod(ms,float(DAY_MS))

## Shortest signed distance, continuous across midnight.
static func offset(a: float,b: float) -> float:
	return wrap_ms(b-a+DAY_MS*0.5)-DAY_MS*0.5

static func sun_direction(ms: float) -> Vector3:
	# Positive X sunrise, negative X sunset. The raised northward semicircle
	# peaks at 64° and continues below the island through the night.
	var theta:=TAU*(wrap_ms(ms)/float(DAY_MS)-0.25)
	var high:=sin(theta)
	return Vector3(cos(theta),high*sin(deg_to_rad(64.0)),-high*cos(deg_to_rad(64.0)))
