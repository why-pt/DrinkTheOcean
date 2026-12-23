extends RefCounted
## Pure simulation. Only Session's host physics can call advance() or debit the tank.
const WIRE := "_tank_raid_v1"
const SAVE := "ufo_nights_v1"
const HOUR := 3600000
const START_AT := 22 * HOUR + HOUR / 2
const DAWN := 6 * HOUR
const CODES := [&"idle", &"approach", &"land", &"drain", &"leave"]
const SPANS := [0.0, 4.0, 2.0, 8.0, 3.0]
const MAX_NIGHT := 1500000000
var night_index := 0
var last_attempt := -1
var id := 0
var phase: StringName = &"idle"
var age := 0.0
var total_ml := 0
var budget_ml := 0
var completed_pulses := 0
var revision := 0
var _phase_code := 0

func active() -> bool:
	return _phase_code != 0

static func night(ms: int) -> bool:
	return ms >= 21 * HOUR or ms < 5 * HOUR

static func valid_calendar(v: Variant) -> bool:
	return (v is Array and v.size() == 2 and v[0] is int and v[1] is int
		and v[0] >= 0 and v[0] <= MAX_NIGHT and v[1] >= -1 and v[1] <= v[0])

func restore(v: Variant) -> void:
	night_index = int(v[0]) if valid_calendar(v) else 0
	last_attempt = int(v[1]) if valid_calendar(v) else -1
	id = 0
	total_ml = 0
	budget_ml = 0
	completed_pulses = 0
	revision = 0
	_set_phase(0)

func calendar() -> Array:
	return [night_index, last_attempt] if night_index > 0 or last_attempt >= 0 else []

func progress() -> float:
	return clampf(age / float(SPANS[_phase_code]), 0.0, 1.0) if active() else 0.0

func _set_phase(code: int) -> void:
	_phase_code = code
	phase = CODES[code]
	age = 0.0

func advance(before_ms: int, now_ms: int, dt: float, seed_value: int, served: int, tank: int, reserve: int) -> int:
	if not is_finite(dt) or dt <= 0.0:
		return 0
	if before_ms < DAWN and now_ms >= DAWN:
		night_index = mini(night_index + 1, MAX_NIGHT)
		revision += 1
	# A restored game resumes ordinary island life, not an already-settled attack.
	if not night(now_ms):
		if active():
			_set_phase(0)
			revision += 1
		return 0
	if not active():
		if before_ms < START_AT and now_ms >= START_AT and night_index != last_attempt:
			last_attempt = night_index
			revision += 1
			if posmod(seed_value, 3) == night_index % 3 and served >= 3 and tank >= 2000:
				budget_ml = mini(mini(floori(tank / 8.0), 1500), maxi(0, tank - maxi(1000, reserve)))
				if budget_ml > 0:
					id = night_index + 1
					total_ml = 0
					completed_pulses = 0
					_set_phase(1)
		return 0
	age += dt
	var debit := 0
	if _phase_code == 3:
		var pulses := clampi(floori((age + 0.00005) / 2.0), 0, 4)
		if pulses > completed_pulses:
			# Missed volume (e.g. player made a sale) is not retried on later pulses.
			var requested := floori(budget_ml * pulses / 4.0) - floori(budget_ml * completed_pulses / 4.0)
			debit = mini(requested, maxi(0, tank - maxi(1000, reserve)))
			total_ml += debit
			completed_pulses = pulses
			revision += 1
	if age + 0.00005 >= float(SPANS[_phase_code]):
		_set_phase(0 if _phase_code == 4 else _phase_code + 1)
		revision += 1
	return debit

func wire() -> Array:
	# Bounded fixed-size optional extension on the *existing* reliable world snapshot.
	return [id, _phase_code, roundi(age * 1000.0), total_ml, revision]

func accept_wire(v: Variant) -> void:
	if not v is Array or v.size() != 5:
		return
	for field in v:
		if not field is int: return
	if v[0] < 0 or v[0] > MAX_NIGHT + 1 or v[1] < 0 or v[1] > 4 or v[2] < 0 or v[2] > 8001 or v[3] < 0 or v[3] > 1500 or v[4] < revision:
		return
	id = v[0]
	_phase_code = v[1]
	phase = CODES[_phase_code]
	age = float(v[2]) / 1000.0
	total_ml = v[3]
	revision = v[4]

func advance_visual(dt: float) -> void:
	if active():
		age = minf(float(SPANS[_phase_code]), age + dt)
