extends SceneTree
# Main.tscn and the real session: existing key path, not calls to a mock panel.
const S=preload("res://network/session.gd")
const Lots=preload("res://economy/isle_build_lots.gd")
var failures:=PackedStringArray()
func _initialize()->void:
	call_deferred("run")
func ck(ok:bool,what:String)->void:
	if not ok:
		failures.append(what)
		printerr("FAIL: ",what)
func key(code:int, release:bool=true)->void:
	var evt:=InputEventKey.new()
	evt.physical_keycode=code
	evt.keycode=code
	evt.pressed=true
	root.push_input(evt)
	if release:
		var up:=evt.duplicate() as InputEventKey
		up.pressed=false
		root.push_input(up)
func run()->void:
	if DisplayServer.get_name()=="headless":
		print("SKIP: Main keyboard/captured-mouse fixture needs a native display")
		quit(0)
		return
	var gallery:=OS.get_environment("PLOT_MAIN_CAPTURES")
	if not gallery.is_empty():
		RenderingServer.render_loop_enabled=false
	var main=load("res://Main.tscn").instantiate()
	root.add_child(main)
	var s:S=main.session
	var port:=int(OS.get_environment("EVREI_TEST_PORT"))
	if port<=0:port=45375
	s.open(true,"127.0.0.1",port,null,false,true,true)
	await process_frame
	s.set_physics_process(false)
	main.set_physics_process(false)
	if s.peer==null or not main.trade_active:
		printerr("Cannot open trade world")
		quit(2)
		return
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	print("MAIN WINDOW ",DisplayServer.get_name()," capture=",Input.mouse_mode," focus=",root.has_focus())
	var u:Control=main.plot_panel
	var world_art:Node3D=main.trade_island.mainland_lot_layer
	var plot:=world_art.get_node("Plot01")
	var other:=world_art.get_node("Plot02")
	s.tokens=116*S.TradeRules.SUBUNITS_PER_TOKEN
	s.positions[1]=Lots.STATIONS[0]
	main._refresh()
	ck(main.trade_hud.visible and plot.get_node("NativeBrush").visible,"in-world wild lot")
	key(KEY_E)
	await process_frame
	ck(u.visible and u.plot_id()==0 and u._actions.is_empty(),"E at unsurveyed sign opens explanation, no payable action")
	ck(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE and not main.crosshair.visible and not main.session_panel_open,"modal capture release and HUD masking")
	key(KEY_E)
	key(KEY_F)
	key(KEY_T)
	await process_frame
	ck(u.visible and not main.scientist_open and s.plot_lots==[0,0,0],"E/F/T don't reach world while open")
	key(KEY_ESCAPE)
	await process_frame
	ck(not u.visible and not main.session_panel_open and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"one ESC closes only plot and recaptures")
	s.buckets[0]=true
	s.trade_tool_tiers[0]=1
	s.positions[1]=Lots.survey_point(0)
	main._refresh()
	key(KEY_V)
	await process_frame
	ck(Lots.surveyed(0,s.survey_mask),"existing V geodesic survey unlocks lot")
	s.positions[1]=Lots.STATIONS[0]
	main._refresh()
	var previous:=s.tokens
	key(KEY_E)
	await process_frame
	ck(u.visible and u._actions.has(0),"surveyed E opens real clear control")
	if not u._actions.has(0):
		quit(3)
		return
	u._actions[0].grab_focus()
	key(KEY_ENTER)
	await process_frame
	ck(u._actions.has("send") and s.tokens==previous,"first keyboard selection spends nothing")
	key(KEY_ESCAPE)
	await process_frame
	ck(u.visible and u._draft.is_empty() and u._actions.has(0),"Escape cancels confirmation first")
	u._actions[0].grab_focus()
	key(KEY_ENTER)
	await process_frame
	if not u._actions.has("send"):
		quit(4)
		return
	u._actions.send.grab_focus()
	key(KEY_ENTER)
	await process_frame
	ck(s.plot_lots==[1,0,0] and s.tokens==previous-8*S.TradeRules.SUBUNITS_PER_TOKEN and u._actions.size()==3,"confirmed keyboard clear commits exactly 8")
	ck(plot.get_node("ClearedPad").visible and not plot.get_node("NativeBrush").visible and other.get_node("NativeBrush").visible,"only chosen lot cleared visibly")
	if not gallery.is_empty():
		place_camera(main,s,0)
		RenderingServer.render_loop_enabled=true
		await snap(gallery+"/mainland-lot-menu.png")
		RenderingServer.render_loop_enabled=false
	s.directions[1]=Vector2(1,0)
	key(KEY_W,false)
	main._physics_process(1.0/60)
	ck(Vector2(s.directions[1])==Vector2.ZERO,"movement sends stop while menu open")
	var release:=InputEventKey.new()
	release.physical_keycode=KEY_W;release.keycode=KEY_W;release.pressed=false
	root.push_input(release)
	u._actions[2].grab_focus()
	key(KEY_ENTER)
	await process_frame
	ck(u._actions.has("send"),"real cafe draft opens")
	s.positions[1]=Vector2(Lots.STATIONS[0])+Vector2(0,4)
	main._refresh()
	ck(u._draft.is_empty() and u._actions[2].disabled and s.plot_lots==[1,0,0],"moving away invalidates draft and blocks submission")
	s.positions[1]=Lots.STATIONS[0]
	main._refresh()
	ck(not u._actions[2].disabled,"return refreshes current quote")
	u._actions[2].grab_focus()
	key(KEY_ENTER)
	await process_frame
	if not u._actions.has("send"):
		quit(5)
		return
	u._actions.send.grab_focus()
	key(KEY_ENTER)
	await process_frame
	ck(s.plot_lots==[3,0,0] and s.tokens==previous-53*S.TradeRules.SUBUNITS_PER_TOKEN,"keyboard cafe built at approved single price")
	ck(plot.get_node("CompletedBuilding").get_child_count()>0 and other.get_node("CompletedBuilding").get_child_count()==0,"physical building appears via actual Main authority refresh")
	key(KEY_ESCAPE)
	await process_frame
	if not gallery.is_empty():
		place_camera(main,s,0)
		RenderingServer.render_loop_enabled=true
		await snap(gallery+"/mainland-lot-cafe.png")
		RenderingServer.render_loop_enabled=false
	s.positions[1]=S.Balance.TRADE_REGISTER
	s.register_tokens=3*S.TradeRules.SUBUNITS_PER_TOKEN
	s._send_world(false)
	key(KEY_F)
	await process_frame
	ck(s.register_tokens==0 and s.tokens==previous-50*S.TradeRules.SUBUNITS_PER_TOKEN,"existing F at checkout still collects normal revenue")
	s.positions[1]=S.Balance.SHOP
	main._refresh()
	key(KEY_E)
	await process_frame
	ck(main.trade_shop.visible and not u.visible,"existing E at workshop remains intact")
	main.trade_shop.hide_shop()
	s.positions[1]=Lots.STATIONS[0]
	main._refresh()
	key(KEY_E)
	await process_frame
	s.close("")
	await process_frame
	ck(not u.visible and main.lobby.visible and u._pending.is_empty(),"closing world clears plot modal")
	print("LOT ACTUAL MAIN ", "PASS" if failures.is_empty() else "FAIL", " ", failures)
	quit(failures.size())
func place_camera(main:Node,s:S,index:int)->void:
	var station:Vector2=Lots.STATIONS[index]
	var center:Vector2=Lots.CENTERS[index]
	var y:=s.actor_foot_y(1)
	main.view_camera.global_position=Vector3(station.x,y+1.67,station.y)
	main.view_camera.look_at(Vector3(center.x,y+.95,center.y))
func snap(filename:String)->void:
	for i in 2:await process_frame
	await RenderingServer.frame_post_draw
	print("PHOTO ",filename," ",root.get_texture().get_image().save_png(filename))
