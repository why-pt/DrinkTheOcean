extends SceneTree
const Board=preload("res://gameplay/northland_route_board.gd")
const S=preload("res://network/session.gd")
const Map=preload("res://gameplay/open_map.gd")
func _initialize()->void:
	call_deferred("run")
func run()->void:
	var out:=OS.get_environment("BOARD_CAPTURE")
	if out.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	RenderingServer.render_loop_enabled=false
	var main=load("res://Main.tscn").instantiate()
	root.add_child(main)
	var s:S=main.session
	s.open(true,"127.0.0.1",45386,null,false,true,true)
	main.set_physics_process(false)
	s.set_physics_process(false)
	if s.peer==null or not main.trade_active:quit(3);return
	s.positions[1]=Board.APPROACH
	main._refresh()
	if not main.trade_island.has_node(String(Board.TITLE)):
		printerr("No board mounted from TradeIsland _ready")
		quit(4);return
	for node in main.get_children():
		if node is CanvasLayer:node.visible=false
	var camera:Camera3D=main.view_camera
	camera.fov=83
	camera.current=true
	RenderingServer.render_loop_enabled=true
	var facing:Vector2=(Board.APPROACH-Board.SITE).normalized()
	await shot(camera,Board.APPROACH+Vector2(-.2,-.54),out+"/northland-board-approach.png")
	await shot(camera,Board.SITE+facing*2.15,out+"/northland-board-reading.png")
	s.close("")
	print("ROUTE BOARD LIVE CAPTURE PASS")
	quit()
func shot(camera:Camera3D,at:Vector2,path:String)->void:
	camera.global_position=Vector3(at.x,Map.foot_y(at)+1.65,at.y)
	camera.look_at(Vector3(Board.SITE.x,Map.ground_y(Board.SITE)+Board.CENTER_Y,Board.SITE.y))
	for frame in 2:await process_frame
	await RenderingServer.frame_post_draw
	print("PHOTO ",path," result ",root.get_texture().get_image().save_png(path))
