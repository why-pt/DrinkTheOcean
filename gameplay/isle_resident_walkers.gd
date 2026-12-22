extends Node3D
## Persistent residents are allocated and saved by Session. These walking
## actors represent a subset of those residents; others are at home.
const Housing = preload("res://gameplay/isle_housing_layout.gd")
const SouthTerrace = preload("res://gameplay/south_terrace_layout.gd")
const Map = preload("res://gameplay/open_map.gd")
const Tourist = preload("res://gameplay/trade_tourist.gd")
const Gait = preload("res://gameplay/buyer_gait.gd")
const Ferry = preload("res://economy/isle_resident_ferry.gd")
const ROOT_NAME := &"IsleResidentWalkers"
const MAX_WALKERS := 10
const MAX_TEMP_TRACKS := 3
const MARKET_SNAP_METRES := 2.45
const MARKET_EASE := 16.0
const SPEED := 1.18
const ARRIVAL := Vector2(3.88,-6.05)
const CHECK_IN := Vector2(5.53,-1.62)
const DOCK := [ARRIVAL, Vector2(3.89,-4.55),Vector2(3.93,-3.22),
	Vector2(4.03,-2.62),Vector2(4.87,-2.45),CHECK_IN,Vector2(5.42,.77), Vector2(4.65,.85),
	Vector2(4.66,1.58),Vector2(5.0,2.55),Vector2(5.39,3.73),Vector2(6.60,3.90),Vector2(7.85,4.47)]
const STATUE := [Vector2(4.55,4.81),Vector2(2.62,4.23),Vector2(2.3,5.85),
	Vector2(0.65,7.6),Vector2(-1.6,9.3),Vector2(-2.22,8.94)]
const TOWER := [Vector2(-4.82,40.17)]
const FOUNTAIN := [Vector2(10.24,3.38),Vector2(12.54,3.03),Vector2(13.55,3.34)]
const BEACH := [Vector2(9.1,3.92),Vector2(10.3,2.95),Vector2(9.45,0.48)]
# Connected to the actual village street, not a cut through the house lots.
# These stand spots are just inside the shelter's open front, in front of its bench.
const SHADE_STREET_JOIN := Vector2(5.95,38.32)
const SHADE_APPROACH := Vector2(5.95,39.55)
const SHADE_STANDS: Array[Vector2] = [Vector2(5.05,40.44), Vector2(5.95,40.37), Vector2(6.84,40.44)]
const SHADE_STREET_SEGMENT := 2
const SHADE_DWELL_SECONDS := 8.0
const SHADE_PERIOD := 6 # coprime to the five ordinary stops, none is permanently skipped
const SHADE_ACTION := &"village_shade"


var roster: Array[int] = []
var walkers: Array[Dictionary] = []
var which := {}
var initialized := false
var occupied_sites := 1
var _south_rank := 0
var _south_shapes: Array = []
# XZ/routes are authoritative; this view never advances hospitality/queue state.
var _market_tracks := {}
var _market_temporary := {} # high roster index -> {model, here}

static func populate(parent: Node3D) -> Node3D:
	var same := parent.get_node_or_null(NodePath(ROOT_NAME)) as Node3D
	if same:
		return same
	var layer: Node3D = load("res://gameplay/isle_resident_walkers.gd").new()
	layer.name = ROOT_NAME
	parent.add_child(layer)
	return layer

func set_south_rest_rank(rank:int)->void:
	var normalized := clampi(rank,0,10)
	if normalized == _south_rank:
		return
	_south_rank = normalized
	_south_shapes = SouthTerrace.obstacles(_south_rank)

func set_population(styles: Array, places: Dictionary, cabins_rank: int, from_ferry := {}) -> void:
	which = places
	occupied_sites = clampi(floori(float(cabins_rank) * 0.5), 1, Housing.SITES.size())
	var result: Array[int] = []
	for style in styles:
		result.append(int(style))
	if result == roster and initialized:
		return
	var reset := result.size() < roster.size()
	for i in mini(result.size(), roster.size()):
		reset = reset or result[i] != roster[i]
	if reset:
		for walker in walkers:
			var model: Node3D = walker.model
			remove_child(model)
			model.queue_free()
		walkers.clear()
		_market_tracks.clear()
		_sync_temporary_tracks()
		initialized = false
	roster = result
	for i in range(walkers.size(), mini(roster.size(), MAX_WALKERS)):
		var person := _model(i, "Resident%02d" % (i + 1))
		var home := _home(i)
		var from_checkin: bool = from_ferry.has(i)
		var pose: Dictionary = from_ferry.get(i, {})
		var at: Vector2 = CHECK_IN if from_checkin else (DOCK[0] if initialized else home)
		if bool(pose.get("on_land", false)):
			var prior: Vector3 = pose.position
			at = Vector2(prior.x, prior.z)
			person.rotation.y = float(pose.yaw)
		person.position = Vector3(at.x, Map.foot_y(at), at.y)
		var state := {"model": person, "here": at, "path": PackedVector2Array(),
			"step": 0, "pause": float(i % 5) * 0.80, "stalled": 0.0, "turn": i}
		if initialized or from_checkin:
			state.path = _settlement(i)
			if from_checkin:
				state.step = DOCK.find(CHECK_IN) + 1
				state.pause = 0.30
		walkers.append(state)
	initialized = true
	_sync_temporary_tracks()

