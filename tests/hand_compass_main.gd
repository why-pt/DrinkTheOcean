extends SceneTree
# True Main/Session+render nodes. Headless binaries do not support pointer
# capture. Exercise precisely the captured hand-key handler in that case and
# report it distinctly from an actual viewport-dispatched native key event.
const S=preload("res://network/session.gd")
const Base=S.Balance.TradeBase
var m:Node
var s:S
var bad:=PackedStringArray()
var checks:=0
var native_keys:=false
func _initialize()->void:call_deferred("_run")
func ck(ok:bool,what:String)->void:
	checks+=1
	if not ok:bad.append(what)
func key(n:int)->void:
	var e:=InputEventKey.new();e.physical_keycode=KEY_0+n;e.keycode=e.physical_keycode;e.pressed=true
	if native_keys:root.push_input(e)
	else:m._dispatch_hand_key(e,true)
	e.pressed=false
	if native_keys:root.push_input(e)
func place(p:Vector2)->void:
	s.positions[1]=p;s.feet_y.erase(1);m._refresh()
func _run()->void:
	m=load("res://Main.tscn").instantiate();root.add_child(m);s=m.session
	s.open(true,"127.0.0.1",47291,null,false,true,true)
	if not s.peer or not m.trade_active: quit(2);return
	m.set_physics_process(false);s.set_physics_process(false)
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	native_keys=Input.mouse_mode==Input.MOUSE_MODE_CAPTURED
	ck(s.hand_active_slot(0)==1 and m.trade_vessel.visible and not m.pocket_compass.visible,"starter coconut only")
	key(5);ck(s.hand_active_slot(0)==1 and m.trade_message.text.contains("пуста"),"empty slot not equipped")
	m.session_panel_open=true;key(0);ck(s.hand_active_slot(0)==1,"session panel suppresses slot");m.session_panel_open=false
	m._postcard_shutter_down=true;key(0);ck(s.hand_active_slot(0)==1,"photo hold cannot be interrupted");m._postcard_shutter_down=false
	var edge:=S.ShoreIntake.edge_at_x(S.ShoreIntake.CENTER_X,s.trade_sea_surface_y())+Vector2(0,.27)
	key(0);m._tick_compass(s.positions[1],.21)
	ck(m.pocket_compass._target.is_finite() and m.trade_hud._state.intro_stage=="water","empty compass retains guide to true wet water")
	place(edge);m._tick_compass(edge,.21)
	ck(not str(m.trade_hud._state.prompt).contains("E · Зачерпнуть") and str(m.trade_hud._state.activity_text).contains("возьмите сосуд"),"wet starter card asks for vessel, not unavailable E")
	key(1)
	place(edge);s.interact_local(false)
	ck(s.cargo[0]==500 and m.trade_vessel.hand_action_busy(),"confirmed full coconut gesture visible")
	key(0);ck(s.hand_active_slot(0)==1,"do not cut scoop animation off")
	for t in 9:m.trade_vessel._process(.10)
	key(0)
	ck(s.hand_active_slot(0)==0 and not m.trade_vessel.visible and m.pocket_compass.visible,"one actual item rendered in FP")
	var used:int=s.ocean_used_ml;s.interact_local(false);ck(s.cargo[0]==500 and s.ocean_used_ml==used,"no double scooping")
	m._tick_compass(edge,.2)
	ck(m.pocket_compass._target.is_finite(),"filled coconut compass points toward tank")
	place(Base.TANK_FRONT);s.interact_local(false)
	ck(s.tank_units==0 and s.cargo[0]==500,"compass cannot pour")
	ck(m.trade_hud._prompt.text.contains("Возьмите ёмкость") and not m.trade_hud._prompt.text.contains("E · Перелить"),"HUD matches held compass")
	key(1);ck(s.hand_active_slot(0)==1 and m.trade_vessel.visible and not m.pocket_compass.visible and m.trade_vessel._contents_units==500,"unholster original coconut/water")
	s.interact_local(false);ck(s.tank_units==500 and s.cargo[0]==0,"unholstered coconut pours normally")
	for t in 9:m.trade_vessel._process(.10)
	key(0);place(Base.WATER_TO_MARKET[-1]);s.interact_local(false)
	ck(s.served_count==1 and s.register_tokens>0,"compass leaves cash sale alone")
	s.interact_local(true);ck(s.register_tokens==0,"compass leaves collection alone")
	key(1)
	for i in 100:
		key(0);key(1)
		ck(s.hand_active_slot(0)==1 and s.tank_units==0 and s.cargo==[0,0],"hotkey cycle preserves state")
	ck(m.view_camera.find_children("PocketCompass","Node3D",false,false).size()==1,"single reusable camera compass")
	s.close("")
	s.open(true,"127.0.0.1",47292,null,false,false,true)
	s.set_physics_process(false);m.set_physics_process(false)
	var otherkey:=InputEventKey.new();otherkey.pressed=true;otherkey.physical_keycode=KEY_0
	ck(not m.trade_active and not m.pocket_compass.visible and not m.trade_vessel.visible and not m._dispatch_hand_key(otherkey,true),"Classic mode unchanged")
	for error in bad:printerr(error)
	print("HAND_COMPASS_MAIN ",checks," checks, ",bad.size()," failed; native viewport input=",native_keys)
	s.close("");m.queue_free();await process_frame;quit(0 if bad.is_empty() else 1)
