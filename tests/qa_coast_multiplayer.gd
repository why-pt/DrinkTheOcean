extends SceneTree
# Two separate game processes. File barriers transport no world/peer state.
# Only placement, clock and tide are test fixtures; every transfer is the same
# host-authoritative interact_local() used by Main's E key and the guest RPC.
const S=preload("res://network/session.gd")
const M=preload("res://gameplay/open_map.gd")
const NORTH_A:=Vector2(23.3,123.4)
const NORTH_B:=Vector2(13.1,125.9)
const EAST_A:=Vector2(64.2,39.7)
const EAST_B:=Vector2(62.3,48.2)
const WEST_A:=Vector2(-65.3,49.8)
const WEST_B:=Vector2(-63.1,41.4)
var checks:=0
var bad:=0
var host:=false
var dir:=""
var s:S
var m:Variant
var gid:=0
var statuses:Array[String]=[]

func _initialize()->void:_run.call_deferred()
func ck(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		bad+=1;printerr("FAIL ",msg," | positions=",s.positions," cargo=",s.cargo," tank=",s.tank_units," ledger=",s.ocean_used_ml," tide=",s.island_tide_mm)
func mark(tag:String)->void:
	var f=FileAccess.open(dir.path_join(tag),FileAccess.WRITE);f.store_string("1");f.close()
func seen(tag:String)->bool:return FileAccess.file_exists(dir.path_join(tag))
func wait_for(pred:Callable)->bool:
	var deadline:=Time.get_ticks_msec()+12000
	while Time.get_ticks_msec()<deadline:
		if pred.call():return true
		await process_frame
	return false
func barrier(tag:String)->void:
	mark(tag+("H" if host else "G"))
	ck(await wait_for(func():return seen(tag+("G" if host else "H"))),"both ready: "+tag)
# Independent source of truth: find the point at real local terrain height =
# surface, by bisection. No use of the product's edge_at_x/evaluate for setup.
func at_edge(a:Vector2,b:Vector2,y:float)->Vector2:
	var n:=Vector2(b.y-a.y,a.x-b.x).normalized();var base:=a.lerp(b,0.5)
	var lo:=-.3;var hi:=5.0
	for j in 17:
		var mid:=(lo+hi)*.5
		if M.ground_y(base+n*mid)>y:lo=mid
		else:hi=mid
	return base+n*(hi-.22)
func hud_state(draw:bool,compass:bool,tag:String)->void:
	m._refresh()
	var p:String=m.trade_hud._prompt.text if m.trade_hud._prompt.is_visible_in_tree() else ""
	# Action keycaps have their own physical Label controls, not this plain label.
	for row in m.trade_hud._keys.get_children():
		for label in row.find_children("*","Label",true,false):
			if label.is_visible_in_tree():p+=" "+label.text
	ck(p.contains("Зачерпнуть у кромки")==draw,"local Main HUD draw hint "+tag+" / "+p)
	if compass:ck(p.contains("Возьмите ёмкость"),"compass shift shows how to draw ("+p+")")
	var sea:MeshInstance3D=m.trade_island.sea
	var sheet:=sea.mesh as PlaneMesh
	ck(absf(sea.global_position.y+sheet.center_offset.y-s._local_water_surface())<.002,"renderable sea mesh and authoritative scoop Y coincide "+tag)
func test_wet(at:Vector2,seat:int,tag:String)->void:
	var hit:Dictionary=s.trade_intake_probe(at,seat)
	ck(bool(hit.ok),tag+" detects reachable water, reason="+str(hit.reason))
	if bool(hit.ok):
		var p:Vector3=hit.target;var y:=s._local_water_surface()
		ck(M.ground_y(Vector2(p.x,p.z))<=y-.05 and absf(p.y-y-.012)<.004 and at.distance_to(Vector2(p.x,p.z))<1.6,tag+" touches real submerged mesh; target="+str(p))
func place(p:Vector2,q:Vector2,key:String)->void:
	if host:
		s.positions[1]=p;s.positions[gid]=q;s.feet_y.clear();s._vertical_speed.clear()
		var end:=Time.get_ticks_msec()+10000
		while not seen("there-"+key) and Time.get_ticks_msec()<end:
			s.apply_positions.rpc(s.positions,s.feet_y,[])
			await create_timer(.05).timeout
	else:
		ck(await wait_for(func():return s.positions.has(1) and s.positions.has(gid) and s.positions[1].distance_to(p)<.01 and s.positions[gid].distance_to(q)<.01),"replicated distinct positions "+key)
		mark("there-"+key)
	await barrier("at-"+key)
func clock_at(tide:int,key:String)->void:
	if host:
		s.island_tide_mm=tide
		s.apply_island_state.rpc(s.island_event,tide)
	ck(await wait_for(func():return s.island_tide_mm==tide),"same water level "+key)
	await barrier("tide-"+key)
func ledger(c:Array,t:int,total:int,key:String)->void:
	ck(await wait_for(func():return s.cargo==c and s.tank_units==t and s.ocean_used_ml==total and s.ocean_used_km3==0),key+" exact water on both peers "+str([c,t,total]))
	ck(int(s.cargo[0])+int(s.cargo[1])+s.tank_units==s.ocean_used_ml,key+" no creation/loss")
	await barrier("ledger-"+key)
func identify()->void:
	for id:int in s.positions:
		if id!=1:gid=id
func mismatch(port:int)->void:
	for attempt in 2:
		var tag:=str(attempt)
		if host:
			if attempt==0:s.open(true,"127.0.0.1",port,null,false,true,true)
			mark("ready"+tag)
			ck(await wait_for(func():return seen("denied"+tag)),"guest rejected "+tag)
			ck(s.positions.size()==1 and s.guest_profile.is_empty() and s.peer!=null and s.ocean_used_ml==0,"repeated incompatible joins leave no ghost account, seat, water "+tag)
		else:
			ck(await wait_for(func():return seen("ready"+tag)),"host ready")
			statuses.clear()
			s.open(false,"127.0.0.1",port)
			ck(await wait_for(func():return s.peer==null and not s.connecting),"incompatible version dismissed")
			ck(statuses.has("Версии игры различаются. Обновите игру на обоих ПК.") and not m.trade_active,"explicit message; world not admitted")
			mark("denied"+tag)
		await barrier("refused"+tag)
	await barrier("old_end")
func _run()->void:
	var a:=OS.get_cmdline_user_args()
	if a.size()!=4:printerr("expected host|guest dir port match|mismatch");quit(2);return
	host=a[0]=="host";dir=a[1];var port:=int(a[2])
	m=load("res://Main.tscn").instantiate();root.add_child(m);m.set_physics_process(false);s=m.session
	s.status.connect(func(msg:String):statuses.append(msg))
	if a[3]=="mismatch":
		await mismatch(port)
		print("COAST MIXED ",a[0]," p",S.PROTOCOL," checks=",checks," failed=",bad)
		s.close("");quit(0 if bad==0 else 1);return
	ck(S.PROTOCOL==30,"candidate p30")
	if host:
		s.open(true,"127.0.0.1",port,null,false,true,true)
		s.set_physics_process(false)
		s.island_tide_mm=0
		var solo:=at_edge(WEST_A,WEST_B,s._local_water_surface());s.positions[1]=solo
		test_wet(solo,0,"western cove before guest")
		s.interact_local();ck(s.cargo==[500,0] and s.ocean_used_ml==500,"western scoop while alone")
		s.positions[1]=S.Balance.TradeBase.TANK_FRONT;s.interact_local()
		ck(s.tank_units==500 and s.cargo==[0,0],"host pours prior to first join")
		s.set_physics_process(true);mark("late_admit")
	else:
		ck(await wait_for(func():return seen("late_admit")),"host completed first turn alone")
		s.open(false,"127.0.0.1",port)
	ck(await wait_for(func():return s.positions.size()==2 and s.trade_mode and not s.connecting and s.ocean_used_ml==500 and s.tank_units==500),"late guest receives existing world / water ledger")
	if s.positions.size()!=2:quit(3);return
	identify()
	await barrier("admitted");s.set_physics_process(false)
	await clock_at(0,"high")
	var high:=s._local_water_surface()
	var north:=at_edge(NORTH_A,NORTH_B,high)
	var east:=at_edge(EAST_A,EAST_B,high)
	ck(north.distance_to(east)>85 and north.y>120 and east.x>60,"actual remote north/east banks; >85 m apart")
	await place(north,east,"remote_wet")
	test_wet(north,0,"north high");test_wet(east,1,"east high")
	print("HIGH N=",north," E=",east," surface=",high)
	hud_state(true,false,"high")
	await barrier("simul_high");s.interact_local()
	await ledger([500,500],500,1500,"high_draw")
	s.interact_local();await create_timer(.20).timeout
	await ledger([500,500],500,1500,"full_repeat")
	var tank:=S.Balance.TradeBase.TANK_FRONT
	await place(tank,tank,"tank");s.interact_local()
	await ledger([0,0],1500,1500,"first_pour")
	await clock_at(S.SeaLevel.LOW_TIDE_MM,"low")
	await place(north,east,"old_dry")
	ck(not s.trade_can_draw_at(north,0) and not s.trade_can_draw_at(east,1),"old high tide edge either side now dry")
	hud_state(false,false,"dry former edge")
	s.interact_local();await create_timer(.20).timeout
	await ledger([0,0],1500,1500,"dry_no_draw")
	var low:=s._local_water_surface()
	var low_n:=at_edge(NORTH_A,NORTH_B,low);var low_e:=at_edge(EAST_A,EAST_B,low)
	ck(low_n.distance_to(north)>.50 and low_e.distance_to(east)>.50,"edge visibly moved >.50m along both banks")
	await place(low_n,low_e,"new_low")
	test_wet(low_n,0,"north low");test_wet(low_e,1,"east low")
	print("LOW N=",low_n," E=",low_e," surface=",low," shift=",low_n.distance_to(north),",",low_e.distance_to(east))
	s.hand_slot_local(0)
	ck(await wait_for(func():return s.trade_holding_compass(0) and s.trade_holding_compass(1)),"two compasses instead of vessels")
	hud_state(false,true,"compass at wet edge")
	await barrier("compasses");s.interact_local();await create_timer(.20).timeout
	await ledger([0,0],1500,1500,"compass_no_draw")
	s.hand_slot_local(1)
	ck(await wait_for(func():return s.hand_active_slot(0)==1 and s.hand_active_slot(1)==1),"both vessels restored")
	hud_state(true,false,"new low valid")
	await barrier("simul_low");s.interact_local()
	await ledger([500,500],1500,2500,"second_draw")
	# Let a fresh client reconnect after two distant real scoops with filled
	# vessels. Freeze the natural tide at its equivalent cycle phase, not flow.
	s.hand_slot_local(0)
	ck(await wait_for(func():return s.trade_holding_compass(0) and s.trade_holding_compass(1)),"both stow full coconut under compass")
	await barrier("pre_rejoin")
	if not host:s.close("")
	if host:
		ck(await wait_for(func():return s.positions.size()==1),"guest left")
		s._island_seconds=64.0;s.set_physics_process(true);mark("rejoin")
	else:
		ck(await wait_for(func():return seen("rejoin")),"host remained active");s.open(false,"127.0.0.1",port)
	ck(await wait_for(func():return s.positions.size()==2 and not s.connecting and s.island_tide_mm==S.SeaLevel.LOW_TIDE_MM and s.cargo==[500,500] and s.tank_units==1500 and s.ocean_used_ml==2500 and s.trade_holding_compass(1)),"same identity rejoins at low tide with original full vessel and shore ledger")
	identify()
	await barrier("rejoin_ok");s.set_physics_process(false)
	s.hand_slot_local(1)
	ck(await wait_for(func():return not s.trade_holding_compass(0) and not s.trade_holding_compass(1)),"vessels after rejoin")
	await place(tank,tank,"last_tank");s.interact_local()
	await ledger([0,0],2500,2500,"final_pour")
	print("COAST TWO MAIN ",a[0]," p",S.PROTOCOL," checks=",checks," failed=",bad)
	s.close("");quit(0 if bad==0 else 1)

