extends SceneTree
# godot --headless --path . --script res://tests/buyer_gait.gd
const Tourist = preload("res://gameplay/trade_tourist.gd")
const Gait = preload("res://gameplay/buyer_gait.gd")
const Island = preload("res://gameplay/trade_island.gd")
const Map = preload("res://gameplay/open_map.gd")
const DT := 1.0 / 60.0

var failures: PackedStringArray = []
var min_sole := INF
var max_support := -INF
var max_swing := -INF
var max_slope_clip := 0.0
var max_plant_slip := 0.0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for style in Tourist.STYLE_COUNT:
		_check_model(style)
	_check_drivers()
	if failures.is_empty():
		print("PASS: all 10 original buyer GLBs, opposite leg/arm poses, distance-based cycle, settled feet, queue/offer/departure/resident locomotion")
		print("Flat actual sole min=%.4f, max supporting sole=%.4f, max swing=%.4f, slope clip=%.4f, stance-center slip=%.4f" % [
			min_sole, max_support, max_swing, max_slope_clip, max_plant_slip])
	else:
		for message in failures:
			printerr(message)
	quit(0 if failures.is_empty() else 1)

func _check_model(style: int) -> void:
	var model := Tourist.make(style)
	model.scale = Vector3.ONE * 0.8
	root.add_child(model)
	var flat := func(_at: Vector2) -> float: return 0.0
	Gait.update(model, Vector2.ZERO, DT, flat)
	var rig := model.get_meta(Gait.META, null) as Gait.Rig
	if rig == null:
		failures.append("Could not bind original style %d" % style)
		model.queue_free()
		return
	var arm_rest := rig.arm_rest[0].basis
	var prop := rig.arms[1].get_node("Prop") as Node3D
	var prop_rest := prop.transform
	var samples: Array[PackedVector3Array] = []
	for limb in rig.legs:
		samples.append(_sole_vertices(limb as MeshInstance3D))
	var max_gap := 0.0
	var arm_animated := false
	var minimum := INF
	var supported := -INF
	var swung := -INF
	var planted := [Vector2.ZERO, Vector2.ZERO]
	var was_planted := [false, false]
	for tick in 78:
		var step := Vector2(0, 1.65 * DT)
		model.position.z += step.y
		Gait.update(model, step, DT, flat)
		max_gap = maxf(max_gap, absf(rig.legs[0].rotation.x - rig.legs[1].rotation.x))
		arm_animated = arm_animated or not arm_rest.is_equal_approx(rig.arms[0].basis)
		for foot in 2:
			var phase := fposmod(rig.phase + 0.5 * float(foot), 1.0)
			var ground := INF
			for vertex in samples[foot]:
				ground = minf(ground, (rig.legs[foot].global_transform * vertex).y)
			minimum = minf(minimum, ground)
			if phase < Gait.STANCE:
				supported = maxf(supported, ground)
				var sole_center := rig.legs[foot].global_transform * Vector3(0, Gait.SOLE_Y, Gait.MID_Z)
				if was_planted[foot]:
					max_plant_slip = maxf(max_plant_slip, planted[foot].distance_to(Vector2(sole_center.x, sole_center.z)))
				planted[foot] = Vector2(sole_center.x, sole_center.z)
				was_planted[foot] = rig.weight >= 0.999
			else:
				swung = maxf(swung, ground)
				was_planted[foot] = false
	_check(max_gap > 0.55 and arm_animated and prop_rest.is_equal_approx(prop.transform),
		"Style %d: legs or arms do not articulate with prop attached (swing %.3f)" % [style, max_gap])
	_check(minimum >= -0.015 and supported < 0.032 and swung > 0.035,
		"Style %d: sole contact or swing outside bounds (min %.4f, support %.4f, swing %.4f)" % [style, minimum, supported, swung])
	min_sole = minf(min_sole, minimum)
	max_support = maxf(max_support, supported)
	max_swing = maxf(max_swing, swung)
	var phase_before_pause := rig.phase
	for tick in 30:
		Gait.update(model, Vector2.ZERO, DT, flat)
	_check(is_equal_approx(rig.phase, phase_before_pause) and is_zero_approx(rig.weight)
		and is_zero_approx(rig.legs[0].rotation.x) and is_zero_approx(rig.legs[1].rotation.x),
		"Style %d: feet did not settle on pause" % style)
	var same_stride := Vector2(0.0, 0.15)
	Gait.update(model, same_stride, 0.2, flat)
	var phase_at_slow_speed := rig.phase
	rig.phase = phase_before_pause
	Gait.update(model, same_stride, 0.1, flat)
	_check(is_equal_approx(phase_at_slow_speed, rig.phase), "Style %d: phase is time- rather than distance-driven" % style)
	var slope := func(at: Vector2) -> float: return 0.10 * at.x - 0.27 * at.y
	var slope_clip := 0.0
	for tick in 76:
		var step := Vector2(0, 1.65 * DT).rotated(sin(tick * 0.10) * 0.6)
		model.position += Vector3(step.x, 0.0, step.y)
		model.position.y = slope.call(Vector2(model.position.x, model.position.z))
		model.rotation.y = atan2(step.x, step.y)
		Gait.update(model, step, DT, slope)
		for foot in 2:
			for vertex in samples[foot]:
				var world := rig.legs[foot].global_transform * vertex
				slope_clip = maxf(slope_clip, float(slope.call(Vector2(world.x, world.z))) - world.y)
	max_slope_clip = maxf(max_slope_clip, slope_clip)
	_check(slope_clip < 0.026 and max_plant_slip < 0.003, "Style %d: slope penetration or stance slip (%.4f, %.4f)" % [style, slope_clip, max_plant_slip])
	model.queue_free()

