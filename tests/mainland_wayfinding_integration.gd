extends SceneTree
# Current preview.6 gameplay, full terrain and authoritative movement geometry.
# Set MAINLAND_ROUTE_SHOTS to a dir to capture actual game frames at 960×640.
const Session = preload("res://network/session.gd")
const Island = preload("res://gameplay/trade_island.gd")
const Board = preload("res://gameplay/northland_route_board.gd")
const Stop = preload("res://gameplay/village_stop_layout.gd")
const West = preload("res://gameplay/isle_west_ring.gd")
const Walkers = preload("res://gameplay/isle_resident_walkers.gd")
const Housing = preload("res://gameplay/isle_housing_layout.gd")
const Lots = preload("res://economy/isle_build_lots.gd")
const Map = preload("res://gameplay/open_map.gd")
const Biomes = preload("res://gameplay/north_biomes.gd")
const Profile = preload("res://gameplay/coast_light_profile.gd")
const HIGH := Map.TIDE_FULL+.12
var shapes: Array
var checks := 0
var bad: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _ck(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		bad.append(why)

func _traverse(a: Vector2, dest: Vector2) -> Vector2:
	for i in ceili(a.distance_to(dest)/.071)+15:
		if a.distance_squared_to(dest)<.000036:
			break
		var b := Map.walk(a,a.move_toward(dest,.071),HIGH,shapes)
		if a.distance_squared_to(b)<.000000001:
			break
		a = b
	return a

func _route(label: String, stations: Array, both := true) -> void:
	var here: Vector2 = stations[0]
	_ck(Map.walkable(here,HIGH), "%s dry start [%s]" % [label,here])
	for target: Vector2 in stations.slice(1):
		_ck(Map.walkable(target,HIGH),"%s dry anchor %s" % [label,target])
		var there := _traverse(here,target)
		_ck(there.distance_to(target)<.023,"%s %s→%s ended at %s" % [label,here,target,there])
		if both:
			var back := _traverse(target,here)
			_ck(back.distance_to(here)<.023,"%s return %s→%s ended at %s" % [label,target,here,back])
		here = target

func _run() -> void:
	# Session movement only; no world load, sockets or save paths.
	var s := Session.new()
	s.trade_mode = true
	s.market = {"ad":10,"stall":9}
	s.tourism = {"port":10,"beach":10,"cabins":10}
	s.attractions = {"statue":10,"tower":10,"fountain":10}
	s.spicy_stall_level = 10
	s.plot_lots = [4,4,4]
	shapes = s._trade_obstacles()
	for list in [Stop.obstacles(),West.obstacles(),Board.obstacles()]:
		for shape in list:
			_ck(shapes.count(shape)==1, "shared solver sees each new authored collider once")
	# Preserve markers and plots through a real near-dock → housing walk.
	_route("harbor to mainland", Walkers.DOCK + Housing.FROM_SOUTH.slice(1))
	_route("historic neighborhood street",Housing.STREET)
	_route("wayfinding fork", [Board.APPROACH,Vector2(-7.20,32.20),Board.FORK,
		Vector2(-9.45,35.05),Board.WEST_BRANCH])
	_route("board to village", [Board.APPROACH,Vector2(-7.20,32.20),Board.FORK,Vector2(-5.28,36.57),
		Board.MAIN_BRANCH]+Housing.STREET.slice(1,4))
	_route("western spur to ring", [Board.WEST_BRANCH,Vector2(-19.1,40.62),Vector2(-25.55,45.10),
		Vector2(-30.45,47.44),West.WEST_FORK])
	for i in Housing.routes().size():
		var p: Array = Housing.routes()[i]
		_route("residential route %d" % i,p)
	# Walk both edges and around (not only straight through the center).
	_route("rest stop main aisle",Stop.APPROACH)
	for spot: Vector2 in [Vector2(5.05,40.44),Vector2(5.95,40.37),Vector2(6.84,40.44)]:
		_route("available shade", [Stop.APPROACH[0],Stop.APPROACH[1],spot])
	_route("circumnavigate awning", [Vector2(5.95,39.55),Vector2(3.63,39.55),Vector2(3.60,42.28),
		Vector2(8.04,42.28),Vector2(8.05,39.50),Vector2(5.95,39.55)])
	var block := _traverse(Stop.STANDING,Stop.to_island(Stop.BENCH))
	_ck(block.distance_to(Stop.to_island(Stop.BENCH))>.4,"bench remains solid")
	# Center/edges on both sides of the actual new route; 0.18m player is included.
	var total := 0.0
	for curve in West.sampled_paths():
		for i in curve.size()-1:
			var a := curve[i]
			var b := curve[i+1]
			var side := (b-a).normalized().orthogonal()
			total += a.distance_to(b)
			for offset: float in [-.42,0,.42]:
				var p := a+side*offset
				var q := b+side*offset
				_ck(Map.foot_y(p)>HIGH+.08 and Map.walkable(p,HIGH),"ring keeps dry margin")
				_ck(not Lots.in_reserved_footprint(p,.75),"ring respects full parcel collision")
				_ck(Map.walk(p,q,HIGH,shapes).distance_to(q)<.002,"ring forward capsule clear")
				_ck(Map.walk(q,p,HIGH,shapes).distance_to(p)<.002,"ring reverse capsule clear")
	s.free()
	var island := Island.new()
	root.add_child(island)
	island.set_process(false)
	island.update_tourism({"port":10,"beach":10,"cabins":10},10)
	island.update_inhabitants({"statue":10,"tower":10,"fountain":10},[],10,0,10)
	island.update_plot_lots([4,4,4],7)
	island.update_state(10000,10000,24,24,1,true,0,0,.12)
	var directory := island.get_node("NorthlandRouteBoard") as Node3D
	var facing := directory.global_basis.z
	var from_approach := Vector3(Board.APPROACH.x-Board.SITE.x,0,Board.APPROACH.y-Board.SITE.y).normalized()
	_ck(facing.dot(from_approach)>.999,"painted side points to travelers from the harbor")
	# Harbor travelers face +Z inland, so their screen-right is toward -X.
	var axis := (Board.FORK-Board.APPROACH).normalized()
	var viewer_right := Vector2(-axis.y,axis.x)
	_ck((Board.WEST_BRANCH-Board.FORK).dot(viewer_right)>4.0
		and (Board.MAIN_BRANCH-Board.FORK).dot(viewer_right)<-4.0,
		"panorama arrow leads to actual West Ring, not residential fork")
	_ck((Lots.CENTERS[0] as Vector2).dot(viewer_right)-Board.FORK.dot(viewer_right)>4.0,
		"west terrace follows the panorama fork")
	for index in [1,2]:
		_ck((Lots.CENTERS[index] as Vector2).dot(viewer_right)-Board.FORK.dot(viewer_right)<-4.0,
			"other building parcels follow the mainland fork")
	for shift: float in [-.35,.35]:
		_route("clear signed shoulder", [Board.APPROACH+viewer_right*shift,Board.FORK+viewer_right*shift])

	_ck(island.get_node("VillageShadedStop") != null and island.get_node("WestRingRestStops") != null,
		"all three structures present simultaneously")
	# At the first reading spot no procedural crown blocks the physical board.
	for child: Node in island.get_children():
		if child.get_script() != Biomes:
			continue
		for row: Dictionary in child._positions:
			var p: Vector2 = row.position
			_ck(not West.clears_plant(p,int(row.kind)),"west ring scenery clearance preserved")
	if OS.has_environment("MAINLAND_ROUTE_SHOTS") and DisplayServer.get_name()!="headless":
		await _photos(island)
	print("MAINLAND WAYFINDING ",checks," checks, ",bad.size()," failed; ring ",snappedf(total,.01)," m; water ",HIGH)
	for error in bad.slice(0,22):
		printerr("FAIL ",error)
	quit(0 if bad.is_empty() else 1)

func _photos(island: Node3D) -> void:
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	Profile.configure_sun(sun)
	sun.shadow_enabled = true
	island.update_sun(sun.global_basis.z)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	cam.environment = island.beach_environment
	root.msaa_3d = Viewport.MSAA_2X
	var out := OS.get_environment("MAINLAND_ROUTE_SHOTS")
	for shot: Array in [
		["01_directory_from_harbor.png",Vector2(-7.37,30.36), Vector2(-6.39,33.63),1.65,1.22,71.0],
		["02_village_at_maximum.png",Vector2(4.10,37.83),Stop.AT+Vector2(.44,0),1.65,1.20,69.0],
		["03_west_ring_lookout.png", Vector2(-49.94,54.85), Vector2(-52.67,55.80),1.65,.91,72.0],
		["04_west_ring_grove.png", Vector2(-26.75,72.08),West.GROVE+Vector2(-.37,.22),1.65,1.18,68.0],
	]:
		var position: Vector2 = shot[1]
		var at: Vector2 = shot[2]
		cam.position = Vector3(position.x,Map.ground_y(position)+float(shot[3]),position.y)
		cam.fov = float(shot[5])
		cam.look_at(Vector3(at.x,Map.ground_y(at)+float(shot[4]),at.y))
		for i in 5:
			await RenderingServer.frame_post_draw
		var path := out.path_join(shot[0])
		_ck(root.get_texture().get_image().save_png(path)==OK, "captured "+path)
		print("SHOT ",path)
