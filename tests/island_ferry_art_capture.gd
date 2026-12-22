extends SceneTree
const Ferry = preload("res://economy/isle_resident_ferry.gd")
const Cycle = preload("res://economy/isle_ferry_cycle.gd")
const Island = preload("res://gameplay/trade_island.gd")
const Profile = preload("res://gameplay/coast_light_profile.gd")
const Map = preload("res://gameplay/open_map.gd")
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	var out := OS.get_environment("FERRY_CAPTURE")
	var island := Island.new()
	root.add_child(island)
	island.set_process(false)
	var sun := DirectionalLight3D.new()
	Profile.configure_sun(sun)
	sun.shadow_enabled = true
	root.add_child(sun)
	island.update_sun(sun.global_basis.z)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 52.0
	cam.current = true
	cam.environment = island.beach_environment
	root.msaa_3d = Viewport.MSAA_2X
	var profile := OS.has_environment("FERRY_PROFILE_ONLY")
	for rank in ([10] if profile else [0,3,7,10]):
		var town := {"port": mini(10, rank+1), "beach": 0, "cabins": 10}
		var passengers := []
		for i in Ferry.SEAT_COUNTS[rank]:
			passengers.append({"id":i,"style":i%10})
		island.update_tourism(town,0)
		island.update_inhabitants({},[],rank,0,0)
		island.update_ferry_snapshot({"phase":Cycle.AT_BERTH, "left_ms":4500, "total_ms":4800,
			"trip":1, "boat":passengers, "checkin":[]},[])
		cam.position = Vector3(6.8, 2.45, -11.2) if profile else Vector3(6.6, 3.65, -3.30)
		cam.look_at(Vector3(2.57, 0.63, -7.52) if profile else Vector3(2.42, 0.64, -6.8))
		for tick in 5:
			await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var e := img.save_png(out.path_join("ferry-rank%02d%s.png" % [rank, "-profile" if profile else ""]))
		if e != OK:
			quit(e)
			return
	print("FERRY CAPTURE PASS ",out)
	quit()
