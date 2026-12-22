extends SceneTree
## Capture the actual island @ first-person camera height. Use a real GL display:
## CRAB_SIGN_OUTPUT=/path SCREEN_TAG=after godot --path . --resolution 960x640 \
##   --rendering-method gl_compatibility -s res://tests/crab_sign_capture.gd
const Island = preload("res://gameplay/trade_island.gd")
const Profile = preload("res://gameplay/coast_light_profile.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Capture needs actual GL rendering (not dummy headless).")
		quit(2)
		return
	var out := OS.get_environment("CRAB_SIGN_OUTPUT")
	if out.is_empty() or not DirAccess.dir_exists_absolute(out):
		printerr("Set CRAB_SIGN_OUTPUT to an existing absolute directory.")
		quit(2)
		return
	var tag := OS.get_environment("SCREEN_TAG")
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
	cam.fov = 83.0
	cam.current = true
	root.msaa_3d = Viewport.MSAA_2X
	cam.environment = island.beach_environment
	var shots := [
		["natural", Vector3(-3.92, 1.65, -1.02), Vector3(-4.76, 0.68, -2.91)],
		["close", Vector3(-4.36, 1.65, -1.78), Vector3(-4.76, 0.68, -2.91)],
		["oblique", Vector3(-2.87, 1.65, -1.64), Vector3(-4.76, 0.68, -2.91)]]
	for shot: Array in shots:
		cam.position = shot[1]
		cam.look_at(shot[2])
		for i in 4:
			await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var res := img.get_size()
		var to := out.path_join("crab_%s_%s_%sx%s.png" % [tag, shot[0], res.x, res.y])
		var e := img.save_png(to)
		if e != OK:
			printerr("Capture failed: ", e)
			quit(e)
			return
		print("Captured ", to)
	quit()
