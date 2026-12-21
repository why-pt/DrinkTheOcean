extends RefCounted
## Pure, local sea-facade choreography; no actor creation, physics, RNG replication or mechanics.
## configure(height_at, sea_top), add_school(anchor, count, seed), add_ray(anchor, seed),
## set_water_height(sea_top), advance(delta), sample(index).
## height_at receives a world X/Z Vector2 and returns terrain Y; sea_top is the actual top of
## the opaque surface. Output Y uses +4mm and all biological flex stays in the X/Z plane.

class Swimmer extends RefCounted:
	var center := Vector2.ZERO
	var at := Vector2.ZERO
	var heading := Vector2.RIGHT
	var phase := 0.0
	var wave := 0.0
	var trail_slot := 0
	var ray := false
	var radius := 0.12
	var depth := 0.10
	var pace := 0.72
	var shown := 0.0
	var initialized := false

const SEAKIND_CLEARANCE := 0.035
const SURFACE_LIFT := 0.0040
const PERIMETER := [
	Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN,
	Vector2(0.707107, 0.707107), Vector2(0.707107, -0.707107),
	Vector2(-0.707107, 0.707107), Vector2(-0.707107, -0.707107)
]
var _height_at: Callable
var _water_y := -0.245
var _clock := 0.0
var _swimmers: Array[Swimmer] = []

func configure(height_at: Callable, surface_y: float) -> void:
	_height_at = height_at
	_water_y = surface_y

## Shared school loop, with staggered trailing lanes and slight speed/cadence variation.
## Returns first index, with at most eight consecutive fish in that reservation.
func add_school(anchor: Vector2, count: int, seed: int) -> int:
	var first := _swimmers.size()
	var source := RandomNumberGenerator.new()
	source.seed = seed
	for i in clampi(count, 0, 8):
		var animal := Swimmer.new()
		animal.center = anchor
		animal.trail_slot = i
		animal.phase = source.randf_range(-0.15, 0.15)
		animal.wave = source.randf_range(0.0, TAU)
		animal.pace = source.randf_range(0.56, 0.80)
		animal.radius = 0.14
		animal.depth = 0.115
		_swimmers.append(animal)
	return first

## A lone, differently paced ray. Favor deeper water than the little shoal.
func add_ray(anchor: Vector2, seed: int) -> int:
	var id := _swimmers.size()
	var source := RandomNumberGenerator.new()
	source.seed = seed
	var animal := Swimmer.new()
	animal.center = anchor
	animal.phase = source.randf_range(0.0, TAU)
	animal.wave = source.randf_range(0.0, TAU)
	animal.ray = true
	animal.pace = 0.46
	animal.radius = 0.69
	animal.depth = 0.22
	_swimmers.append(animal)
	return id

func set_water_height(surface_y: float) -> void:
	if not is_finite(surface_y) or is_equal_approx(surface_y, _water_y):
		return
	_water_y = surface_y
	# Immediately suppress any abruptly exposed creature before rendering.
	for animal in _swimmers:
		if animal.initialized and _clearance(animal.at, animal.radius) < SEAKIND_CLEARANCE:
			animal.initialized = false
			animal.shown = 0.0

func advance(delta: float) -> void:
	if not _height_at.is_valid():
		return
	var dt := clampf(delta, 0.0, 0.075)
	if is_zero_approx(dt):
		return
	_clock = fposmod(_clock + dt, TAU * 2400.0)
	for animal in _swimmers:
		_advance_swimmer(animal, dt)

## position is canonical plane anchor. For fish whose +X is forward, use yaw_x;
## for ray (−Z forward), use yaw_neg_z. opacity includes actual water cover.
func sample(index: int) -> Dictionary:
	if index < 0 or index >= _swimmers.size():
		return {"visible": false}
	var a := _swimmers[index]
	var direction := a.heading
	var cover := smoothstep(SEAKIND_CLEARANCE, a.depth + 0.05, _clearance(a.at, a.radius)) if a.initialized else 0.0
	return {
		"visible": a.initialized and cover * a.shown > 0.014,
		"position": Vector3(a.at.x, _water_y + SURFACE_LIFT + 0.00016 * float(index % 8), a.at.y),
		"yaw_x": -direction.angle(),
		"yaw_neg_z": atan2(-direction.x, -direction.y),
		"direction": direction,
		"opacity": cover * a.shown,
		"phase": a.wave,
		"speed": a.pace
	}

