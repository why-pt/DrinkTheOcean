extends SceneTree
# Teleport only for walking time; actual E/F entry, purchase signal and host logic
# are unchanged. No writes to player saves, economy cheats, fake order changes or healing.
const B=preload("res://economy/balance.gd")
const S=preload("res://network/session.gd")
var m
var session
var checked:=0
var failed:=0
var baseline:=false
var hud
func _initialize()->void: run.call_deferred()
func ck(ok:bool,what:String)->void:
	checked+=1
	if not ok:
		failed+=1
		printerr("FAIL: ",what)
func go(at:Vector2)->void:
	session.positions[1]=at
	session.feet_y.clear()
	session._vertical_speed.clear()
	m._refresh()
func act(k:Key)->void:
	# The dummy display cannot capture the mouse; use the very same authoritative
	# entry point used after key validation. A native run pushes real E/F events.
	if DisplayServer.get_name()=="headless":
		if k==KEY_E and Vector2(session.positions[1]).distance_to(B.TRADE_SHOP)<=B.TRADE_INTERACT_RADIUS:
			m.trade_shop.show_shop()
		else:
			session.interact_local(k==KEY_F)
		return
	var e:=InputEventKey.new()
	e.keycode=k
	e.physical_keycode=k
	e.pressed=true
	root.push_input(e,true)
	e=e.duplicate(); e.pressed=false; root.push_input(e,true)
func verify_step(want:String)->void:
	if baseline:return
	ck(hud._state.get("intro_stage","")==want,"actual objective "+want+", got "+str(hud._state.get("intro_stage","")))
	ck(hud._activity.is_visible_in_tree(),"objective card visible")
	var bounds:=root.get_visible_rect()
	var rect:Rect2=hud._activity.get_global_rect()
	ck(bounds.encloses(rect),"card fits resolution")
	for p in [hud._ticket,hud._gear,hud._ocean,hud._tank_card,hud._money,hud._action]:
		if p.is_visible_in_tree():
			ck(not rect.intersects(p.get_global_rect()),"no overlap with "+str(p.name))
func run()->void:
	var mode=OS.get_cmdline_user_args()
	baseline="baseline" in mode
	root.size=Vector2i(1920,1200) if "wide" in mode else Vector2i(960,640)
	m=load("res://Main.tscn").instantiate()
	root.add_child(m); session=m.session; hud=m.trade_hud
	session.open(true,"127.0.0.1",43984 if not "wide" in mode else 43985,null,false,true,true)
	session.set_physics_process(false); m.set_physics_process(false)
	if DisplayServer.get_name()!="headless": Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	var spawn:Vector2=session.positions[1]
	go(spawn)
	for i in 3: await process_frame
	print("SPAWN existing bottom hint=",hud._state.prompt, " objective=",hud._state.activity_text)
	verify_step("water")
	if not baseline:
		var old_hint:String=hud._state.activity_text
		m.yaw+=PI; m._refresh(); ck(hud._state.activity_text!=old_hint,"camera reverses the direction")
		m.yaw-=PI; m._refresh()
	var quotes=[500,500,1000,2000]
	var total_drawn:=0
	var cost:int=S.TradeRules.TOOL_PRICES[0]*S.TradeRules.SUBUNITS_PER_TOKEN
	for i in quotes.size():
		if failed>0: break
		ck(session.trade_quote_ml()==quotes[i],"intro order %d"%i)
		var loads:=0
		while session.tank_units < quotes[i] and loads<6:
			var edge=S.ShoreIntake.edge_at_x(S.ShoreIntake.CENTER_X,session.trade_sea_surface_y())
			go(edge+Vector2(0,0.12))
			verify_step("water")
			ck(session.trade_intake_probe(session.positions[1],0).ok,"wet edge reachable")
			act(KEY_E)
			ck(session.cargo[0]==500,"real E at water adds 500 ml")
			m._refresh()
			verify_step("tank")
			go(B.TRADE_TANK)
			act(KEY_E)
			ck(session.cargo[0]==0,"real E at tank empties coconut")
			total_drawn+=500
			loads+=1
		m._refresh()
		verify_step("sale")
		go(B.TRADE_REGISTER)
		act(KEY_E)
		ck(session.served_count==i+1,"real E -> completed sale %d"%(i+1))
		print("ORDER ",i+1," after ",total_drawn," ml, till=",session.register_tokens," wallet=",session.tokens)
	m._refresh()
	verify_step("collect")
	ck(total_drawn==4000 and session.ocean_used_ml==4000 and session.tank_units==0,"8 real scoops / actual water accounting")
	ck(session.intro_grant_paid and session.register_tokens==cost and session.tokens==0,"8 regular + 8 grant = first bucket price")
	act(KEY_F)
	ck(session.tokens==cost and session.register_tokens==0,"F moves actual till to shared wallet")
	m._refresh()
	verify_step("workshop")
	go(B.TRADE_SHOP)
	act(KEY_E)
	ck(m.trade_shop.visible,"E opens workshop")
	session.purchase_local("bucket",0)
	m.trade_shop.hide_shop()
	m._refresh()
	ck(session.trade_tool_tier(0)==1 and session.tokens==0 and session.trade_carry_capacity(0)==3000,"first bucket costs exactly 16 and holds 3 L")
	if not baseline: ck(not hud._state.has("intro_stage") or String(hud._state.intro_stage).is_empty(),"no tutorial after actual purchase")
	if not baseline:
		var still_walking:Dictionary=m._first_shift.guide(session,1,spawn,Vector2.UP,false,false,false,false)
		ck(session.trade_tool_tier(1)==0 and not still_walking.is_empty(),"guest with coconut still sees route after host purchase")
		ck(m._first_shift.guide(session,0,spawn,Vector2.UP,false,false,false,false).is_empty(),"host with bucket no longer sees route")
		session.trade_intro_enabled=false
		ck(m._first_shift.guide(session,1,spawn,Vector2.UP,false,false,false,false).is_empty(),"old non-intro save is not re-tutorialized")
		session.trade_intro_enabled=true
		# Separate non-economic probe, after the unchanged 4-L sale loop.
		var prev:Vector2=m._first_shift._water_edge(session.trade_sea_surface_y())
		session.ocean_used_ml=1000000000
		var retreat:Vector2=m._first_shift._water_edge(session.trade_sea_surface_y())
		ck(prev.distance_to(retreat)>.5,"water target tracks retreat, not signpost")
		var old_edge=prev+Vector2(0,.27)
		go(old_edge)
		var ok_old:bool=session.trade_intake_probe(old_edge,0).ok
		var old_card:Dictionary=m._first_shift.guide(session,1,old_edge,Vector2.UP,ok_old,false,false,false)
		ck(not ok_old and not String(old_card.line).begins_with("E:"),"old dry beach never advertises E")
		go(retreat+Vector2(0,.12))
		var ok_now:bool=session.trade_intake_probe(session.positions[1],0).ok
		var next_card:Dictionary=m._first_shift.guide(session,1,session.positions[1],Vector2.UP,ok_now,false,false,false)
		ck(ok_now and String(next_card.line).begins_with("E:"),"retreated wet edge advertises E")
	print("INTRO_FIRST_4 ",root.size," checks=",checked," failures=",failed)
	session.close("")
	quit(1 if failed else 0)
