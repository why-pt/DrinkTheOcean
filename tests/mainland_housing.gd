extends SceneTree
# Godot 4.4.1: godot --headless --path . --script res://tests/mainland_housing.gd
const Map = preload("res://gameplay/open_map.gd")
const Housing = preload("res://gameplay/isle_housing_layout.gd")
const Cabins = preload("res://gameplay/isle_tourism_cabins.gd")
const Walkers = preload("res://gameplay/isle_resident_walkers.gd")
const Resort = preload("res://gameplay/resort_obstacles.gd")
const Harbor = preload("res://gameplay/harbor_obstacles.gd")
const Biomes = preload("res://gameplay/north_biomes.gd")
const Ferry = preload("res://economy/isle_resident_ferry.gd")
const Grass = preload("res://gameplay/isle_grass_cover.gd")
const HIGH := Map.TIDE_FULL + .12
var checks := 0
var failures := 0
var route_samples := 0
var max_footprint_rise := 0.0
var min_footprint_coast := INF

func _expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: ", label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var cabin_art = Cabins.populate(world, Map.ground_y)
	var sim := Walkers.new()
	for i in Housing.SITES.size():
		var p := Housing.SITES[i]
		var ymin := 99.0
		var ymax := -99.0
		var coastal_buffer := 99.0
		for j in 17:
			for k in 17:
				var at := p + Vector2(j-8,k-8)*.16
				ymin = minf(ymin,Map.ground_y(at))
				ymax = maxf(ymax,Map.ground_y(at))
				coastal_buffer = minf(coastal_buffer,-Map.coast_distance(at))
		max_footprint_rise = maxf(max_footprint_rise, ymax-ymin)
		min_footprint_coast = minf(min_footprint_coast, coastal_buffer)
		_expect(p.y > 30.0 and coastal_buffer > 8.0 and ymin >= HIGH + .15, "genuinely inland, dry cabin %d" % i)
		_expect(ymax-ymin < .22, "foot section shallow enough for same deck construction")
		var house := cabin_art.stages[2*i+1].get_child(0) as Node3D
		_expect(Vector2(house.position.x,house.position.z).is_equal_approx(p), "renderer agrees with layout")
		var mat := Grass.build()
		_expect(Grass.sample(mat,p) < .02, "no grass through moved cabin")
		_expect(Grass.sample(mat,Housing.home_anchor(i)) < .07, "mown home entrance")
	_expect(Walkers.DOCK.has(Walkers.CHECK_IN), "settlement actually walks past check-in")
	_expect(Walkers.DOCK[0] == Walkers.ARRIVAL and Map.PIER.has_point(Walkers.ARRIVAL), "dry pier spawn")
	for rank in range(11):
		cabin_art.set_level(rank)
		for stage in range(10):
			_expect(cabin_art.stages[stage].visible == (stage < rank), "unchanged lodging stage visibility at rank %d" % rank)
		var tourism := {"port":rank,"beach":rank,"cabins":rank}
		var places := {"statue":rank,"fountain":rank,"tower":rank}
		var solids := Harbor.obstacles({"ad":rank},tourism) + Resort.obstacles(tourism,places,rank)
		for home in range(Housing.SITES.size()):
			var completed := rank >= 2 + home*2
			var from := Housing.local_point(home,Vector2(1.45,0))
			var target := Housing.SITES[home]
			var got := Map.walk(from,target,HIGH,solids)
			_expect((got.distance_to(target) > .3) == completed,"stage collider matches art")
		_walk(Housing.STREET[0], PackedVector2Array(Housing.STREET), solids, "main street %d" % rank)
		_expect((Ferry.resident_capacity(tourism) > 0) == (rank >= Ferry.MIN_CABIN_RANK), "legacy ferry cabin gate")
		if rank < Ferry.MIN_CABIN_RANK:
			continue
		sim.which = places
		sim.occupied_sites = clampi(rank / 2,1,Housing.SITES.size())
		for resident in range(sim.occupied_sites):
			_walk(Walkers.ARRIVAL, sim._settlement(resident), solids,"settle %d at rank %d" % [resident,rank])
			for choice in range(5):
				_walk(sim._home(resident),sim._trip(resident,choice),solids,"tour %d/%d at rank %d" % [resident,choice,rank])
	# Restored residents start at the mainland addresses, not as fresh arrivals.
	world.add_child(sim)
	sim.set_population([1,4,9], {"statue":10,"fountain":10,"tower":10}, 10)
	_expect(sim.walkers.size() == 3 and Vector2(sim.walkers[0].here).is_equal_approx(Housing.home_anchor(0)),
		"existing resident roster restores at mainland houses")
	sim.set_population([1,4,9,3], {"statue":10,"fountain":10,"tower":10}, 10)
	_expect(sim.walkers.size() == 4 and Vector2(sim.walkers[-1].here).is_equal_approx(Walkers.ARRIVAL)
		and sim.walkers[-1].path.has(Walkers.CHECK_IN), "new ferry arrival starts on pier and passes check-in")
	var forest := Biomes.new()
	world.add_child(forest)
	var closest := INF
	for entry: Dictionary in forest._positions:
		if int(entry.kind) != 0:
			continue
		for p in Housing.SITES:
			closest = minf(closest,Vector2(entry.position).distance_to(p))
	_expect(closest >= 4.29 and is_finite(closest), "actual forest leaves canopy safety margin")
	print("MAINLAND_HOUSING checks=%d route_samples=%d failures=%d min_coast=%.3f max_rise=%.3f canopy_buffer=%.3f"
		% [checks,route_samples,failures,min_footprint_coast,max_footprint_rise,closest])
	quit(1 if failures else 0)

func _walk(start: Vector2,route: PackedVector2Array,solids: Array,label: String) -> void:
	for stop in route:
		var n := maxi(1,ceili(start.distance_to(stop)/.095))
		var at := start
		for j in range(1,n+1):
			var next := start.lerp(stop,float(j)/n)
			route_samples += 1
			if Map.foot_y(next) < HIGH+.04 or not Map.walk(at,next,HIGH,solids).is_equal_approx(next):
				_expect(false,"%s: blocked/wet between %s and %s" % [label,at,next])
				return
			at = next
		start = stop
	_expect(true,label)
