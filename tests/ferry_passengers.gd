extends SceneTree
# Real packed meshes plus actual authored ferry. Run with Godot 4.4.1.
const Shore = preload("res://gameplay/isle_tourism_shore.gd")
const Art = preload("res://gameplay/island_ferry_art.gd")
const People = preload("res://gameplay/isle_ferry_passengers.gd")
const Walkers = preload("res://gameplay/isle_resident_walkers.gd")
const Map = preload("res://gameplay/open_map.gd")
const Ferry = preload("res://economy/isle_resident_ferry.gd")
const Gait = preload("res://gameplay/buyer_gait.gd")
const HIGH := Map.TIDE_FULL + .12
var checks := 0
var failures := 0
var ramp_observations := 0
var ground_observations := 0
var knees := 0

func _expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: ", label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var island := Node3D.new()
	root.add_child(island)
	var boat := Art.new()
	island.add_child(boat)
	var models = People.populate(island)
	models.set_process(false)
	var shore = Shore.populate(island,Map.ground_y)
	shore.set_levels(1,0)
	shore.set_process(false)
	for rank in range(11):
		boat.set_rank(rank)
		shore.set_resident_ferry(rank,0)
		for water in [HIGH,-.245,-.835,-1.0]:
			_test_voyage(models,boat,rank,water)
			_test_shore_support(shore,water)
	_test_queue_priority(models,boat)
	_test_gait_clock(models,boat)
	_expect(ramp_observations > 200, "actors visibly traverse the gangway")
	_expect(ground_observations > 500, "actors visibly walk the real dry deck and shore")
	_expect(knees > 0, "walk poses bind original multipart GLB rig")
	for p in People.WAITING:
		_expect(Map.foot_y(p) > HIGH+.04, "check-in waiting position dry")
	print("FERRY_PASSENGERS checks=%d failures=%d on_ramp=%d on_ground=%d gait=%d"
		% [checks,failures,ramp_observations,ground_observations,knees])
	quit(1 if failures else 0)

func _test_voyage(models: Node3D,boat: Node3D,rank: int,water: float) -> void:
	models.clear()
	var berth: Vector2 = boat.berth_for_water(water)
	var boat_positions: Array[Dictionary] = []
	for index in int(Ferry.SEAT_COUNTS[rank]):
		boat_positions.append({"id":index, "style":(rank*7+index*3)%10, "slot":index})
	boat.position = Vector3(berth.x,water,berth.y-10.0)
	var snapshot := {"phase":1,"trip":rank+1,"left_ms":8400,"total_ms":10000,"boat":boat_positions,"checkin":[]}
	models.update_cycle(snapshot,boat)
	models.advance_visual(0.0)
	_expect(models.get_child_count() == mini(boat_positions.size(),People.MAX_BOAT),"real passengers aboard rank %d" % rank)
	var first: Node3D = models._actors[0].model
	var identity := first.get_instance_id()
	var aboard_position := boat.to_global(boat.passenger_local(0))
	_expect(first.position.is_equal_approx(aboard_position),"exact moving vessel anchor")
	var phase := float(first.get_meta(Gait.META).phase)
	boat.position.z += 4.0
	models.advance_visual(.09)
	_expect(is_equal_approx(float(first.get_meta(Gait.META).phase),phase),"sailing doesn't trigger walk animation")
	boat.position.z = berth.y
	snapshot.phase = 2
	models.update_cycle(snapshot,boat)
	models.advance_visual(0.0)
	_expect(first.position.is_equal_approx(boat.to_global(boat.passenger_local(0))),"berthed seat stays attached")

	snapshot.phase = 5
	snapshot.boat = []
	snapshot.checkin = boat_positions.duplicate(true)
	var gate := boat.to_global(boat.boarding_local())
	var pier := Vector3(Walkers.ARRIVAL.x,Map.foot_y(Walkers.ARRIVAL),Walkers.ARRIVAL.y)
	_expect(pier.x>gate.x and gate.z <= pier.z+.001, "gangway matches quay orientation")
	var a := Vector2(gate.x,gate.z)
	var b := Vector2(pier.x,pier.z)
	for tick in range(81):
		for ix in snapshot.checkin.size():
			snapshot.checkin[ix].walk_total_ms = 7500
			snapshot.checkin[ix].walk_ms = maxi(0, 7500 + ix * 320 - tick * 125)
		models.update_cycle(snapshot,boat)
		models.advance_visual(.125)
		_expect(models.get_child_count() <= People.MAX_MODELS, "model budget during rank %d unload" % rank)
		if models._actors.has(0):
			_expect(models._actors[0].model.get_instance_id() == identity, "same actor from hull to queue")
		for entry: Dictionary in models._actors.values():
			var actor: Node3D = entry.model
			var at := actor.position
			if entry.stage == &"crossing" and at.x > gate.x+.004 and at.x < pier.x-.004:
				ramp_observations += 1
				_expect(absf(at.y-People.ramp_floor(Vector2(at.x,at.z),gate,pier)) < .002 and Vector2(at.x,at.z).distance_to(
					Geometry2D.get_closest_point_to_segment(Vector2(at.x,at.z),a,b)) < .002,
					"feet follow actual gangway plane")
			if entry.stage in [&"ashore",&"waiting"]:
				ground_observations += 1
				_expect(absf(at.y-Map.foot_y(Vector2(at.x,at.z))) < .002 and at.y > HIGH+.03,
					"dry walking and queue grounded")
			if actor.has_meta(Gait.META) and entry.stage == &"ashore" and actor.get_meta(Gait.META).weight > .2:
				knees += 1
	var released: Dictionary = models.release_pose(0)
	_expect(not released.is_empty() and released.on_land
		and Vector2(released.position.x,released.position.z).distance_to(Walkers.CHECK_IN) < .07,
		"settlement resumes from check-in")
	models.advance_visual(.03)
	_expect(not models._actors.has(0), "settled actor never cloned while old packet in flight")

	# Dropped packets or late-join must not interpolate a stranded boat actor
	# across water at ground height when only its accepted queue entry arrives.
	models.clear()
	boat.position.z = berth.y-9
	models.update_cycle({"phase":1,"boat":[boat_positions[0]],"checkin":[]},boat)
	models.advance_visual(0.0)
	models.update_cycle({"phase":3,"boat":[],"checkin":[{"id":0,"style":0,"slot":0,"walk_ms":0}]},boat)
	models.advance_visual(.016)
	var after: Vector3 = models._actors[0].model.position
	_expect(Vector2(after.x,after.z).is_equal_approx(Walkers.CHECK_IN), "recover directly to dry queue on skipped packet")


