extends SceneTree
## Compares actual Main with original primitives and the optional imported GLB.
## Use -- --captures=/path only on a rendered engine, with separate QA profile.
const S = preload("res://network/session.gd")
const W = S.Washer
const View = preload("res://gameplay/washer/washer_view.gd")
var checks := 0
var bad := 0
var records: Dictionary = {}
var gallery := ""

func _initialize() -> void:
	run.call_deferred()

func ck(ok: bool, tag: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		printerr("FAIL ",tag)

func near(a: Vector3,b: Vector3, tolerance := .0001) -> bool:
	return a.distance_to(b) <= tolerance

func shoot(tag: String) -> void:
	if gallery.is_empty(): return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	ck(not image.is_empty() and image.save_png(gallery.path_join(tag+".png"))==OK,"capture "+tag)

func visit(main, at: Vector2, target: Vector3, day_ms: int) -> void:
	var s: S = main.session
	s.positions[1]=at
	s.feet_y.clear()
	s._day_clock.start_host(day_ms)
	main._refresh()
	main._day_lighting.update(main.trade_island,main.main_sun,s.visual_day_ms(),s.thirst_weather,0.0,true)
	main.view_camera.global_position=Vector3(at.x,s.actor_foot_y(1)+1.65,at.y)
	main.view_camera.look_at(target)
	main._tick_register_washer(at,0.01,true,false)

func press_q(main, at: Vector2) -> void:
	if gallery.is_empty():
		main._tick_register_washer(at,.12,true,true)
		main._tick_register_washer(at,.01,true,false)
		return
	main.yaw = main.view_camera.rotation.y
	main.pitch = main.view_camera.rotation.x
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# The key is injected into this isolated game's real Input singleton only.
	# Check the actual physical-key state before calling Main's normal physics tick.
	var event := InputEventKey.new()
	event.physical_keycode=KEY_Q
	event.keycode=KEY_Q
	event.pressed=true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	ck(Input.is_physical_key_pressed(KEY_Q),"real physical Q state")
	ck(root.has_focus() and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and not main.lobby.visible,"live window normal input gate")
	main._physics_process(.12)
	event=InputEventKey.new();event.physical_keycode=KEY_Q;event.keycode=KEY_Q;event.pressed=false
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	ck(not Input.is_physical_key_pressed(KEY_Q),"physical Q released")
	main._physics_process(.01)

func run() -> void:
	if not String(ProjectSettings.get_setting("application/config/name", "")).begins_with("DTO_WashQA_"):
		printerr("Run only with an isolated user profile.")
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="): gallery=arg.trim_prefix("--captures=")
	if not gallery.is_empty():
		if DisplayServer.get_name()=="headless":
			printerr("Capture requires actual rendering.")
			quit(2)
			return
		DirAccess.make_dir_recursive_absolute(gallery)
	var start_port := OS.get_environment("EVREI_TEST_PORT").to_int()
	if start_port <= 0: start_port=43836
	for imported in [false,true]:
		var label := "blender" if imported else "primitive"
		var m = load("res://Main.tscn").instantiate()
		m.washer_view.use_imported_mount=imported
		root.add_child(m)
		var s: S=m.session
		var v: View=m.washer_view
		s.open(true,"127.0.0.1",start_port+int(imported),null,false,true,true)
		m.set_physics_process(false)
		s.set_physics_process(false)
		if not gallery.is_empty():
			await process_frame
			await process_frame
		ck(s.washer_available(),label+" active game")
		ck((v._mount!=null)==imported,label+" selected correct art, no silent fallback")
		var floor_at := Vector3(W.STATION.x,S.OpenMap.ground_y(W.STATION),W.STATION.y)
		ck(near(v._lance.global_position,v._hinge),label+" hinge unchanged")
		ck(near(v._hose_endpoint,floor_at+Vector3(-.11,.16,-.02)),label+" station hose endpoint unchanged")
		ck(near(v._hose_socket,View.TankDressing.site()+Vector3(.23,.214,.64)),label+" lower tank tap unchanged")
		if imported:
			var body := v._mount.find_child("WasherBaseMesh",true,false) as MeshInstance3D
			var lance := v._mount.find_child("WasherLanceMesh",true,false) as MeshInstance3D
			ck(body!=null and lance!=null and v._lance.is_ancestor_of(lance),"two actual imported articulated meshes")
			if body!=null and lance!=null:
				var b := body.get_aabb()
				var l := lance.get_aabb()
				ck(absf(b.position.y)<.00001 and b.size.x<.274 and b.size.z<.26,"original size and contact with ground")
				ck(absf(l.position.z+.36)<.00001,"physical nozzle ends at original stream source")
				ck(b.has_point(body.to_local(v._hose_endpoint)),"physical hose endpoint inside imported coupling bounds")
				ck(body.mesh.get_surface_count()==5 and lance.mesh.get_surface_count()==5,"all material surfaces")
				var tris := 0
				for mesh: MeshInstance3D in [body,lance]:
					for i in mesh.mesh.get_surface_count():
						var ar: Array=mesh.mesh.surface_get_arrays(i)
						tris+=floori(float(ar[Mesh.ARRAY_INDEX].size() if ar[Mesh.ARRAY_INDEX].size()>0 else ar[Mesh.ARRAY_VERTEX].size())/3.0)
				ck(tris==4384,"exact original GLB triangle count")
			ck(v._mount.find_children("*","CollisionObject3D",true,false).is_empty(),"zero added collision bodies")
		s._change_trade_ocean_used(6000)
		s.tank_units=6000
		s.market_pipe_ready_ml=6000
		var at: Vector2=W.STATION+Vector2(-.8,.46)
		ck(W.at_station(at),label+" stand in operator zone")
		var aims:Array=[]
		var stock_before:=s.tank_units
		var ocean_before:=s.ocean_used_ml
		var quote_before:=s.trade_quote_ml()
		for site in [2,1,0]:
			s.washer.restore([site*3+1,120000])
			var hit: Vector3=v._frame+View.PADS[site]+Vector3.UP*.004
			visit(m,at,hit,43200000)
			if site==2: await shoot(label+"-day-idle")
			press_q(m,at)
			ck(s.washer.target==site and v._jet.visible,label+" Q selects real stain #"+str(site))
			ck(near(v._nozzle,v._lance.to_global(Vector3(0,0,-.36))),label+" true articulated nozzle")
			var axis:=v._jet.transform.basis.y*.5
			var center:=v._jet.global_position
			ck(near(center+axis,v._nozzle) and near(center-axis,hit),label+" stream nozzle and target coincide #"+str(site))
			ck(s.washer.layers==site*3,label+" actual mark cleans one layer")
			aims.append([v._nozzle,center,axis])
			if site==2: await shoot(label+"-day-spray")
			if site==0:
				visit(m,at,hit,82800000)
				await shoot(label+"-night-spray")
			s.washer.tick_host(.55)
			m._tick_register_washer(at,.01,true,false)
			ck(not v._jet.visible,label+" effect expires")
		ck(s.tank_units==stock_before-90 and s.ocean_used_ml==ocean_before and s.trade_quote_ml()==quote_before,label+" stock/ocean/price unchanged by art toggle")
		records[label]=aims
		s.close("")
		m.queue_free()
		await process_frame
	var a:Array=records.get("primitive",[])
	var b:Array=records.get("blender",[])
	ck(a.size()==3 and b.size()==3,"comparison covers every stain")
	if a.size()==3 and b.size()==3:
		for i in 3:
			for j in 3:
				ck(near(a[i][j],b[i][j]),"equal baseline and imported beam geometry")
	print("WASHER BLENDER ",checks-bad,"/",checks)
	quit(1 if bad>0 else 0)
