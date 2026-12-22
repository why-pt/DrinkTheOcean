extends SceneTree
# Real Main. Coordinate fixtures only put the player within the actual reach;
# every action below goes through the normal live keyboard handlers.
const S=preload("res://network/session.gd")
const Growth=preload("res://economy/market_growth.gd")
const Tourism=preload("res://economy/island_tourism.gd")
const Map=preload("res://gameplay/open_map.gd")
const Balance=S.Balance
var errors:=0
var main:Node
var s:S
var gallery:=""
func _initialize()->void:
	call_deferred("run")
func ck(ok:bool,what:String)->void:
	if not ok:
		errors+=1;printerr("FAIL: ",what)
func key(code:int)->void:
	var evt:=InputEventKey.new()
	evt.physical_keycode=code;evt.keycode=code;evt.pressed=true
	root.push_input(evt)
	var release:=evt.duplicate() as InputEventKey
	release.pressed=false
	root.push_input(release)
func place(pos:Vector2, look:Vector3)->void:
	s.positions[1]=pos
	s.feet_y[1]=Map.foot_y(pos)
	main._refresh()
	main.view_camera.global_position=Vector3(pos.x,Map.foot_y(pos)+1.62,pos.y)
	main.view_camera.look_at(look)
func play(t:Tween,time:float)->void:
	if t and t.is_valid():
		t.pause()
		t.custom_step(time)
func shoot(name:String)->void:
	if gallery.is_empty():
		return
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	var filename=gallery.path_join(name+".png")
	var result:=root.get_texture().get_image().save_png(filename)
	ck(result==OK,"saved %s" % filename)
	RenderingServer.render_loop_enabled=false
