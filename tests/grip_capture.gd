extends SceneTree

const S = preload("res://network/session.gd")
const MAP = preload("res://gameplay/open_map.gd")
var vessel: Node3D
var main: Node3D
var cam: Camera3D
var out := ""
var bad := 0

func _initialize() -> void:
	call_deferred("_run")

func _still(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var rgba := root.get_texture().get_image()
	if rgba == null or rgba.save_png(out.path_join(label+".png")) != OK:
		bad += 1

func _place(xz: Vector2, look: Vector3) -> void:
	cam.global_position = Vector3(xz.x,MAP.foot_y(xz)+1.65,xz.y)
	cam.look_at(look)

func _seek(t: float) -> void:
	if vessel.has_method("_present_action") and vessel._action_kind!=0:
		vessel._action_time = clampf(t,0.0,1.0)*vessel._action_duration
		vessel.position = vessel.hand_rest_position()
		vessel.rotation_degrees = vessel._rest_angles()
		vessel._present_action(t)

func _run() -> void:
	out = OS.get_environment("GRIP_CAPTURE")
	if out.is_empty():
		quit(2)
		return
	main = load("res://Main.tscn").instantiate()
	root.add_child(main)
	var session: S = main.session
	var port := OS.get_environment("GRIP_PORT").to_int()
	if port<1:
		port = 44381
	session.open(true,"127.0.0.1",port,null,false,true,true)
	if not session.trade_mode:
		quit(3)
		return
	main.set_physics_process(false)
	main.set_process(false)
	session.set_physics_process(false)
	cam = main.view_camera
	vessel = main.trade_vessel
	for n in main.get_children():
		if n is CanvasLayer:
			n.visible = false
	root.size = Vector2i(1280,800)
	for seat in 2:
		vessel.set_crew_slot(seat)
		for tier in 10:
			vessel.set_tool_contents(tier,0,0,S.TradeRules.TOOL_CAPACITIES_ML[tier])
			_place(Vector2(-.15,-1.7),Vector3(-.25,1.10,-7.2))
			await _still("%d_%d_empty"%[seat,tier])
			vessel.set_tool_contents(tier,S.TradeRules.TOOL_CAPACITIES_ML[tier],0,S.TradeRules.TOOL_CAPACITIES_ML[tier])
			_seek(0.35)
			await _still("%d_%d_scoop"%[seat,tier])
			_seek(1.0)
			await _still("%d_%d_full"%[seat,tier])
			if tier<=1:
				for i in 12:
					_place(Vector2(-.15+.018*i,-1.7+.019*i),Vector3(-.25+.05*i,0.96,-7.2))
					await process_frame
				await _still("%d_%d_motion"%[seat,tier])
				_place(Vector2(-1.64,-.93),Vector3(-2.61,.62,-1.07))
				vessel.set_tool_contents(tier,0,0,S.TradeRules.TOOL_CAPACITIES_ML[tier])
				_seek(0.44)
				await _still("%d_%d_pour"%[seat,tier])
				_seek(1.0)
		for kit in [1,2,3]:
			_place(Vector2(-.15,-1.7),Vector3(-.25,1.10,-7.2))
			vessel.set_tool_contents(3,12000,kit,18000)
			await _still("%d_kit_%d"%[seat,kit])
	session.close("")
	print("Game world capture; Godot version ",Engine.get_version_info().string,"; project ",ProjectSettings.get_setting("application/config/version"),"; errors ",bad)
	quit(bad)
