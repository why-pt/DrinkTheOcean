extends SceneTree
# Native Graphical Main test: L at the real harbor laptop, Enter, Esc and resize.
const S=preload("res://network/session.gd")
const Quote=preload("res://gameplay/harbor_plot_estimate.gd")
const Tourism=preload("res://economy/island_tourism.gd")
var failures:=PackedStringArray()
func _initialize()->void:
	call_deferred("run")
func ck(ok:bool,what:String)->void:
	if not ok:
		failures.append(what);printerr("FAIL: ",what)
func key(code:int)->void:
	var evt:=InputEventKey.new()
	evt.physical_keycode=code;evt.keycode=code;evt.pressed=true
	root.push_input(evt)
	var release:=evt.duplicate() as InputEventKey
	release.pressed=false;release.echo=false
	root.push_input(release)
func run()->void:
	var quote:=Quote.estimate_data()
	var totals:=quote.rows.map(func(row:Dictionary)->int:return row.total) as Array
	var builds:=quote.rows.map(func(row:Dictionary)->int:return row.build) as Array
	ck(quote.clear==8 and totals==[34,53,80] and builds==[26,45,72],"prices follow the actual 8 + [26,45,72] formula")
	if DisplayServer.get_name()=="headless":
		print("HARBOR ESTIMATE ", "PASS MATH; native Main follows separately" if failures.is_empty() else "FAIL")
		quit(failures.size())
		return
	var capture:=OS.get_environment("ESTIMATE_CAPTURE")
	if not capture.is_empty():RenderingServer.render_loop_enabled=false
	var main=load("res://Main.tscn").instantiate()
	root.add_child(main)
	var s:S=main.session
	s.open(true,"127.0.0.1",45388,null,false,true,true)
	await process_frame
	s.set_physics_process(false)
	main.set_physics_process(false)
	if s.peer==null or not main.trade_active:
		printerr("No active island")
		quit(2)
		return
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	var panel:Control=main.trade_shop._panel
	var estimate:=panel.find_child("PlotEstimate",true,false) as Control
	var nav_ads:=panel.find_child("LaptopAdsLink",true,false) as Button
	var nav_lots:=panel.find_child("LaptopPlotEstimateLink",true,false) as Button
	var campaign:=panel.find_child("LaptopCampaignStatus",true,false) as Label
	var term:Node3D=main.trade_island.promo_laptop
	if not estimate or not nav_ads or not nav_lots or not campaign or not term:
		printerr("Main did not build navigation and estimate in the existing laptop")
		quit(3)
		return
	s.positions[1]=Vector2(7.5,35.6)
	s.tokens=123*S.TradeRules.SUBUNITS_PER_TOKEN + 2500
	var before:Dictionary={"wallet":s.tokens,"plot":s.plot_lots.duplicate(),"beds":s.resident_capacity(),"ad":int(s.market.ad)}
	main._refresh()
	key(KEY_L)
	await process_frame
	ck(not main.trade_shop.visible,"L away from the laptop does nothing")
	s.positions[1]=Tourism.AD_TERMINAL_SITE + Vector2(.27,.4)
	main._refresh()
	key(KEY_L)
	await process_frame
	ck(main.trade_shop.visible and panel.is_laptop_tab() and campaign.is_visible_in_tree() and not estimate.is_visible_in_tree(),"L remains the existing ad landing")
	ck(nav_lots.has_focus(),"keyboard can enter read-only estimate without focussing a store purchase")
	key(KEY_ENTER)
	await process_frame
	ck(estimate.is_visible_in_tree() and not campaign.is_visible_in_tree() and panel.is_laptop_tab(),"Enter changes the existing laptop page")
	ck((estimate.find_child("PlotEstimateClear",true,false) as Label).text.contains("8 жет."),"clear cost readable on page")
	ck((estimate.find_child("PlotEstimateBeds",true,false) as Label).text.contains("не добавляет койки"),"explicit no added bed capacity")
	ck((estimate.find_child("PlotEstimateAccess",true,false) as Label).text.contains("у таблички участка (E)"),"no remote purchase or implied bundle")
	for key_id:int in [1,2,3]:
		# Allow themed containers to have editor-generated names.
		var cell:=estimate.find_child("EstimateRow%d"%key_id,true,false)
		ck(cell!=null and (cell.find_child("Total",true,false) as Label).text=="%d жет."%totals[key_id-1],"exact price in visible rendered cell")
	ck(estimate.find_children("*","Button",true,false).is_empty(),"no button or remote action on estimate")
	ck(s.tokens==before.wallet and s.plot_lots==before.plot and s.resident_capacity()==before.beds and int(s.market.ad)==before.ad,"opened estimate changed no spending/state")
	if not capture.is_empty():
		var at:=Vector2(s.positions[1])
		main.view_camera.global_position=Vector3(at.x,s.actor_foot_y(1)+1.62,at.y)
		main.view_camera.look_at(term.global_position+Vector3.UP*.94)
		RenderingServer.render_loop_enabled=true
		await snap(capture+"/harbor-estimate-960.png")
		RenderingServer.render_loop_enabled=false
	root.size=Vector2i(474,390)
	for frame in 3:await process_frame
	var bounds:Rect2=panel.get_global_rect()
	ck(bounds.position.x>=0 and bounds.position.y>=0 and bounds.end.x<=root.size.x and bounds.end.y<=root.size.y,"small laptop window stays inside viewport")
	ck(nav_ads.is_visible_in_tree() and nav_lots.is_visible_in_tree(),"laptop navigation remains visible outside scroll")
	var bar:VScrollBar=panel._scroll.get_v_scroll_bar()
	ck(bar.max_value>=bar.page,"estimate can scroll to lower explanatory notes")
	if not capture.is_empty():
		RenderingServer.render_loop_enabled=true
		await snap(capture+"/harbor-estimate-narrow.png")
		RenderingServer.render_loop_enabled=false
	nav_ads.grab_focus()
	key(KEY_ENTER)
	await process_frame
	ck(campaign.is_visible_in_tree() and not estimate.is_visible_in_tree(),"keyboard returns to original advertising route")
	nav_lots.grab_focus()
	key(KEY_ENTER)
	await process_frame
	key(KEY_ESCAPE)
	await process_frame
	ck(not main.trade_shop.visible and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"Escape closes laptop and restores gameplay mouse")
	s.positions[1]=S.Balance.SHOP
	main._refresh()
	key(KEY_E)
	await process_frame
	ck(main.trade_shop.visible and not panel.is_laptop_tab() and not estimate.is_visible_in_tree(),"workshop entry remains stock after consulting estimate")
	ck(s.tokens==before.wallet and s.plot_lots==before.plot and s.resident_capacity()==before.beds and int(s.market.ad)==before.ad,"navigation spends no tokens or beds")
	s.close("")
	print("HARBOR ESTIMATE MAIN ", "PASS" if failures.is_empty() else "FAIL", " ",failures)
	quit(failures.size())
func snap(path:String)->void:
	for frames in 2:await process_frame
	await RenderingServer.frame_post_draw
	print("PHOTO ",path," result ",root.get_texture().get_image().save_png(path))