func _test_shore_support(shore: Node3D, water: float) -> void:
	shore.set_water_height(water)
	shore.set_ferry_cycle({"phase":5,"total_ms":6200,"left_ms":5100})
	var live: Node3D = shore.ferry_art()
	var gate: Vector3 = live.to_global(live.boarding_local())
	var end := Walkers.ARRIVAL
	var expected := Vector3(end.x,Map.foot_y(end),end.y)
	var bridge: MeshInstance3D = shore._gangway
	var deck_top := bridge.to_global(Vector3(0,.0225,0))
	_expect(bridge.visible and deck_top.is_equal_approx((gate+expected)*.5), "real art's visible gangway top matches shoe plane")
	_expect(bridge.to_global(Vector3(-.5,.0225,0)).distance_to(gate) < .001, "gangway contacts gate")
	_expect(bridge.to_global(Vector3(.5,.0225,0)).distance_to(expected) < .001, "gangway lands flush on dry deck")

func _test_queue_priority(models: Node3D,boat: Node3D) -> void:
	models.clear()
	var waiting := []
	var sailing := []
	for i in People.MAX_QUEUE:
		waiting.append({"id":i,"style":i,"slot":i,"walk_ms":0})
	for j in 17:
		sailing.append({"id":j+100,"style":j%10,"slot":j})
	models.update_cycle({"phase":3,"boat":[],"checkin":waiting},boat)
	models.advance_visual(.01)
	var identity := (models._actors[5].model as Node3D).get_instance_id()
	models.update_cycle({"phase":1,"boat":sailing,"checkin":waiting},boat)
	models.advance_visual(.01)
	_expect(models.get_child_count() == People.MAX_MODELS, "queue and boat share fixed draw budget")
	_expect((models._actors[5].model as Node3D).get_instance_id() == identity, "new ferry never makes a waiting resident flicker")

func _test_gait_clock(models: Node3D,boat: Node3D) -> void:
	models.clear()
	var ticket := {"id":0,"style":0,"slot":0,"walk_total_ms":7500,"walk_ms":5650}
	models.update_cycle({"phase":5,"boat":[],"checkin":[ticket]},boat)
	models.advance_visual(.15)
	var first: Vector3 = models._actors[0].model.position
	ticket.walk_ms -= 50
	models.update_cycle({"phase":5,"boat":[],"checkin":[ticket]},boat)
	models.advance_visual(.0)
	var second: Vector3 = models._actors[0].model.position
	_expect(first.distance_to(second) < .0005, "phase packet jitter never drives the actor backwards")