func _model(index: int, title: String) -> Node3D:
	var person := Tourist.make(roster[index])
	person.name = title
	person.set_meta(&"resident_index", index)
	person.scale = Vector3.ONE * .77
	add_child(person)
	return person

# Sampled only when the host assigns a route. During a live errand return
# the latest authority snapshot, not any local animation interpolation.
func resident_world_point(index: int) -> Vector2:
	if index < 0 or index >= Ferry.MAX_RESIDENTS:
		return Vector2.INF
	if _market_tracks.has(index):
		return _market_tracks[index].at
	if index < walkers.size():
		return walkers[index].here
	return _home(index)

func set_market_tracks(tracks: Dictionary) -> void:
	var current := {}
	for key in tracks:
		if not (key is int or (key is String and key.is_valid_int())):
			continue
		var index := int(key)
		var entry: Variant = tracks[key]
		if index < 0 or index >= Ferry.MAX_RESIDENTS or not entry is Dictionary:
			continue
		var at: Variant = entry.get("at")
		var heading: Variant = entry.get("heading", 0.0)
		var stage := _market_stage(entry.get("stage", ""))
		if not at is Vector2 or not at.is_finite() or not (heading is int or heading is float) \
			or not is_finite(float(heading)) or stage.is_empty():
			continue
		# Store flat copied values only. The producer may reuse its dictionary.
		current[index] = {"at":Vector2(at),"heading":wrapf(float(heading),-PI,PI),"stage":stage,
			"queued":stage == &"waiting" and entry.get("queued",true) == true}
	if current == _market_tracks:
		return
	for index in _market_tracks.keys():
		if not current.has(index) and index < walkers.size():
			_resume_ambient(index)
	for index: int in current:
		if not _market_tracks.has(index) and index < walkers.size():
			_clear_shade(walkers[index])
	_market_tracks = current
	_sync_temporary_tracks()

static func _market_stage(stage: Variant) -> StringName:
	match stage:
		1, "outbound", &"outbound": return &"outbound"
		2, "waiting", &"waiting": return &"waiting"
		3, "returning", &"returning": return &"returning"
	return &""

func _sync_temporary_tracks() -> void:
	var eligible: Array[int] = []
	for index: int in _market_tracks:
		if index >= MAX_WALKERS and index < roster.size():
			eligible.append(index)
	# At most three residents can hold market queue slots. Give each visible
	# waiting slot a model before allocating remaining space to walkers.
	eligible.sort_custom(func(a: int,b: int) -> bool:
		var a_cost := 0 if bool(_market_tracks[a].queued) else (1 if _market_temporary.has(a) else 2)
		var b_cost := 0 if bool(_market_tracks[b].queued) else (1 if _market_temporary.has(b) else 2)
		return a < b if a_cost == b_cost else a_cost < b_cost)
	var ids := eligible.slice(0,MAX_TEMP_TRACKS)
	for index in _market_temporary.keys():
		if not ids.has(index):
			var model: Node3D = _market_temporary[index].model
			_market_temporary.erase(index)
			remove_child(model)
			model.queue_free()
	for index: int in ids:
		if _market_temporary.has(index):
			continue
		var model := _model(index,"MarketResident%02d" % (index + 1))
		var at: Vector2 = _market_tracks[index].at
		model.position = Vector3(at.x,Map.foot_y(at),at.y)
		model.rotation.y = float(_market_tracks[index].heading)
		_market_temporary[index] = {"model":model,"here":at}

func _resume_ambient(index: int) -> void:
	var walker: Dictionary = walkers[index]
	_clear_shade(walker)
	var at: Vector2 = walker.here
	var home := _home(index)
	var resume := PackedVector2Array()
	if at.distance_to(home) > .42:
		# Cancellation/reset mid-route cannot restart an old personal tour
		# towards an unrelated attraction through the coastline. Reconnect
		# at the closest existing waypoint on the safe port-to-home corridor.
		var path := _settlement(index)
		var closest := INF
		var best := 0
		for i in range(DOCK.find(CHECK_IN), path.size()):
			var distance := at.distance_squared_to(path[i])
			if distance < closest:
				closest = distance
				best = i
		resume = path.slice(best)
	walker.path = resume
	walker.step = 0
	walker.stalled = 0.0
	walker.pause = .18