func run()->void:
	if DisplayServer.get_name()=="headless":
		print("SKIP needs native input/captured mouse")
		quit()
		return
	gallery=OS.get_environment("HARBOR_ACTION_CAPTURES")
	if not gallery.is_empty():RenderingServer.render_loop_enabled=false
	main=load("res://Main.tscn").instantiate()
	root.add_child(main)
	s=main.session
	s.open(true,"127.0.0.1",45390,null,false,true,true)
	await process_frame
	s.set_physics_process(false)
	main.set_physics_process(false)
	if s.peer==null or not main.trade_active:
		printerr("No trade fixture")
		quit(2)
		return
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	var world=main.trade_island
	var checkout=world.checkout_dressing
	var tank=world.tank_dressing
	var line=world.pipeline
	var laptop=world.promo_laptop
	var bench=world.workshop_dressing
	var ui:=main.trade_shop as Control
	var layer:=ui.get_parent() as CanvasLayer
	layer.visible=false
	ck(not checkout._receipt.visible and not checkout._tray_coins[0].visible,"initial state shows no receipt/coins")
	var reg:=Balance.TRADE_REGISTER
	place(reg+Vector2(-.35,1.08),checkout._cash_tray.global_position+Vector3(.09,.20,-.01))
	var till_before:=s.register_tokens
	var sale_before:=s.served_count
	key(KEY_E)
	await process_frame
	ck(s.served_count==sale_before and not checkout._receipt.visible,"denied dry E does not fake a transaction")
	s.tank_units=1500
	s._send_world(false)
	play(tank._cap_motion,1.1)
	place(reg+Vector2(-.35,1.08),checkout._cash_tray.global_position+Vector3(.09,.20,-.01))
	await shoot("checkout-before")
	key(KEY_E)
	await process_frame
	ck(s.served_count==sale_before+1 and s.register_tokens>till_before and checkout._receipt.visible,"real E sale prints physical receipt")
	play(checkout._receipt_motion,.28)
	await shoot("checkout-sale")
	var prior_till:=s.register_tokens
	var wallet_before:=s.tokens
	var tray_z:float=checkout._tray_rest.z
	key(KEY_F)
	await process_frame
	ck(s.register_tokens==0 and s.tokens==wallet_before+prior_till and checkout._cash_motion!=null,"real F payout moves confirmed cash")
	play(checkout._cash_motion,.159)
	ck(float(checkout._cash_tray.position.z)>tray_z+.048 and checkout._tray_coins[0].visible,"cash tray travels toward player before coins leave")
	await shoot("checkout-collect")
	play(checkout._cash_motion,1.1)
	play(checkout._receipt_motion,1.8)
	ck(absf(float(checkout._cash_tray.position.z)-tray_z)<.002 and not checkout._tray_coins[0].visible and not checkout._receipt.visible,"cash tray and paper return to idle")
	key(KEY_F)
	await process_frame
	ck(not checkout._cash_motion.is_running() and s.tokens==wallet_before+prior_till,"empty register cannot fake visual or credit")
	var water_before:=s.tank_units
	var tank_point:=Balance.TRADE_TANK
	s.cargo[0]=400
	place(tank_point+Vector2(-.46,.92),tank._cap_hinge.global_position+Vector3(.04,-.43,0))
	key(KEY_E)
	await process_frame
	play(tank._cap_motion,.29)
	ck(s.tank_units==water_before+400 and s.cargo[0]==0 and tank._cap_hinge.rotation.x < -.75,"tank cap responds only to actual accepted water")
	await shoot("tank-fill")
	play(tank._cap_motion,.9)
	ck(absf(tank._cap_hinge.rotation.x)<.001,"tank cap closes")
	s.market.route=0
	s.market.built=4
	s.market.filter=1
	s.market.pressure=42
	s._send_world(false)
	var port:Vector2=Growth.ROUTES[0][4]
	var wheel:Node3D=line._outlet_wheel
	ck(wheel!=null and absf(wheel.rotation.y)<.001,"baseline/route construction do not fake flush")
	var visual_port:=Vector2(wheel.global_position.x,wheel.global_position.z)
	ck(visual_port.distance_to(port)<.49,"wheel handle is on short visible arm within real P reach, not remote filter")
	place(port+Vector2(-.32,.82),wheel.global_position)
	var delta:int=s.market.pressure
	key(KEY_P)
	await process_frame
	play(line._wheel_motion,.27)
	ck(delta==42 and s.market.pressure==100 and absf(wheel.rotation.y)>1.8,"real P flush rotates actual outlet wheel")
	await shoot("pipe-rinse")
	play(line._wheel_motion,1.1)
	key(KEY_P)
	await process_frame
	ck((line._wheel_motion == null or not line._wheel_motion.is_running()) and absf(wheel.rotation.y)<.001,"already clean valve does not react")
	layer.visible=true
	place(Tourism.AD_TERMINAL_SITE+Vector2(.33,-.74),laptop.global_position+Vector3.UP*.90)
	key(KEY_L)
	await process_frame
	play(laptop._screen_motion,.22)
	ck(ui.visible and laptop._is_in_use and laptop._activity_light.emission_energy_multiplier>.8 and absf(laptop._hinged_screen.rotation.x-deg_to_rad(-22))<.01,"actual L unlocks physical screen/LED")
	layer.visible=false
	await shoot("laptop-active")
	layer.visible=true
	key(KEY_ESCAPE)
	await process_frame
	play(laptop._screen_motion,.24)
	ck(not ui.visible and not laptop._is_in_use and laptop._activity_light.emission_energy_multiplier<.11,"closing laptop restores physical idle")
	place(Balance.TRADE_SHOP+Vector2(-.29,-.9),bench.global_position+Vector3.UP*.91)
	key(KEY_E)
	await process_frame
	play(bench._bench_motion,.21)
	ck(ui.visible and bench._bench_open and bench._bench_lens.emission_energy_multiplier>1.0,"actual E at workshop lights the local work lantern")
	layer.visible=false
	await shoot("workbench-active")
	layer.visible=true
	key(KEY_ESCAPE)
	await process_frame
	play(bench._bench_motion,.21)
	ck(not bench._bench_open and bench._bench_lens.emission_energy_multiplier<.4,"work light restores after close")
	s.close("")
	ck(world._last_harbor_transactions.is_empty(),"scene transition clears observation")
	print("HARBOR WORLD ACTION KEYS ", "PASS" if errors==0 else "FAIL", " - ",errors)
	quit(errors)
