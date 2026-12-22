extends Node3D
## Cosmetic passengers only: the host owns tickets, settlement and save data.
## The render layer and shore's vessel are children of the same island space.
## Replication uses ticket IDs and phase clocks, never scene paths or transforms.
const Cycle = preload("res://economy/isle_ferry_cycle.gd")
const Walkers = preload("res://gameplay/isle_resident_walkers.gd")
const Map = preload("res://gameplay/open_map.gd")
const Tourist = preload("res://gameplay/trade_tourist.gd")
const Gait = preload("res://gameplay/buyer_gait.gd")
const ROOT_NAME := &"IsleFerryPassengers"
const APPROACH := Cycle.APPROACH
const AT_BERTH := Cycle.AT_BERTH
const MODEL_SCALE := .70
const MAX_BOAT := 8
const MAX_QUEUE := 6
const MAX_MODELS := 12
const SYNC_GRACE_MS := 250.0
const FALLBACK_WALK_MS := 7500.0
const CROSS_AISLE_MS := 1820.0
const GANGWAY_MS := 550.0
const WALK_SPEED := 1.15
const WAITING: Array[Vector2] = [Walkers.CHECK_IN, Vector2(5.10,-2.09), Vector2(5.38,-2.70),
	Vector2(4.73,-2.55), Vector2(4.32,-2.95), Vector2(4.96,-3.18)]

var _cycle: Dictionary = {}
var _vessel: Node3D
var _age_ms := 0.0
var _actors := {} # id -> {model, stage}
var _retired := {} # don't resurrect a ticket awaiting its acknowledgement
var _previous_slots := {}

static func populate(parent: Node3D) -> Node3D:
	var same := parent.get_node_or_null(NodePath(ROOT_NAME)) as Node3D
	if same != null:
		return same
	var layer: Node3D = load("res://gameplay/isle_ferry_passengers.gd").new()
	layer.name = ROOT_NAME
	parent.add_child(layer)
	return layer

func update_cycle(snapshot: Dictionary, vessel: Node3D) -> void:
	_vessel = vessel
	if snapshot != _cycle:
		_cycle = snapshot.duplicate(true)
		_age_ms = 0.0
		var active := {}
		for key in ["boat", "checkin"]:
			for entry: Dictionary in _cycle.get(key, []):
				active[int(entry.id)] = true
		for id in _retired.keys():
			if not active.has(id):
				_retired.erase(id)
		for id in _previous_slots.keys():
			if not active.has(id):
				_previous_slots.erase(id)

func release_pose(ticket_id: int) -> Dictionary:
	_retired[ticket_id] = true
	if not _actors.has(ticket_id):
		return {}
	var entry: Dictionary = _actors[ticket_id]
	var model: Node3D = entry.model
	var pose := {"position": model.position, "yaw": model.rotation.y,
		"on_land": entry.stage == &"waiting" or entry.stage == &"ashore"}
	_remove_actor(ticket_id)
	return pose

func clear() -> void:
	_cycle.clear()
	_retired.clear()
	_previous_slots.clear()
	for id in _actors.keys():
		_remove_actor(id)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	advance_visual(delta)