func _market_frame(walk: Dictionary, track: Dictionary, delta: float) -> void:
	var model: Node3D = walk.model
	var here: Vector2 = walk.here
	var target: Vector2 = track.at
	var gap := here.distance_to(target)
	var updated := target
	var snapped := gap > MARKET_SNAP_METRES
	if gap > .004 and not snapped:
		updated = here.lerp(target,1.0-exp(-MARKET_EASE*maxf(0.0,delta)))
	walk.here = updated
	model.position = Vector3(updated.x,Map.foot_y(updated),updated.y)
	var heading := float(track.heading)
	model.rotation.y = heading if snapped else lerp_angle(model.rotation.y,heading,1.0-exp(-12.0*maxf(0.0,delta)))
	var motion := Vector2.ZERO if snapped else (updated-here).limit_length(.20)
	Gait.update(model,motion,minf(delta,.10),Map.foot_y)

func _home(index: int) -> Vector2:
	return Housing.home_anchor(index % occupied_sites, index)

func _settlement(index: int) -> PackedVector2Array:
	var route := PackedVector2Array(DOCK)
	for i in range(1, Housing.FROM_SOUTH.size()):
		route.append(Housing.FROM_SOUTH[i])
	route.append_array(Housing.from_junction(index % occupied_sites))
	route.append(_home(index))
	return route

func _trip(index: int, variation: int) -> PackedVector2Array:
	var site := index % occupied_sites
	var choice := posmod(index + variation, 5)
	var dest: Array = []
	if choice == 1 and int(which.get("statue",0)) > 0:
		dest = STATUE
	elif choice == 2 and int(which.get("fountain",0)) > 0:
		dest = FOUNTAIN
	elif choice == 3 and int(which.get("tower",0)) > 0:
		dest = TOWER
	elif choice == 4:
		dest = BEACH

	var journey := PackedVector2Array()
	if dest.is_empty():
		for i in range(int(Housing.TAPS[site]), Housing.STREET.size()):
			journey.append(Housing.STREET[i])
	else:
		journey = Housing.to_junction(site)
		if choice != 3: # The tower is near the village; southern stops need the neck.
			for i in range(Housing.FROM_SOUTH.size() - 2, -1, -1):
				journey.append(Housing.FROM_SOUTH[i])
		for point in dest:
			journey.append(point)
	# Retrace the checked path rather than cutting across the hillside or village.
	for j in range(journey.size() - 2, -1, -1):
		journey.append(journey[j])
	journey.append(_home(index))
	return journey

# The shade rest is an ambient animation, never a food venue or a meal event.
# Session observes real eligible food visits via resident_world_point as before.
func _shade_route(index: int, slot: int) -> Dictionary:
	var access := int(Housing.TAPS[index % occupied_sites])
	var path := PackedVector2Array()
	if access <= SHADE_STREET_SEGMENT:
		for i in range(access,SHADE_STREET_SEGMENT+1):
			path.append(Housing.STREET[i])
	else:
		for i in range(access,SHADE_STREET_SEGMENT,-1):
			path.append(Housing.STREET[i])
	path.append(SHADE_STREET_JOIN)
	path.append(SHADE_APPROACH)
	path.append(SHADE_STANDS[slot])
	var stop := path.size() - 1
	for i in range(stop - 1, -1, -1):
		path.append(path[i])
	path.append(_home(index))
	return {"steps":path,"stop":stop}

func _start_shade(index: int, walker: Dictionary) -> bool:
	if posmod(int(walker.turn) + index*3, SHADE_PERIOD) != 1:
		return false
	var used := {}
	for other: Dictionary in walkers:
		if other.get("rest_kind",SHADE_ACTION) != SHADE_ACTION:
			continue
		var old_slot := int(other.get("shade_slot",-1))
		if old_slot >= 0:
			used[old_slot] = true
	for candidate in SHADE_STANDS.size():
		var slot := posmod(index+candidate,SHADE_STANDS.size())
		if used.has(slot):
			continue
		var journey := _shade_route(index,slot)
		walker.path = journey.steps
		walker.shade_step = journey.stop
		walker.shade_slot = slot
		walker.rest_kind = SHADE_ACTION
		return true
	return false

func _start_south(index:int,walker:Dictionary)->bool:
	# Replaces the old long harbor beach excursion only while the same beach
	# rank is owned. Remains a decorative rest, not an arrival or a purchase.
	if not SouthTerrace.active(_south_rank) or posmod(index+int(walker.turn),5)!=4:
		return false
	var taken := {}
	for other:Dictionary in walkers:
		if other.get("rest_kind",&"") == SouthTerrace.MODEL_ACTION:
			taken[int(other.get("shade_slot",-1))]=true
	for offset in SouthTerrace.STOPS.size():
		var slot := posmod(index+offset,SouthTerrace.STOPS.size())
		if taken.has(slot):
			continue
		var leg := SouthTerrace.approach(index,occupied_sites,slot)
		walker.path=leg.points
		walker.shade_step=leg.stop
		walker.shade_slot=slot
		walker.rest_kind=SouthTerrace.MODEL_ACTION
		return true
	return false

