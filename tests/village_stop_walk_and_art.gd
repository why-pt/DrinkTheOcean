extends SceneTree
## Regression plus optional live GL shot at the actual first-person eye height.
const Island = preload("res://gameplay/trade_island.gd")
const Profile = preload("res://gameplay/coast_light_profile.gd")
const Layout = preload("res://gameplay/village_stop_layout.gd")
const Housing = preload("res://gameplay/isle_housing_layout.gd")
const Plots = preload("res://economy/isle_build_lots.gd")
const Map = preload("res://gameplay/open_map.gd")
const Props = preload("res://gameplay/resort_obstacles.gd")
const Biomes = preload("res://gameplay/north_biomes.gd")
const Grass = preload("res://gameplay/isle_grass_cover.gd")
var failures := []
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func _expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)

func _traverse(origin: Vector2, dest: Vector2, shapes: Array) -> Vector2:
	var here := origin
	for i in ceili(dest.distance_to(origin)/.052)+10:
		if here.distance_squared_to(dest) < .00004:
			break
		var candidate := here.move_toward(dest,.052)
		here = Map.walk(here,candidate,Map.TIDE_FULL,shapes)
	return here

func _run() -> void:
	var island := Island.new()
	root.add_child(island)
	island.set_process(false)
	island.update_tourism({"port":10,"beach":6,"cabins":10},0)
	island.update_plot_lots([2,3,4],7)
	var stop := island.get_node("VillageShadedStop") as Node3D
	var batched := stop.get_node("StopBatchedGeometry") as MeshInstance3D
	var frame := batched.mesh as ArrayMesh
	var box := frame.get_aabb()
	_expect(frame.get_surface_count()==1,"all static structure is one material batch")
	_expect(stop.find_children("*","MeshInstance3D",true,false).size()==4,"only frame, 2 printed faces, and pennant draw")
	_expect(stop.find_children("*","Light3D",true,false).is_empty(),"no extra local lights")
	_expect(frame.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()<10500,"bounded beveled geometry")
	var sign := stop.get_node("FerryNotice") as Label3D
	_expect(sign.text.begins_with("РАСПИСАНИЕ ПАРОМА") and sign.text.contains("Время уточняйте в порту")
		and sign.layers==0,"informational static print, no invented gameplay timetable")
	_expect(stop.get_node("VillageName/PrintedEnamel") is MeshInstance3D,"name painted to solid sign")
	var ground_low := INF
	var ground_high := -INF
	for x: float in [-1.6,-1.2,-.8,-.4,0,.4,.8,1.2,1.6]:
		for z in [-.94,-.6,-.3,0,.3,.60,.94]:
			var p := Layout.to_island(Vector2(x,z))
			var ground := Map.ground_y(p)
			ground_low = minf(ground_low,ground)
			ground_high = maxf(ground_high,ground)
			_expect(Map.walkable(p),"shelter remains on dry walkable earth")
			_expect(not Plots.in_reserved_footprint(p,1.0),"does not consume development parcels")
			for home in Housing.SITES:
				_expect(p.distance_to(home)>2.35,"roof and bench clear inhabited cottages")
	_expect(ground_high-ground_low<.22,"level supports and porch access")
	var turf := Grass.build()
	_expect(Grass.sample(turf,Layout.STANDING)<.12,"no rogue grass inside porch")
	for blades: Node in island.get_children():
		if blades.get_script() != Biomes:
			continue
		for e in blades._positions:
			var p: Vector2 = e.position
			_expect(p.distance_to(Layout.AT)>1.72,"canopy excludes biome objects")
	var shapes := Props.obstacles({"cabins": 10},{},0)
	var here := Layout.APPROACH[0]
	for p in Layout.APPROACH:
		here = _traverse(here,p,shapes)
		_expect(here.distance_to(p)<.026,"open shoulder-to-shade approach "+str(p))
	for shade: Vector2 in [Vector2(5.05,40.44),Vector2(5.95,40.37),Vector2(6.84,40.44)]:
		var lookout := _traverse(Vector2(5.95,39.55),shade,shapes)
		_expect(lookout.distance_to(shade)<.026 and Map.walkable(shade),"NPC and player capsule fit under shade")
	var bench := Layout.to_island(Layout.BENCH)
	var past := _traverse(Layout.STANDING,bench,shapes)
	_expect(past.distance_to(bench)>.40,"bench physical to movement solver, not walk-through")
	for path in Housing.routes():
		for i in path.size()-1:
			var end: Vector2 = path[i+1]
			var from: Vector2 = path[i]
			var with_stop := _traverse(from,end,shapes)
			var without := _traverse(from,end,shapes.filter(func(shape): return not Layout.obstacles().has(shape)))
			_expect(with_stop.distance_to(without)<.011,"existing residential routes unchanged")
	var verts: int = frame.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
	print("VILLAGE STOP checks=", checks, " failed=", failures.size(), " vertices=", verts,
		" one static batch + two notices + one GPU pennant; terrain range ", ground_low, "..",ground_high, " AABB ",box)
	for failure in failures.slice(0,16):
		printerr(failure)
	if DisplayServer.get_name() != "headless" and OS.has_environment("VILLAGE_STOP_OUT"):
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
		var natural := Vector2(4.10,37.83)
		var near_stop := Vector2(5.36,39.12)
		for shot in [["village_stop_approach.png",natural,69.0],["village_stop_notice.png",near_stop,65.0]]:
			var pos: Vector2 = shot[1]
			cam.fov = float(shot[2])
			cam.position = Vector3(pos.x,Map.ground_y(pos)+1.65,pos.y)
			cam.look_at(Vector3(Layout.AT.x+.40,Map.ground_y(Layout.AT)+1.20,Layout.AT.y))
			for i in 5:
				await RenderingServer.frame_post_draw
			var path := OS.get_environment("VILLAGE_STOP_OUT").path_join(shot[0])
			_expect(root.get_texture().get_image().save_png(path)==OK, "captured "+path)
			print(path," draw calls ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	quit(0 if failures.is_empty() else 1)
