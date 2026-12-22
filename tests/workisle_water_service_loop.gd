extends SceneTree
## Whole Main, no world disk writes. Desktop feeds actual E/P through the viewport;
## headless covers the same host-authoritative endpoints, not OS keyboard capture.
const Session=preload("res://network/session.gd")
const Balance=Session.Balance
const Base=Balance.TradeBase
const Map=Session.OpenMap
const Wet=Session.ShoreIntake
const G=Session.Growth
const OLD_TANK:=Vector2(-2.50,-1)
var s:Session
var m:Node
var desktop:=false
var checks:=0
var bad:=0
func _initialize()->void: call_deferred("go")
func ck(ok:bool,n:String)->void:
	checks+=1
	if not ok: bad+=1;printerr("FAIL: ",n)
func at(p:Vector2)->void:
	s.positions[1]=p;s.feet_y[1]=Map.foot_y(p);s._vertical_speed.clear();m._refresh()
func key(k:Key)->void:
	if not desktop:
		if k==KEY_P:s.market_work_local(int(s.market.built))
		else:s.interact_local(k==KEY_F)
		return
	var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=true;root.push_input(e)
	var up:=e.duplicate() as InputEventKey;up.pressed=false;root.push_input(up)
func check_pipe(route:int)->void:
	var spec: Array=G.ROUTES[route]
	ck(spec.size()==5 and spec.front()==Balance.TRADE_TANK and spec.back()==Balance.TRADE_REGISTER,"art and four construction stages start at real tank/end at cashier")
	s.tokens=400*Session.TradeRules.SUBUNITS_PER_TOKEN;s.market.route=route;s.market.built=0;s.market.filter=0;s.market.pressure=100;s._send_world(false)
	var visual:PackedVector3Array=m.trade_island.pipeline._routes[route]
	ck(visual.size()==spec.size(),"same endpoint count in visible route")
	var before:=s.tokens
	for idx in 4:
		var pos:Vector2=spec[idx+1];var v:Vector3=visual[idx+1]
		ck(Vector2(v.x,v.z).is_equal_approx(pos) and absf(v.y-Map.ground_y(pos)-.16)<.003,"visible pipe and authoritative joint coincide on terrain")
		at(Balance.TRADE_SHOP);key(KEY_P)
		ck(s.market.built==idx,"shop cannot advance a remote joint")
		ck(s.market_work_position().is_equal_approx(pos),"P offered at next socket")
		# Pick a genuine, unblocked operator stance among installed obstacles.
		var stance:=Vector2.INF
		for k in 48:
			var candidate:=pos+Vector2.from_angle(k*TAU/48.0)*.62
			var prev:=candidate+Vector2(.016,.017)
			if Map.walk(prev,candidate,s._local_water_surface(),s._trade_obstacles()).distance_to(candidate)<.002:
				stance=candidate;break
		ck(stance.is_finite(),"operator can reach valve from open floor")
		if not stance.is_finite():return
		at(stance);key(KEY_P)
		ck(s.market.built==idx+1,"actual P constructs joint in the correct order")
	ck(before-s.tokens==G.route_total_price(route)*Session.TradeRules.SUBUNITS_PER_TOKEN,"exact published total, no extra charge")
	var wallet:=s.tokens
	s.market.pressure=24;s._send_world(false);key(KEY_P);key(KEY_P)
	ck(s.market.pressure==100 and s.market.built==4 and s.tokens==wallet,"outlet flushes once; no duplicate stage/charge")
func go()->void:
	desktop=DisplayServer.get_name()!="headless"
	m=load("res://Main.tscn").instantiate();root.add_child(m);s=m.session
	s.open(true,"127.0.0.1",46879,null,false,true,true)
	if not s.peer: printerr("fixture cannot open local host");quit(2);return
	s.set_physics_process(false);m.set_physics_process(false);await process_frame
	if desktop:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	ck(m.trade_active,"real trade main")
	var tank=m.trade_island.tank_dressing
	var frame:Vector2=Balance.TRADE_TANK+Vector2(-.32,-.30)
	ck(absf(tank.global_position.y-Map.ground_y(frame))<.003 and Vector2(tank.global_position.x,tank.global_position.z).distance_to(frame)<.002,"tank and cap on the actual terrain datum")
	var old:Vector2=Vector2.INF
	for epoch in 2:
		s.island_tide_mm=120 if epoch==0 else -180
		if epoch==1:
			s.ocean_used_km3=int(float(Session.OceanVolume.TOTAL_KM3)*.95);s.ocean_used_ml=0;s._sync_trade_ocean_preview()
		s._send_world(false)
		var surface:=s._local_water_surface()
		var p:=Wet.edge_at_x(Wet.CENTER_X,surface)+Vector2(0,.27)
		ck(absf(m.trade_island.sea.global_position.y+m.trade_island.sea.mesh.center_offset.y-surface)<.003,"visible sea agrees with authority")
		var before:=s.ocean_used_ml;var old_tank:=s.tank_units
		at(Session.DRINK_AT);key(KEY_E);ck(s.ocean_used_ml==before and s.cargo[0]==0,"E at the old dry station does nothing")
		if epoch==1:
			ck(old.distance_to(p)>.6,"actual waterline retreated")
			at(old);key(KEY_E);ck(s.ocean_used_ml==before and s.cargo[0]==0,"last wet shore is dry; E is denied")
		at(p)
		var probe:=s.trade_intake_probe(p,0)
		ck(probe.ok and Map.ground_y(Vector2(probe.target.x,probe.target.z))<surface-.045,"target underwater, not a sand hotspot")
		key(KEY_E);key(KEY_E)
		ck(s.cargo[0]==500 and s.ocean_used_ml==before+500,"full coconut cannot multicharge")
		at(OLD_TANK);key(KEY_E);ck(s.tank_units==old_tank and s.cargo[0]==500,"decommissioned pad cannot pour or refill")
		at(Base.TANK_FRONT);key(KEY_E);key(KEY_E)
		ck(s.cargo[0]==0 and s.tank_units==old_tank+500 and s.ocean_used_ml==before+500,"relocated tank receives 500mL exactly once")
		var gauge=m.trade_island.tank_water;var ratio:=float(s.tank_units)/s.tank_capacity()
		ck(absf(gauge.global_position.y-tank.global_position.y-.265-.465*ratio)<.003,"barrel and moving fill indicator share terrain datum")
		old=p
	for route in 2:check_pipe(route)
	s.close("");print("WORK ISLAND WATER/SERVICE ","viewport E/P" if desktop else "headless Session", " checks=",checks," failures=",bad);quit(0 if bad==0 else 1)