func advance_visual(delta: float) -> void:
	_age_ms = minf(_age_ms + maxf(delta,0.0)*1000.0,SYNC_GRACE_MS)
	var seen := {}
	var active_vessel := is_instance_valid(_vessel) and _vessel.has_method("passenger_local") 		and _vessel.has_method("boarding_local") and _vessel.has_method("berth_center")
	# Established queue members keep their model through a subsequent sailing
	# even when there are more visible people than the global draw budget.
	var ready: Array[Dictionary] = []
	var en_route: Array[Dictionary] = []
	for ticket: Dictionary in _cycle.get("checkin",[]):
		var id := int(ticket.id)
		if _retired.has(id):
			continue
		var left := maxf(0.0,float(ticket.get("walk_ms",0)) - _age_ms)
		if left > 0.0:
			en_route.append({"ticket":ticket, "left":left})
		elif ready.size() < MAX_QUEUE:
			ready.append(ticket)
	for row in ready.size():
		_show_waiting(ready[row], row, delta, seen)
	if active_vessel and int(_cycle.get("phase",0)) in [APPROACH,AT_BERTH]:
		var live := global_transform.affine_inverse() * _vessel.global_transform
		var boat: Array = _cycle.get("boat",[])
		var count := mini(mini(boat.size(),MAX_BOAT),MAX_MODELS-seen.size())
		for index in count:
			var ticket: Dictionary = boat[index]
			var id := int(ticket.id)
			if not _retired.has(id):
				_previous_slots[id] = index
				var at: Vector3 = live * _vessel.call("passenger_local",index)
				var aim: Vector3 = live * _vessel.call("boarding_local")
				var floor_at := func(_p: Vector2) -> float: return at.y
				_show_actor(ticket, at, aim - at, delta, floor_at, &"aboard", seen)
	if active_vessel:
		for item in en_route:
			if seen.size() >= MAX_MODELS:
				break
			var ticket: Dictionary = item.ticket
			var id := int(ticket.id)
			var slot := int(ticket.get("slot",_previous_slots.get(id,posmod(id,MAX_BOAT))))
			if slot >= 0 and slot < MAX_BOAT:
				_show_unloading(ticket, slot, float(item.left), delta, seen)
	for id in _actors.keys():
		if not seen.has(id):
			_remove_actor(id)

func _berth_transform() -> Transform3D:
	var live := global_transform.affine_inverse() * _vessel.global_transform
	var berth: Vector2 = _vessel.call("berth_for_water",_vessel.position.y) \
		if _vessel.has_method("berth_for_water") else _vessel.call("berth_center")
	var parent := _vessel.get_parent() as Node3D
	var goal := Vector3(berth.x,_vessel.position.y,berth.y)
	live.origin = to_local(parent.to_global(goal)) if parent else goal
	return live

func _show_unloading(ticket: Dictionary, slot: int, left: float, delta: float, seen: Dictionary) -> void:
	var basis_at_dock := _berth_transform()
	var seat: Vector3 = _vessel.call("passenger_local",slot)
	var gate_local: Vector3 = _vessel.call("boarding_local")
	var gate := basis_at_dock * gate_local
	var dry := Walkers.ARRIVAL
	var pier := Vector3(dry.x, Map.foot_y(dry), dry.y)
	# Align to the cross aisle first, then traverse the same straight plane
	# as the rendered gangway. Only this segment may span open water.
	var points := PackedVector3Array([basis_at_dock * seat,
		basis_at_dock * Vector3(seat.x, gate_local.y, gate_local.z), gate, pier])
	for index in range(1,Walkers.DOCK.size()):
		var p: Vector2 = Walkers.DOCK[index]
		points.append(Vector3(p.x,Map.foot_y(p),p.y))
		if p == Walkers.CHECK_IN:
			break
	var base_walk := maxf(1200.0,float(ticket.get("walk_total_ms",FALLBACK_WALK_MS)))
	var id := int(ticket.id)
	if _actors.has(id):
		# Never take a visible step backwards solely because a new host packet
		# arrived a fraction later than this client's bounded interpolation.
		left = minf(left,float(_actors[id].get("walk_left_ms",INF)))
	var elapsed := maxf(0.0,base_walk-left)
	var aisle := minf(CROSS_AISLE_MS, base_walk*.246)
	# On the long low-water bridge preserve a walking speed (~1.5 m/s).
	# The visible slot cap still puts every drawn walker ashore before departure.
	var gangway := minf(maxf(GANGWAY_MS, gate.distance_to(pier)*650.0), base_walk*.23)
	var sample: Dictionary
	# All seats get the same arrival time at the gate. A far seat moves
	# faster across the deck but cannot overtake the passenger already on
	# the narrow bridge, because on-bridge ordering depends only on stagger.
	if elapsed < aisle:
		sample = sample_path(points.slice(0,3),elapsed/aisle)
	elif elapsed < aisle+gangway:
		sample = {"at":gate.lerp(pier,(elapsed-aisle)/gangway), "direction":pier-gate, "segment":2}
	else:
		sample = sample_path(points.slice(3),(elapsed-aisle-gangway)/(base_walk-aisle-gangway))
		sample.segment += 3
	var stage: StringName = &"crossing" if int(sample.segment) <= 2 else &"ashore"
	var at: Vector3 = sample.at
	if stage == &"ashore":
		at.y = Map.foot_y(Vector2(at.x,at.z))
	var clamp_ramp := int(sample.segment) in [1,2,3]
	var floor_at := func(p: Vector2) -> float:
		if int(sample.segment) == 0:
			return gate.y
		if clamp_ramp:
			return ramp_floor(p,gate,pier)
		return Map.foot_y(p)
	_show_actor(ticket, at, sample.direction, delta, floor_at, stage, seen)
	_actors[id].walk_left_ms = left

