extends SceneTree
# In-engine test: routes, pause, original GLBs and the existing host meal observer.
const Walkers = preload("res://gameplay/isle_resident_walkers.gd")
const Housing = preload("res://gameplay/isle_housing_layout.gd")
const Map = preload("res://gameplay/open_map.gd")
const Harbor = preload("res://gameplay/harbor_obstacles.gd")
const Resort = preload("res://gameplay/resort_obstacles.gd")
const Lots = preload("res://economy/isle_build_lots.gd")
const Food = preload("res://economy/isle_spicy_food.gd")
const Demand = preload("res://economy/resident_market_demand.gd")
const Session = preload("res://network/session.gd")
const HIGH := Map.TIDE_FULL + .12
var checks := 0
var failures := 0
var route_samples := 0

func _expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: ",label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var island := Node3D.new()
	root.add_child(island)
	var people = Walkers.populate(island)
	people.set_process(false)
	var shapes := Harbor.obstacles({"ad":10},{"port":10,"beach":10}) + Resort.obstacles(
		{"cabins":10},{"statue":10,"tower":10,"fountain":10},10)
	for kind in range(Lots.COTTAGE,Lots.RESTAURANT+1):
		shapes.append_array(Lots.movement_shapes([kind+1,kind+1,kind+1]))
	for rank in range(2,11):
		people.occupied_sites = clampi(rank / 2,1,Housing.SITES.size())
		for resident in range(people.occupied_sites):
			for slot in Walkers.SHADE_STANDS.size():
				var path: Dictionary = people._shade_route(resident,slot)
				var home := Housing.home_anchor(resident%people.occupied_sites,resident)
				_expect(path.steps[path.stop] == Walkers.SHADE_STANDS[slot] and path.steps[-1] == home,
					"shade stop and home exactly share resident positions for rank %d" % rank)
				_expect(_walk(home,path.steps,shapes),"complete route stays dry and outside structures at rank %d" % rank)

	people.set_population([3],{},2)
	var session := Session.new()
	root.add_child(session)
	session.set_process(false)
	session.set_physics_process(false)
	session.trade_mode = true
	session.spicy_stall_level = 10
	session.plot_lots = [Lots.CAFE+1,Lots.RESTAURANT+1,Lots.CAFE+1]
	Demand.sync_settled_styles(session._resident_demand,[3])
	session.set_resident_market_position_provider(people.resident_world_point)
	var walker: Dictionary = people.walkers[0]
	var model: Node3D = walker.model
	var initial := model.get_instance_id()
	var stop_frames := 0
	var saw_stop := false
	var returned := false
	var stop_at := Vector2.ZERO
	var low_yaw := INF
	var high_yaw := -INF
	var unchanged := true
	for frame in range(1200):
		people._process(.05)
		session._tick_resident_meals(.05)
		var stage: StringName = model.get_meta(&"ambient_action",&"")
		if stage == Walkers.SHADE_ACTION:
			var current: Vector2 = people.resident_world_point(0)
			if not saw_stop:
				stop_at = current
				saw_stop = true
			stop_frames += 1
			unchanged = unchanged and current.distance_to(stop_at) < .001
			low_yaw = minf(low_yaw,model.rotation.y)
			high_yaw = maxf(high_yaw,model.rotation.y)
		elif saw_stop and people.resident_world_point(0).distance_to(people._home(0)) < .26:
			returned = true
			break
	_expect(saw_stop and stop_at.is_equal_approx(Walkers.SHADE_STANDS[0]),"first local resident finds the shade stand")
	_expect(unchanged and stop_frames >= 156 and stop_frames <= 162,"real nonmoving eight-second pause")
	_expect(high_yaw-low_yaw > .16,"clearly looks around from the shade rather than freezing animation")
	_expect(returned and not model.has_meta(&"ambient_action") and model.get_instance_id()==initial,
		"same model returns home and clears the stop")
	_expect(session._resident_demand.residents[0].meal_id == -1 and session._resident_meals.is_empty(),
		"even with all food venues active, host records no meal on this route")

	# Existing shade occupants get distinct spots; when the market takes one
	# resident, that same model immediately yields and a spare slot becomes free.
	people.set_population([3,5,6,9],{},10)
	for id in 4:
		var candidate: Dictionary = people.walkers[id]
		candidate.turn = 1 - id*3
		_expect(people._start_shade(id,candidate) == (id<3),"three distinct shade slots")
	var front: Dictionary = people.walkers[0]
	front.shade_waiting = true
	front.pause = 8.0
	model.set_meta(&"ambient_action",Walkers.SHADE_ACTION)
	var market := Vector2(4.21,-.82)
	people.set_market_tracks({0:{"at":market,"stage":"waiting","queued":true,"heading":0.0}})
	people._process(.05)
	_expect(not front.has("shade_slot") and not model.has_meta(&"ambient_action") and model.get_instance_id()==initial,
		"authoritative market cancels the decorative rest without cloning")
	_expect(people.resident_world_point(0).is_equal_approx(market), "host-interaction point obeys market immediately")
	_expect(people._start_shade(3,people.walkers[3]),"market interruption frees shadow slot")
	print("RESIDENT_VILLAGE_SHADE checks=%d route_samples=%d failures=%d stop_frames=%d"
		% [checks,route_samples,failures,stop_frames])
	quit(1 if failures else 0)

func _walk(at: Vector2,route: PackedVector2Array,obstacles: Array) -> bool:
	for target in route:
		var start := at
		var samples := maxi(1,ceili(start.distance_to(target)/.095))
		for i in range(1,samples+1):
			var next := start.lerp(target,float(i)/float(samples))
			route_samples += 1
			if Map.foot_y(next)<HIGH+.04 or not Map.walk(at,next,HIGH,obstacles).is_equal_approx(next):
				return false
			if next.distance_to(Food.STALL_AT) <= Demand.MEAL_RADIUS:
				return false
			for cafe: Vector2 in Lots.STATIONS:
				if next.distance_to(cafe) <= Demand.MEAL_RADIUS:
					return false
			at = next
	return true
