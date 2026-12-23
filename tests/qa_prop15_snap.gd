extends SceneTree
const S=preload("res://network/session.gd")
const MAP=preload("res://gameplay/open_map.gd")
func _initialize()->void: call_deferred("_run")
func _run()->void:
	var m=load("res://Main.tscn").instantiate()
	root.add_child(m);var s:S=m.session
	s.open(true,"127.0.0.1",OS.get_environment("GRIP_PORT").to_int(),null,false,true,true)
	if not s.trade_mode:quit(3);return
	m.set_physics_process(false);m.set_process(false);s.set_physics_process(false)
	var v=m.trade_vessel;var c=m.view_camera
	for n in m.get_children():
		if n is CanvasLayer:n.visible=false
	root.size=Vector2i(1280,800)
	var at:=Vector2(-.15,-1.7)
	c.global_position=Vector3(at.x,MAP.foot_y(at)+1.65,at.y)
	c.look_at(Vector3(-.25,1.10,-7.2))
	var dst:=OS.get_environment("GRIP_CAPTURE")
	for seat in 2:
		v.set_crew_slot(seat);m.pocket_compass.set_crew_slot(seat)
		for item in 14:
			v.set_tool_contents(item if item<10 else 3, 0, (item-9) if item>=10 and item<=12 else 0)
			v.visible=item!=13
			m.pocket_compass.set_equipped(item==13)
			await process_frame
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_png(dst.path_join("seat%d_item%02d.png"%[seat,item]))!=OK:quit(4);return
	s.close("");print("ACTUAL MAIN 28 SCREENSHOTS");quit(0)