func _show_waiting(ticket: Dictionary, row: int, delta: float, seen: Dictionary) -> void:
	var id := int(ticket.id)
	var here := WAITING[row]
	if _actors.has(id) and _actors[id].stage in [&"ashore",&"waiting"]:
		var last: Vector3 = _actors[id].model.position
		here = Vector2(last.x,last.z).move_toward(here,WALK_SPEED*maxf(0.0,delta))
	# A snapshot may skip the entire unload (e.g. suspend/rejoin). Start that
	# representation at the dry queue, never interpolate through sea off the hull.
	var direction := Vector3(Walkers.CHECK_IN.x - here.x + .26,0,Walkers.CHECK_IN.y - here.y)
	_show_actor(ticket, Vector3(here.x,Map.foot_y(here),here.y), direction, delta, Map.foot_y, &"waiting", seen)

func _show_actor(ticket: Dictionary, at: Vector3, direction: Vector3, delta: float,
		floor_at: Callable, stage: StringName, seen: Dictionary) -> void:
	var id := int(ticket.id)
	var added := not _actors.has(id)
	if added:
		var avatar := Tourist.make(int(ticket.style))
		avatar.name = "FerryPassenger%d" % id
		avatar.set_meta(&"resident_index",id)
		avatar.scale = Vector3.ONE * MODEL_SCALE
		add_child(avatar)
		_actors[id] = {"model": avatar, "stage": stage}
	var data: Dictionary = _actors[id]
	var model: Node3D = data.model
	var previous := model.position
	model.position = at
	var movement := Vector2(at.x-previous.x,at.z-previous.z)
	var bearing := Vector2(direction.x,direction.z)
	if not added and stage == &"waiting" and movement.length_squared() > .00001:
		bearing = movement
	if bearing.length_squared() > .0001:
		var face := atan2(bearing.x,bearing.y)
		model.rotation.y = face if added else lerp_angle(model.rotation.y,face,1.0-exp(-13.0*delta))
	if added or stage == &"aboard" or data.stage == &"aboard" and movement.length() > .23:
		movement = Vector2.ZERO # the hull's travel is not a stride
	Gait.update(model,movement.limit_length(.20),minf(delta,.10),floor_at)
	data.stage = stage
	seen[id] = true

func _remove_actor(id: int) -> void:
	var node: Node3D = _actors[id].model
	_actors.erase(id)
	remove_child(node)
	node.queue_free()

static func ramp_floor(p: Vector2, deck: Vector3, pier: Vector3) -> float:
	var a := Vector2(deck.x,deck.z)
	var axis := Vector2(pier.x,pier.z)-a
	var u := clampf((p-a).dot(axis)/maxf(.0001,axis.length_squared()),0.0,1.0)
	return lerpf(deck.y,pier.y,u)

static func sample_path(nodes: PackedVector3Array, ratio: float) -> Dictionary:
	var total := 0.0
	var lengths := PackedFloat32Array()
	for i in range(nodes.size()-1):
		var a := nodes[i]
		var b := nodes[i+1]
		var stretch := Vector2(a.x-b.x,a.z-b.z).length()
		lengths.append(stretch)
		total += stretch
	var left := clampf(ratio,0.0,1.0)*total
	for i in lengths.size():
		var length_here := float(lengths[i])
		if length_here < .00001:
			continue
		var a := nodes[i]
		var b := nodes[i+1]
		if left <= length_here or i == lengths.size()-1:
			return {"at":a.lerp(b,clampf(left/length_here,0.0,1.0)), "direction":b-a, "segment":i}
		left -= length_here
	return {"at": nodes[-1], "direction": Vector3.ZERO, "segment": nodes.size()-2}
