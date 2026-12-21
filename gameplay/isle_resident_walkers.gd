extends Node3D
## Persistent residents are allocated and saved by Session. These walking
## actors represent a subset of those residents; others are at home.
const Map = preload("res://gameplay/open_map.gd")
const Tourist = preload("res://gameplay/trade_tourist.gd")
const ROOT_NAME := &"IsleResidentWalkers"
const MAX_WALKERS := 10
const SPEED := 1.18
const HOMES: Array[Vector2] = [Vector2(8.42, 6.47), Vector2(11.97, 6.29), Vector2(14.20, 8.86), Vector2(10.27, 10.02)]
const COMMON := [Vector2(9.25,5.85), Vector2(8.6,4.83), Vector2(7.85,4.47)]
const DOCK := [Vector2(3.88,-6.18),Vector2(3.89,-4.55),Vector2(3.93,-3.22),
	Vector2(4.03,-2.62),Vector2(4.87,-2.45),Vector2(5.63,-1.62),Vector2(5.59,2.30),
	Vector2(6.6,3.9),Vector2(7.85,4.47)]
const STATUE := [Vector2(4.55,4.81),Vector2(2.62,4.23),Vector2(2.3,5.85),
	Vector2(0.65,7.6),Vector2(-1.6,9.3),Vector2(-2.22,8.94)]
const TOWER := [Vector2(4.55,4.81),Vector2(2.62,4.23),Vector2(2.3,5.85),
	Vector2(0.65,7.6),Vector2(-0.15,9.18),Vector2(-2,10.8),Vector2(-4.65,12.62),
	Vector2(-8,14),Vector2(-8.6,19),Vector2(-8,25),Vector2(-7.23,30),Vector2(-6.98,34.05),
	Vector2(-2.44,40.12),Vector2(-4.92,40.42)]
const FOUNTAIN := [Vector2(10.24,3.38),Vector2(12.54,3.03),Vector2(14.12,2.85)]
const BEACH := [Vector2(9.1,3.92),Vector2(10.3,2.95),Vector2(9.45,0.48)]

var roster: Array[int] = []
var walkers: Array[Dictionary] = []
var which := {}
var initialized := false
var occupied_sites := 1
var display_time := 0.0

static func populate(parent: Node3D) -> Node3D:
	var same := parent.get_node_or_null(NodePath(ROOT_NAME)) as Node3D
	if same:
		return same
	var layer: Node3D = load("res://gameplay/isle_resident_walkers.gd").new()
	layer.name = ROOT_NAME
	parent.add_child(layer)
	return layer

func set_population(styles: Array, places: Dictionary, cabins_rank: int) -> void:
	which = places
	occupied_sites = clampi(floori(float(cabins_rank) * 0.5), 1, HOMES.size())
	var result: Array[int] = []
	for style in styles:
		result.append(int(style))
	if result == roster and initialized:
		return
	if result.size() < roster.size():
		for walker in walkers:
			walker.model.queue_free()
		walkers.clear()
		initialized = false
	roster = result
	for i in range(walkers.size(), mini(roster.size(), MAX_WALKERS)):
		var person := Tourist.make(roster[i])
		person.name = "Resident%02d" % (i + 1)
		person.set_meta(&"resident_index", i)
		person.scale = Vector3.ONE * 0.77
		add_child(person)
		var home := _home(i)
		var at: Vector2 = DOCK[0] if initialized else home
		person.position = Vector3(at.x, Map.foot_y(at), at.y)
		var state := {"model": person, "here": at, "path": PackedVector2Array(),
			"step": 0, "pause": float(i % 5) * 0.80, "stalled": 0.0, "turn": i}
		if initialized:
			var settle := PackedVector2Array(DOCK)
			settle.append(home)
			state.path = settle
		walkers.append(state)
	initialized = true

func _home(index: int) -> Vector2:
	var lane := Vector2(0.16 * float(index % 3 - 1), -0.22 * float(index % 2))
	return HOMES[index % occupied_sites] + lane

func _trip(index: int, variation: int) -> PackedVector2Array:
	var dest: Array = BEACH
	var choice := posmod(index + variation, 4)
	if choice == 1 and int(which.get("statue",0)) > 0:
		dest = STATUE
	elif choice == 2 and int(which.get("fountain",0)) > 0:
		dest = FOUNTAIN
	elif choice == 3 and int(which.get("tower",0)) > 0:
		dest = TOWER
	var journey := PackedVector2Array(COMMON)
	for point in dest:
		journey.append(point)
	# Return through the same safe corridor, rather than a straight line
	# through a house, fountain or the coast.
	for j in range(journey.size() - 2, -1, -1):
		journey.append(journey[j])
	journey.append(_home(index))
	return journey

func _process(delta: float) -> void:
	if not is_visible_in_tree() or walkers.is_empty():
		return
	display_time += delta
	for i in walkers.size():
		var walk: Dictionary = walkers[i]
		var model: Node3D = walk.model
		var at: Vector2 = walk.here
		if float(walk.pause) > 0:
			walk.pause = maxf(0.0, float(walk.pause) - delta)
			model.position.y = Map.foot_y(at)
			continue
		var path: PackedVector2Array = walk.path
		var index := int(walk.step)
		if index >= path.size():
			walk.turn += 1
			walk.path = _trip(i,int(walk.turn))
			walk.step = 0
			walk.pause = 1.6 + float(i % 5) * 1.1
			continue
		var target := path[index]
		if at.distance_squared_to(target) < 0.06:
			walk.step += 1
			walk.stalled = 0.0
			if index == floori(float(path.size()) * 0.5):
				walk.pause = 2.8 + float(i % 4) * 1.2
			continue
		var step := at.move_toward(target, SPEED * minf(delta,0.07))
		var next := Map.walk(at, step, Map.TIDE_FULL + 0.12)
		var motion := next - at
		if motion.length_squared() < 0.0000001:
			walk.stalled += delta
			if float(walk.stalled) > 1.4:
				walk.step += 1
				walk.stalled = 0.0
			continue
		walk.stalled = 0.0
		walk.here = next
		model.position = Vector3(next.x, Map.foot_y(next) + absf(sin(display_time*9.0+i))*0.034, next.y)
		model.rotation.y = lerp_angle(model.rotation.y, atan2(motion.x,motion.y), minf(delta * 11.0, 1.0))
