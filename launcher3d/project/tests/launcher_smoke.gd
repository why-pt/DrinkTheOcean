extends SceneTree
# Opt-in image capture is limited to this launcher's own render viewport.
# LAUNCHER_CAPTURE_DIR must already exist; no desktop/window introspection.
var errors:=0
var checks:=0
var max_windows:=0
var root_scene:Node
func ck(value:bool,msg:String)->void:
	checks+=1
	if not value:
		printerr("FAIL: ",msg);errors+=1
func _initialize()->void:
	call_deferred("_run")
func settle()->void:
	for k in 6:await process_frame
func _run()->void:
	root_scene=(load("res://Launcher.tscn") as PackedScene).instantiate()
	root.add_child(root_scene)
	await settle()
	var ui=root_scene.get_node("Desk/FrontDesk")
	var bay=root_scene.get_node("TropicalHarbor")
	ck(ui.VERSION=="v"+String(ProjectSettings.get_setting("application/config/version")) and ui.VERSION in ui.release.text,"displayed version agrees with exported project and edition")
	ck(bay.cam.is_current() and bay.cam.projection==Camera3D.PROJECTION_ORTHOGONAL,"real 3D orthographic camera")
	ck(bay.find_children("*","MeshInstance3D",true,false).size()>100,"real mesh scene, including cast")
	ck(bay.find_child("ОригинальныйТурист",true,false)!=null and bay.find_child("ОригинальныйРыбак",true,false)!=null,"both .9 GLBs instantiated")
	for original:String in ["ОригинальныйТурист","ОригинальныйРыбак"]:
		var art:=bay.find_child(original,true,false) as Node3D
		var colors:Dictionary={}
		var triangles:=0
		for model:MeshInstance3D in art.find_children("*","MeshInstance3D",true,false):
			for surface in model.mesh.get_surface_count():
				var paint:=model.get_active_material(surface) as StandardMaterial3D
				if paint:colors[paint.albedo_color.to_html(false)]=true
				var arrays:=model.mesh.surface_get_arrays(surface)
				var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
				triangles+=indices.size()/3
		ck(colors.size()>=4 and triangles>=3000,original+" retains colored, triangulated .9 meshes")
		print("ORIGINAL MESH ",original," material_colors=",colors.size()," triangles=",triangles)
	var sign:Texture2D=load("res://assets/cashier_canvas.png")
	ck(sign.get_width()>=256 and sign.get_height()>=80,"shipping print texture imported")
	ck(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"launcher never captures the mouse")
	var start:Transform3D=bay.ferry.transform
	var water_start:=float(bay.water_material.get_shader_parameter("phase"))
	bay.reduced=false
	for i in 45: bay._process(.05)
	ck(not start.is_equal_approx(bay.ferry.transform),"ferry actually sails")
	ck(float(bay.water_material.get_shader_parameter("phase"))>water_start,"water phase advances")
	bay.reduced=true
	var hold:Transform3D=bay.ferry.transform
	var paused_water:=float(bay.water_material.get_shader_parameter("phase"))
	for i in 20:bay._process(.07)
	ck(hold.is_equal_approx(bay.ferry.transform) and is_equal_approx(paused_water,float(bay.water_material.get_shader_parameter("phase"))),"reduced motion stops geometry, camera and water")
	var out:=OS.get_environment("LAUNCHER_CAPTURE_DIR")
	var fixture:=OS.get_environment("LAUNCHER_TEST_CORE_FOLDER")
	if not fixture.is_empty():
		ck(ui._core_ready(fixture).is_empty(),"genuine pinned core available")
	ck(not ui._core_ready("res://assets").is_empty(),"missing core rejected")
	ck(not bool(ui._call_core("res://assets","not_a_command").ok),"unknown action rejected")
	for dim:Vector2i in [Vector2i(850,505),Vector2i(960,640),Vector2i(1280,720),Vector2i(1920,1080),Vector2i(1920,1200)]:
		root.size=dim
		await settle()
		var size_:Vector2=ui.size
		var desk:Rect2=ui.side.get_global_rect()
		var buttons:Array=[ui.play,ui.journal,ui.verify,ui.directory,ui.motion]
		for i in buttons.size():
			var b:Button=buttons[i]
			var rect:=b.get_global_rect()
			ck(Rect2(Vector2.ZERO,size_).grow(.5).encloses(rect),"onscreen button %s %s" % [dim,b.text])
			ck(b.get_theme_font("font").get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font_size")).x+12.<rect.size.x,"unclipped button "+b.text+" "+str(dim))
			ck(b.focus_mode==Control.FOCUS_ALL and b.get_node_or_null(b.focus_next)!=null,"keyboard chain "+b.name)
			for j in range(i+1,buttons.size()):ck(not rect.intersects(buttons[j].get_global_rect()),"no overlapping buttons")
		for c:Control in [ui.edition,ui.place,ui.title1,ui.title2,ui.story,ui.play,ui.journal,ui.verify,ui.directory,ui.status,ui.release,ui.channel]:
			ck(desk.grow(1.).encloses(c.get_global_rect()),"left panel fits "+str(c.name)+" "+str(dim))
		ck(ui.story.get_global_rect().end.y<=ui.play.position.y and ui.status.get_global_rect().end.y<=ui.release.position.y+2.,"status and story stay off buttons, story=%s play=%s status=%s release=%s"%[ui.story.get_global_rect(),ui.play.get_global_rect(),ui.status.get_global_rect(),ui.release.get_global_rect()])
		var town_center:Vector2=bay.cam.unproject_position(Vector3(0,1.0,0))
		ck(town_center.x>desk.end.x+32.,"scene focal point not behind panel")
		ck(ui.plaque.get_global_rect().position.x>desk.end.x,"island plaque outside controls")
		if out!="" and DisplayServer.get_name()!="headless" and DirAccess.dir_exists_absolute(out) and dim in [Vector2i(960,640),Vector2i(1920,1200)]:
			await RenderingServer.frame_post_draw
			var im:=root.get_texture().get_image()
			var result:=im.save_png(out.path_join("harbor-launcher-%dx%d.png"%[dim.x,dim.y]))
			ck(result==OK,"saved actual viewport")
		print("LAYOUT ",dim," virtual=",size_," desk=",desk," focus=",town_center)
	# Conservative hull envelope measured against the four-corner dock footprint.
	# Covers the bow, side and stern through one full voyage incl. turns.
	var nearest:=1000.0
	for k in 240:
		bay.phase=float(k)*TAU/(240.*.107)
		bay._animate()
		for q:Vector2 in [Vector2(-1.17,-.1),Vector2(-1.17,.1),Vector2(-.92,-.34),Vector2(-.92,.34),Vector2(.52,-.38),Vector2(.52,.38),Vector2(.94,-.27),Vector2(.94,.27),Vector2(1.22,0)]:
			var real:Vector3=bay.ferry.to_global(Vector3(q.x,.25,q.y))
			var px:=clampf(real.x,1.26,2.44);var pz:=clampf(real.z,.84,4.35)
			nearest=minf(nearest,Vector2(real.x-px,real.z-pz).length())
	ck(nearest>.08,"ferry clears pier on complete loop")
	print("LAUNCHER_SMOKE checks=",checks," errors=",errors," dock_clear=",nearest," mesh_count=",bay.find_children("*","MeshInstance3D",true,false).size()," renderer=",DisplayServer.get_name())
	quit(0 if errors==0 else 1)