func _advance_swimmer(a: Swimmer, dt: float) -> void:
	var desired := _route(a)
	if not a.initialized:
		var seed_point := _find_water(desired, a.depth, a.radius)
		if not seed_point.is_finite():
			return
		a.at = seed_point
		a.initialized = true
		a.shown = 0.0
		a.heading = (desired - a.at).normalized() if a.at.distance_to(desired) > 0.08 else Vector2.RIGHT

	var gap := _clearance(a.at, a.radius)
	if gap < SEAKIND_CLEARANCE:
		a.initialized = false
		a.shown = 0.0
		return

	var toward := desired - a.at
	var direct := toward.normalized() if toward.length_squared() > 0.015 else a.heading
	var look_ahead := 0.36 if a.ray else 0.24
	var ahead := _clearance(a.at + direct * look_ahead, a.radius)
	if minf(gap, ahead) < a.depth + 0.11:
		var downhill := _seaward_at(a.at)
		if not downhill.is_zero_approx():
			# Along-contour arc first; add an increasing seaward component in shallow water.
			var tangent := Vector2(-downhill.y, downhill.x)
			if tangent.dot(a.heading) < 0.0:
				tangent = -tangent
			var turn := 1.0 - smoothstep(SEAKIND_CLEARANCE, a.depth + 0.12, minf(gap, ahead))
			var escape := (tangent * (0.90 - turn * 0.30) + downhill * (0.23 + turn * 0.70)).normalized()
			direct = direct.lerp(escape, turn).normalized()
	var max_turn := (1.3 if a.ray else 2.8) * dt
	var angle := rotate_toward(a.heading.angle(), direct.angle(), max_turn)
	var next_direction := Vector2.from_angle(angle)
	var next_at := a.at + next_direction * (a.pace * dt)
	if _clearance(next_at, a.radius) < SEAKIND_CLEARANCE:
		var downhill := _seaward_at(a.at)
		var fallback := downhill if not downhill.is_zero_approx() else -a.heading
		var candidate := a.at + fallback * a.pace * dt * 0.55
		if _clearance(candidate, a.radius) >= SEAKIND_CLEARANCE:
			next_at = candidate
		else:
			next_at = a.at
	a.at = next_at
	a.heading = next_direction
	a.wave = fposmod(a.wave + dt * (2.65 if a.ray else 8.6), TAU)
	a.shown = move_toward(a.shown, 1.0, dt * 2.0)

func _route(a: Swimmer) -> Vector2:
	var phase := _clock * (0.31 if a.ray else 0.48) + a.phase
	if a.ray:
		return a.center + Vector2(0.95 * sin(phase), 0.62 * cos(phase + 0.2))
	phase -= 0.14 * float(a.trail_slot)
	var lane := float(a.trail_slot % 3 - 1)
	return a.center + Vector2(1.33 * sin(phase) + lane * 0.15, 0.52 * cos(phase) + lane * 0.21)

func _find_water(at: Vector2, wanted: float, body: float) -> Vector2:
	if _clearance(at, body) >= wanted:
		return at
	# Fast direct slope search, then deterministic rings for flats/tiny coves.
	var downhill := _seaward_at(at)
	if not downhill.is_zero_approx():
		for k in 14:
			var candidate := at + downhill * (0.30 + float(k) * 0.30)
			if _clearance(candidate, body) >= wanted:
				return candidate
	for k in 9:
		var distance := 0.42 + k * 0.49
		for i in 12:
			var candidate := at + Vector2.from_angle(TAU * float(i) / 12.0) * distance
			if _clearance(candidate, body) >= wanted:
				return candidate
	return Vector2.INF

func _seaward_at(at: Vector2) -> Vector2:
	var step := 0.20
	var dx := _floor(at - Vector2(step, 0.0)) - _floor(at + Vector2(step, 0.0))
	var dy := _floor(at - Vector2(0.0, step)) - _floor(at + Vector2(0.0, step))
	return Vector2(dx, dy).normalized() if absf(dx) + absf(dy) > 0.0001 else Vector2.ZERO

func _clearance(at: Vector2, radius: float) -> float:
	var habitat := _floor(at)
	for axis: Vector2 in PERIMETER:
		habitat = maxf(habitat, _floor(at + axis * radius))
	return _water_y - habitat

func _floor(at: Vector2) -> float:
	if not _height_at.is_valid():
		return INF
	var y: Variant = _height_at.call(at)
	return float(y) if (y is float or y is int) and is_finite(float(y)) else INF
