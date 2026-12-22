extends SceneTree
# Native keyboard/input + actual Main and Session. Only tidal presets and owned kit
# are fixture setup; walking, jumping, filling and pouring use normal controls.
const S=preload("res://network/session.gd")
const Shore=S.ShoreIntake
const Map=preload("res://gameplay/open_map.gd")
const Gear=preload("res://economy/isle_scoop_gear.gd")
const Ocean=preload("res://economy/ocean_volume.gd")
var main:Node
var s:S
var errors:=0
var gallery:=""
func _initialize()->void:
	call_deferred("run")
func ck(ok:bool,what:String)->void:
	if not ok:
		errors+=1;printerr("FAIL: ",what)
func key(code:int)->void:
	var press:=InputEventKey.new()
	press.physical_keycode=code;press.keycode=code;press.pressed=true
	root.push_input(press)
	var release:=press.duplicate() as InputEventKey
	release.pressed=false
	root.push_input(release)
func held(code:int,state:bool)->void:
	var evt:=InputEventKey.new()
	evt.physical_keycode=code;evt.keycode=code;evt.pressed=state
	Input.parse_input_event(evt)
	Input.flush_buffered_events()
func place(pos:Vector2)->void:
	s.positions[1]=pos
	s.feet_y.erase(1)
	s._vertical_speed.erase(1)
	main._refresh()
func edge(gap:=.27)->Vector2:
	return Shore.edge_at_x(Shore.CENTER_X,s._local_water_surface())+Vector2(0,gap)
func walk_path(targets:Array[Vector2])->void:
	held(KEY_W,true)
	ck(Input.is_physical_key_pressed(KEY_W),"native W state tracked")
	for target in targets:
		for i in 150:
			var at:Vector2=s.positions[1]
			var off:=target-at
			if off.length()<.075:
				break
			main.yaw=atan2(-off.x,-off.y)
			main._physics_process(1.0/60)
			s._move_trade_actor(1,s.directions.get(1,Vector2.ZERO),1.0/60,s._local_water_surface())
		ck(Vector2(s.positions[1]).distance_to(target)<.09,"keyboard path reaches %s; at %s"%[target,s.positions[1]])
	held(KEY_W,false)
	main._physics_process(1.0/60)
	main._refresh()
func capture(name:String, target:Vector3)->void:
	if gallery.is_empty():return
	main.view_camera.look_at(target)
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	var filename=gallery.path_join(name+".png")
	ck(root.get_texture().get_image().save_png(filename)==OK,"shot %s"%name)
	RenderingServer.render_loop_enabled=false
func shared_surface_matches() -> bool:
	var sea:MeshInstance3D=main.trade_island.sea
	var sheet:=sea.mesh as PlaneMesh
	return absf(sea.global_position.y+sheet.center_offset.y-s._local_water_surface())<.002
func point()->Vector3:
	var geo:=s.trade_intake_probe(s.positions[1],0)
	if geo.ok:return geo.target
	var p:=edge()
	return Vector3(p.x,s._local_water_surface(),p.y-.27)
func _unfreeze_air()->void:
	for tick in 96:
		s._move_trade_actor(1,Vector2.ZERO,1.0/60,s._local_water_surface())
		if not s.actor_airborne(1):break
	main._refresh()