func _clear_shade(walker: Dictionary) -> void:
	walker.erase("rest_kind")
	walker.erase("shade_slot")
	walker.erase("shade_step")
	walker.erase("shade_waiting")
	walker.erase("shade_elapsed")
	var model: Node3D = walker.model
	if model.get_meta(&"ambient_action",&"") in [SHADE_ACTION,SouthTerrace.MODEL_ACTION]:
		model.remove_meta(&"ambient_action")

func _rest_in_shade(index: int, walker: Dictionary, at: Vector2, delta: float) -> void:
	var model: Node3D = walker.model
	walker.shade_elapsed = float(walker.get("shade_elapsed",0.0)) + delta
	# Face the street and occasionally turn the whole original pose slightly
	# as if following neighbours, without a separate animation rig or actor.
	var look := (SouthTerrace.SHORE_LOOK if walker.get("rest_kind",SHADE_ACTION) == SouthTerrace.MODEL_ACTION else SHADE_STREET_JOIN) - at
	var turn := atan2(look.x,look.y) + .27*sin(float(walker.shade_elapsed)*1.48 + index*.61)
	model.rotation.y = lerp_angle(model.rotation.y,turn,1.0-exp(-5.0*delta))

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	for index: int in _market_temporary.keys():
		_market_frame(_market_temporary[index], _market_tracks[index], delta)
	for i in walkers.size():
		var walk: Dictionary = walkers[i]
		if _market_tracks.has(i):
			# The same resident model plays this path; the decorative runner
			# is suspended, not replaced by a second visitor in the queue.
			_market_frame(walk,_market_tracks[i],delta)
			continue
		var model: Node3D = walk.model
		var at: Vector2 = walk.here
		if float(walk.pause) > 0:
			walk.pause = maxf(0.0, float(walk.pause) - delta)
			model.position.y = Map.foot_y(at)
			if bool(walk.get("shade_waiting",false)):
				_rest_in_shade(i,walk,at,delta)
			Gait.update(model, Vector2.ZERO, delta, Map.foot_y)
			continue
		if bool(walk.get("shade_waiting",false)):
			walk.erase("shade_waiting")
			model.remove_meta(&"ambient_action")
		var path: PackedVector2Array = walk.path
		var index := int(walk.step)
		if index >= path.size():
			_clear_shade(walk)
			walk.turn += 1
			if not _start_shade(i,walk) and not _start_south(i,walk):
				walk.path = _trip(i,int(walk.turn))
			walk.step = 0
			walk.pause = 1.6 + float(i % 5) * 1.1
			Gait.update(model, Vector2.ZERO, delta, Map.foot_y)
			continue
		var target := path[index]
		var at_shade := int(walk.get("shade_step",-1)) == index
		var threshold := .0025 if at_shade else .06
		if at.distance_squared_to(target) < threshold:
			walk.step += 1
			walk.stalled = 0.0
			if at_shade:
				walk.here = target
				model.position = Vector3(target.x,Map.foot_y(target),target.y)
				var action: StringName = walk.get("rest_kind",SHADE_ACTION)
				walk.pause = (SouthTerrace.REST_SECONDS if action == SouthTerrace.MODEL_ACTION else SHADE_DWELL_SECONDS) + float(i % 4) * .75
				walk.shade_waiting = true
				walk.shade_elapsed = 0.0
				model.set_meta(&"ambient_action",action)
			elif not walk.has("shade_slot") and index == floori(float(path.size()) * 0.5):
				walk.pause = 2.8 + float(i % 4) * 1.2
			Gait.update(model, Vector2.ZERO, delta, Map.foot_y)
			continue
		var step := at.move_toward(target, SPEED * minf(delta,0.07))
		var next := Map.walk(at,step,Map.TIDE_FULL+0.12,_south_shapes if walk.get("rest_kind",&"") == SouthTerrace.MODEL_ACTION else [])
		var motion := next - at
		if motion.length_squared() < 0.0000001:
			walk.stalled += delta
			if float(walk.stalled) > 1.4:
				walk.step += 1
				walk.stalled = 0.0
			Gait.update(model, Vector2.ZERO, delta, Map.foot_y)
			continue
		walk.stalled = 0.0
		walk.here = next
		model.position = Vector3(next.x, Map.foot_y(next), next.y)
		model.rotation.y = lerp_angle(model.rotation.y, atan2(motion.x,motion.y), 1.0 - exp(-14.0 * delta))
		Gait.update(model, motion, delta, Map.foot_y)