func _sole_vertices(leg: MeshInstance3D) -> PackedVector3Array:
	var points := PackedVector3Array()
	for surface in leg.mesh.get_surface_count():
		var vertices: PackedVector3Array = leg.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for vertex in vertices:
			if vertex.y < -0.48:
				points.append(vertex)
	return points

func _check_drivers() -> void:
	var island := Island.new()
	root.add_child(island)
	island.set_process(false)
	var residents := island.resident_walkers
	residents.set_process(false)
	island._update_queue(0, 2, true)
	var first: Node3D = island.waiting[0]
	island._process(DT)
	var first_rig := first.get_meta(Gait.META, null) as Gait.Rig
	_check(first_rig != null and is_zero_approx(first_rig.weight), "Standing queue buyer walks in place")
	island._update_queue(1, 2, true)
	var entering: Node3D = island.waiting[2]
	var entering_before := entering.position
	var leaving_before := first.position
	for frame in 42:
		island._process(DT)
	_check(entering.position.distance_to(entering_before) > 0.3 and _walking(entering), "Queue entry not animated")
	_check(first.position.distance_to(leaving_before) > 0.3 and _walking(first), "Queue departure not animated")

	island.set_event_guest(30, 2)
	var guest: Node3D = island.offer_guest
	guest.position.x += 0.7
	for frame in 15:
		island._process(DT)
	_check(_walking(guest), "Separate event guest approach not animated")
	island.set_event_guest(-1, 0)
	_check(island.walking_out[guest] is Dictionary, "Event guest has invalid departure path state")
	for frame in 50:
		island._process(DT)
	_check(_walking(guest), "Event guest departure not animated")

	residents.call(&"set_population", range(10), {}, 10)
	var walker: Dictionary = residents.walkers[0]
	var walker_model: Node3D = walker.model
	var previously: Vector2 = walker.here
	for frame in 170:
		residents.call(&"_process", DT)
	_check(previously.distance_to(walker.here) > 0.3 and _walking(walker_model), "Resident path not animated")
	var walker_at: Vector2 = walker.here
	_check(is_equal_approx(walker_model.position.y, Map.foot_y(walker_at)), "Resident root bobs above terrain")
	walker.pause = 1.0
	for frame in 20:
		residents.call(&"_process", DT)
	_check(not _walking(walker_model) and walker_at.is_equal_approx(walker.here), "Resident keeps moving in pause")
	island.queue_free()

func _walking(model: Node3D) -> bool:
	var rig := model.get_meta(Gait.META, null) as Gait.Rig
	return rig != null and rig.weight > 0.1

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
