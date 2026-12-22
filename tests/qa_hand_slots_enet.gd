extends SceneTree
# Drive the built-in actions of two actual Main processes. Only positions and a
# shared starting purse are placed by the fixture. The store, orders, hand slots
# and cargo use the production rules. sync files carry no player/world data.
const Session=preload("res://network/session.gd")
const Shore=Session.ShoreIntake
const BASE_KIT=0
const LADLE_KIT=1
const VESSEL=1
const LADLE=2
const TOKEN=10000
var s:Variant
var m:Variant
var host:=false
var dir:String
var port:int
var guest_id:=0
var checks:=0
var errors:=0
func _initialize()->void:_run.call_deferred()
func ck(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		errors+=1;printerr("FAIL ",msg)
func wait_for(pred:Callable)->bool:
	var deadline:=Time.get_ticks_msec()+8000
	while Time.get_ticks_msec()<deadline:
		if pred.call():return true
		await process_frame
	return false
func mark(key:String)->void:
	var f:=FileAccess.open(dir.path_join(key),FileAccess.WRITE);f.store_string("1");f.close()
func seen(key:String)->bool:return FileAccess.file_exists(dir.path_join(key))
func barrier(key:String)->void:
	mark(key+("H" if host else "G"))
	ck(await wait_for(func():return seen(key+("G" if host else "H"))),"peer completed "+key)
func pause_rpc()->void:await create_timer(.20).timeout
func slot_of(seat:int)->int:return int(s.hand_active_slot(seat))
func keys_of(seat:int)->Array:return Array(s.hand_slots(seat))
func use_slot(who:int,slot:int)->void:
	if who==(0 if host else 1):s.hand_slot_local(slot)
func place(target:Vector2,key:String)->void:
	if host:
		s.positions[1]=target;s.positions[guest_id]=target
		s.feet_y.clear();s._vertical_speed.clear()
		s.apply_island_state.rpc(s.island_event,s.island_tide_mm)
		s._send_world(false)
		# Normal Session resends positions periodically over unreliable channel 2.
		# The fixture pauses its clock; repeat just that production snapshot here.
		var due:=Time.get_ticks_msec()+8000
		while not seen("reached_"+key) and Time.get_ticks_msec()<due:
			s.apply_positions.rpc(s.positions,s.feet_y,[])
			await create_timer(.05).timeout
	else:
		var ok:=await wait_for(func():return s.positions.size()==2 and s.positions[1].distance_to(target)<.02 and s.positions[guest_id].distance_to(target)<.02)
		ck(ok,"positions replicated: "+key+" / visible "+str(s.positions))
		mark("reached_"+key)
	await barrier("location_"+key)

func verify_models(tag:String)->void:
	# Set this for the integrated .11 tree/PCK, not the isolated rule patch.
	if OS.get_environment("EVREI_HOTBAR_VISUAL")!="1":return
	var mine:=0 if host else 1
	var other:=1-mine
	var id:=guest_id if host else 1
	var local_compass:bool=s.trade_holding_compass(mine)
	var remote_compass:bool=s.trade_holding_compass(other)
	var ok:=await wait_for(func():
		if not m.deckhands.has(id):return false
		var carry=m.deckhands[id].get("_carry")
		if not is_instance_valid(carry) or not carry.has_method("is_compass"):return false
		if m.pocket_compass.is_visible_in_tree()!=local_compass or m.trade_vessel.is_visible_in_tree()==local_compass:return false
		if carry.is_compass()!=remote_compass:return false
		if remote_compass:
			var model=carry.get_node_or_null("RemotePocketCompass")
			return is_instance_valid(model) and model.is_visible_in_tree() and not carry.get_node("ToolMesh").visible
		return carry.get_node("ToolMesh").is_visible_in_tree() and carry._kit==s.trade_scoop_kit(other)
	)
	ck(ok,"actual first-person and partner hand meshes: "+tag)
func _run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=3:printerr("expected host|guest directory port");quit(2);return
	host=args[0]=="host";dir=args[1];port=int(args[2])
	m=load("res://Main.tscn").instantiate();root.add_child(m);m.set_physics_process(false);s=m.session
	for api:String in ["hand_slot_local","hand_active_slot","hand_slots","hand_assign_local","hand_item_owned","trade_holding_compass","trade_can_pour"]:
		if not s.has_method(api):printerr("MISSING CAPABILITY ",api);quit(2);return
	if host:
		s.open(true,"127.0.0.1",port,null,false,true,true);mark("listen")
	else:
		ck(await wait_for(func():return seen("listen")),"host starts")
		s.open(false,"127.0.0.1",port)
	ck(await wait_for(func():return s.positions.size()==2 and s.trade_mode and not s.connecting),"admitted both roles")
	if s.positions.size()!=2:quit(3);return
	await barrier("both_peers_received_initial_positions")
	s.set_physics_process(false)
	for id:int in s.positions.keys():
		if id!=1:guest_id=id
	ck(keys_of(0)==[1,0,0,0,0] and keys_of(1)==[1,0,0,0,0],"five distinct personal fresh tool slots")
	ck(slot_of(0)==1 and slot_of(1)==1 and not s.trade_holding_compass(0) and not s.trade_holding_compass(1),"fresh worlds ready to gather")
	await barrier("initial")
	use_slot(0,0)
	ck(await wait_for(func():return slot_of(0)==0 and slot_of(1)==1),"host displays compass; guest untouched")
	await verify_models("host compass, guest coconut")
	await barrier("only_host_compass")
	use_slot(1,0)
	ck(await wait_for(func():return slot_of(0)==0 and slot_of(1)==0),"guest compass reaches host")
	await verify_models("two compasses")
	await barrier("both_compass")
	var shore:=Shore.edge_at_x(Shore.CENTER_X,float(s._local_water_surface()))+Vector2(0,.27)
	await place(shore,"shore")
	s.interact_local()
	await pause_rpc()
	ck(s.cargo==[0,0] and s.ocean_used_ml==0,"neither compass gathers water")
	await barrier("empty_water")
	use_slot(1,1)
	ck(await wait_for(func():return slot_of(1)==1 and slot_of(0)==0),"guest returns to vessel")
	if not host:s.interact_local()
	ck(await wait_for(func():return s.cargo==[0,500] and s.ocean_used_ml==500),"real guest scoop 500mL, not host cargo")
	use_slot(1,0)
	ck(await wait_for(func():return s.trade_holding_compass(1) and s.cargo==[0,500]),"compass stows water without discarding it")
	await place(Session.Balance.TradeBase.TANK_FRONT,"tank")
	if not host:s.interact_local()
	await pause_rpc()
	ck(s.tank_units==0 and s.cargo==[0,500] and not s.trade_can_pour(1),"concealed vessel cannot pour")
	await barrier("concealed")
	use_slot(1,1)
	ck(await wait_for(func():return slot_of(1)==1),"restore original vessel")
	if not host:s.interact_local()
	ck(await wait_for(func():return s.tank_units==500 and s.ocean_used_ml==500 and s.cargo==[0,0]),"one actual pour, no new ocean debit")
	await place(Session.Balance.TRADE_SHOP,"shop")
	if host:
		s.tokens=50*TOKEN;s._send_world(false)
	ck(await wait_for(func():return s.tokens==50*TOKEN),"shared test budget")
	await barrier("budget")
	if not host:
		s.purchase_local("bucket",0)
	ck(await wait_for(func():return s.trade_tool_tier(1)==1 and s.tokens==34*TOKEN),"real guest bucket purchase, no host upgrade")
	if not host:
		s.hand_assign_local(2,LADLE)
	await pause_rpc()
	ck(keys_of(1)==[1,0,0,0,0] and s.tokens==34*TOKEN,"unowned ladle cannot be assigned for free")
	await barrier("locked")
	if not host:
		s.purchase_local("scoop_buy_1",BASE_KIT)
		s.purchase_local("scoop_buy_1",BASE_KIT)
	ck(await wait_for(func():return keys_of(1)==[1,2,0,0,0] and s.tokens==26*TOKEN),"one 8-token ladle purchase, first free personal cell")
	ck(keys_of(0)==[1,0,0,0,0] and s.hand_item_owned(1,LADLE) and not s.hand_item_owned(0,LADLE),"guest-only owned item; shared money debited once")
	use_slot(1,2)
	ck(await wait_for(func():return slot_of(1)==2 and s.trade_scoop_kit(1)==LADLE_KIT),"keyboard equip is real personal gear, no second charge")
	await verify_models("guest ladle, host compass")
	await barrier("equipped")
	use_slot(0,2)
	await pause_rpc()
	ck(not s.hand_item_owned(0,LADLE) and int(s.trade_scoop_kit(0))==BASE_KIT,"host does not inherit guest equipment")
	await place(shore,"ladle_shore")
	if not host:s.interact_local()
	ck(await wait_for(func():return s.cargo==[0,2250] and s.ocean_used_ml==2750),"ladle capacity comes from actual selected slot")
	use_slot(1,1)
	await pause_rpc()
	ck(slot_of(1)==2 and int(s.trade_scoop_kit(1))==LADLE_KIT and s.cargo[1]==2250,"nonempty vessel cannot transfer water to another tool")
	await barrier("full_refusal")
	await place(Session.Balance.TradeBase.TANK_FRONT,"ladle_tank")
	if not host:s.interact_local()
	ck(await wait_for(func():return s.tank_units==2750 and s.cargo==[0,0] and s.tokens==26*TOKEN),"ladle poured completely; accounting invariant")
	# Neither hauling water nor standing outside the workshop can rewrite a loadout.
	if not host:s.hand_assign_local(5,LADLE)
	await pause_rpc()
	ck(keys_of(1)==[1,2,0,0,0] and slot_of(1)==2,"outside-workshop remap rejected")
	await barrier("not_at_shop")
	await place(Session.Balance.TRADE_SHOP,"remap")
	if not host:
		s.hand_assign_local(5,LADLE)
		s.hand_assign_local(4,LADLE) # same prior revision, must not move again
	ck(await wait_for(func():return keys_of(1)==[1,0,0,0,2] and slot_of(1)==5),"move current item; selection follows, no copy/money debit")
	use_slot(1,2)
	await pause_rpc()
	ck(slot_of(1)==5 and s.tokens==26*TOKEN,"empty hotkey is inert; remap didn't charge")
	await barrier("empty_key")
	if not host:s.purchase_local("scoop_equip_0",LADLE_KIT)
	ck(await wait_for(func():return slot_of(1)==1 and s.trade_scoop_kit(1)==BASE_KIT),"workshop equip selects the assigned vessel")
	await barrier("old_shop")
	use_slot(1,5)
	ck(await wait_for(func():return slot_of(1)==5),"reselect ladle")
	await barrier("reselected")
	if not host:s.hand_assign_local(5,0)
	ck(await wait_for(func():return keys_of(1)==[1,0,0,0,0] and slot_of(1)==1 and s.hand_item_owned(1,LADLE)),"unassign selected optional item: vessel fallback; ownership intact")
	await barrier("clear_owned")
	if not host:s.hand_assign_local(3,LADLE)
	ck(await wait_for(func():return keys_of(1)==[1,0,2,0,0]),"place owned gear back")
	await barrier("unassigned_back")
	if not host:s.hand_assign_local(2,VESSEL)
	ck(await wait_for(func():return keys_of(1)==[0,1,2,0,0] and slot_of(1)==2),"moving base item moves active index, not its quantity")
	await barrier("base_moved")
	use_slot(1,3)
	ck(await wait_for(func():return slot_of(1)==3 and s.trade_scoop_kit(1)==LADLE_KIT),"new hotkey selects same original item")
	await barrier("before_rejoin")
	if not host:s.close("")
	if host:
		ck(await wait_for(func():return s.positions.size()==1),"disconnected peer removed")
		s.set_physics_process(true)
		mark("can_rejoin")
	else:
		ck(await wait_for(func():return seen("can_rejoin")),"host still alive")
		s.open(false,"127.0.0.1",port)
	ck(await wait_for(func():return s.positions.size()==2 and s.trade_mode and not s.connecting and keys_of(1)==[0,1,2,0,0] and slot_of(1)==3),"same identity reconnect gets its exact slots and selected tool")
	for id:int in s.positions.keys():
		if id!=1:guest_id=id
	ck(keys_of(0)==[1,0,0,0,0] and slot_of(0)==0 and s.tokens==26*TOKEN and s.cargo==[0,0] and s.tank_units==2750,"both personal inventories and common world remain independent: "+str([keys_of(0),slot_of(0),s.tokens,s.cargo,s.tank_units]))
	await verify_models("after reconnect")
	await barrier("rejoin_verified")
	# 100 confirmed transitions on EACH peer. Both requests are in flight
	# together, rather than one keyboard driving both seats in the test.
	for i in 100:
		var hs:=1 if i%2==0 else 0
		var gs:=0 if i%2==0 else 3
		use_slot(0,hs);use_slot(1,gs)
		ck(await wait_for(func():return slot_of(0)==hs and slot_of(1)==gs),"simultaneous confirmed swap "+str(i))
		if i in [0,1,98,99]:await verify_models("simultaneous swap "+str(i))
		await barrier("swap_"+str(i))
	ck(s.cargo==[0,0] and s.tank_units==2750 and s.tokens==26*TOKEN and keys_of(1)==[0,1,2,0,0] and keys_of(0)==[1,0,0,0,0],"200 switches do not alter inventory, money or water")
	# The compass prevents water-tool use, not selling a ready drink from the tap.
	await place(Session.Balance.TRADE_REGISTER,"sale")
	if host:s.interact_local()
	ck(await wait_for(func():return s.served_count==1 and s.tank_units==2250 and s.trade_holding_compass(0)),"compass still permits E at the register")
	await barrier("finished")
	print("HOTBAR TWO MAIN ",args[0]," checks=",checks," errors=",errors)
	s.close("");quit(0 if errors==0 else 1)
