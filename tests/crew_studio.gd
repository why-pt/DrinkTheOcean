extends SceneTree
const Hero=preload("res://gameplay/trade_avatar.gd")
const Vessel=preload("res://gameplay/trade_vessel.gd")
func _initialize()->void: call_deferred("shoot")
func paint(hex:String)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=Color(hex);m.roughness=0.90
	return m
func shoot()->void:
	var stage:=Node3D.new();root.add_child(stage)
	var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("#658d91")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#f5f1e4");env.ambient_light_energy=0.37
	env.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	var w:=WorldEnvironment.new();w.environment=env;stage.add_child(w)
	var sun:=DirectionalLight3D.new();stage.add_child(sun);sun.rotation_degrees=Vector3(-44,-150,0);sun.shadow_enabled=true;sun.light_energy=0.77;sun.light_color=Color("#fff4e8")
	var rim:=DirectionalLight3D.new();stage.add_child(rim);rim.rotation_degrees=Vector3(-35,15,0);rim.light_energy=.20;rim.light_color=Color("#d2edff")
	var floor_mesh:=BoxMesh.new();floor_mesh.size=Vector3(70,.08,70)
	var bg:=MeshInstance3D.new();bg.mesh=floor_mesh;bg.material_override=paint("#667e78");bg.position.y=-.04;stage.add_child(bg)
	var a:=Hero.new();stage.add_child(a);a.set_crew_slot(0);a.position.x=.66;a.rotation.y=.15
	var b:=Hero.new();stage.add_child(b);b.set_crew_slot(1);b.position.x=-.66;b.rotation.y=-.14
	var cam:=Camera3D.new();stage.add_child(cam);cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=2.24
	cam.position=Vector3(0,1.76,-4.75);cam.look_at(Vector3(0,.92,0));cam.current=true
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	print("studio ", img.save_png(OS.get_environment("CREW_CAPTURE")+"/crew-studio.png"))
	if OS.has_environment("CAPTURE_HANDS"):
		cam.projection=Camera3D.PROJECTION_PERSPECTIVE;cam.fov=75;cam.position=Vector3(-.72,1.60,-1.7);cam.look_at(Vector3(.5,1.20,.2))
		var v:=Vessel.new();cam.add_child(v)
		v.set_crew_slot(0);v.set_tool_contents(0,240)
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		print("hands ", root.get_texture().get_image().save_png(OS.get_environment("CREW_CAPTURE")+"/crew-firstperson.png"))
		v.set_crew_slot(1);v.set_tool_contents(1,1500)
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		print("hands ", root.get_texture().get_image().save_png(OS.get_environment("CREW_CAPTURE")+"/crew-bucket.png"))
	quit()