func run()->void:
	if DisplayServer.get_name()=="headless":
		print("SKIP needs native keyboard/3D capture")
		quit()
		return
	gallery=OS.get_environment("SHORE_LIVE_CAPTURE")
	if not gallery.is_empty():RenderingServer.render_loop_enabled=false
	main=load("res://Main.tscn").instantiate()
	root.add_child(main)
	s=main.session
	s.open(true,"127.0.0.1",int(OS.get_environment("EVREI_TEST_PORT")),null,false,true,true)
	await process_frame
	main.set_physics_process(false)
	s.set_physics_process(false)
	if s.peer==null or not main.trade_active:quit(3);return
	var spawn:Vector2=s.positions[1]
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	s.island_tide_mm=120
	place(S.DRINK_AT)
	key(KEY_E)
	await process_frame
	ck(s.cargo[0]==0 and s.ocean_used_ml==0 and not main.trade_hud._prompt.text.begins_with("E"),"old dry beach: no prompt and no E fill")
	ck(main.trade_island.has_node("OceanShoreWaymark"),"actual playable world mounts the shore marker")
	place(spawn)
	walk_path([Vector2(-1.55,-1.40),Vector2(-2.34,-2.48),Vector2(-3.64,-2.90),Vector2(-3.64,-3.43),edge()])
	var high_point:Vector2=s.positions[1]
	ck(shared_surface_matches(),"visible high water is same level that gate uses")
	ck(s.trade_can_draw_at(high_point,0) and main.trade_hud._prompt.text.contains("Зачерпнуть у кромки"),"walking reaches wet shore and E prompt")
	key(KEY_ESCAPE)
	await process_frame
	key(KEY_E)
	await process_frame
	ck(main.session_panel_open and s.cargo[0]==0,"menu suppresses normal E dispatch")
	key(KEY_ESCAPE)
	await process_frame
	key(KEY_SPACE)
	await process_frame
	key(KEY_E)
	await process_frame
	ck(s.actor_airborne(1) and s.cargo[0]==0,"jumping near water cannot take it")
	_unfreeze_air()
	ck(not s.actor_airborne(1),"actor lands using actual gravity/movement")
	await capture("intake-real-key-prompt",point())
	key(KEY_E)
	await process_frame
	ck(s.cargo[0]==500 and s.ocean_used_ml==500 and s.tank_units==0,"first coconut collects exactly 0.5 L")
	key(KEY_E)
	await process_frame
	ck(s.cargo[0]==500 and s.ocean_used_ml==500,"full repeat cannot debit ocean again")
	walk_path([Vector2(-3.64,-3.43),Vector2(-3.64,-2.90),Vector2(-2.34,-2.48),Vector2(-1.86,-1.75),Vector2(-1.79,-.56)])
	key(KEY_E)
	await process_frame
	ck(s.cargo[0]==0 and s.tank_units==500 and s.ocean_used_ml==500,"normal keyboard walk and pour preserves ocean debit and bucket cargo")
	s.ocean_used_km3=int(float(Ocean.TOTAL_KM3)*.95)
	s.ocean_used_ml=0
	s.island_tide_mm=0
	s._sync_trade_ocean_preview()
	var low_edge:=edge()
	ck(high_point.distance_to(low_edge)>1.70,"same authoritative surface recedes")
	place(high_point)
	ck(shared_surface_matches(),"visible receded water is same level that gate uses")
	key(KEY_E)
	await process_frame
	ck(s.cargo[0]==0 and main.trade_hud._prompt.text.contains("мокрой кромке"),"old high-tide point turns dry and warns instead of spending water")
	s.buckets[0]=true
	s.trade_tool_tiers[0]=2
	s.scoop_masks[0]=Gear.bit(Gear.HOSE)
	s.scoop_equipped[0]=Gear.HOSE
	walk_path([edge(.86)])
	ck(main.trade_hud._prompt.text.contains("шлангом"),"hose has differentiated valid shore prompt")
	key(KEY_E)
	await process_frame
	ck(s.cargo[0]==8000 and s.ocean_used_ml==8000 and s.tank_units==500,"normal E at the lower shoreline fills actual hose's existing canister capacity")
	if not gallery.is_empty():
		await capture("intake-real-hose",point())
	s.close("")
	s.open(true,"127.0.0.1",int(OS.get_environment("EVREI_TEST_SECOND_PORT")),null,false,false,true)
	s.set_physics_process(false)
	place(S.DRINK_AT)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	var old_water:=s.water
	key(KEY_E)
	await process_frame
	ck(not s.trade_mode and s.water<old_water,"Classic freshwater input keeps the legacy drink anchor")
	s.close("")
	print("LIVE SHORE MAIN KEYS ", "PASS" if errors==0 else "FAIL", " - ",errors)
	quit(errors)
