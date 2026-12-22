extends SceneTree
## Distinct, real ENet peers under isolated profile, no world disk writes; host fixtures place actors.
## The integration activates a working compass visually; this checks its READ-ONLY rules.
const S=preload("res://network/session.gd")
const C=preload("res://gameplay/compass_targets.gd")
const B=S.Balance.TradeBase
var h:=S.new()
var g:=S.new()
var compass:=C.new()
var guest_compass:=C.new()
var n:=0
var bad:=0
func _initialize()->void:call_deferred("go")
func ck(ok:bool,msg:String)->void:
	n+=1
	if not ok:bad+=1;printerr("FAIL: ",msg)
func until(check:Callable)->bool:
	for i in 200:
		if check.call():return true
		await create_timer(.02).timeout
	return false
func current(key:StringName=&"")->Dictionary: return compass.resolve(h,0,h.positions[1],key)
func walk_target(which:StringName,from:Vector2)->bool:
	h.positions[1]=from;h.feet_y.clear();h._vertical_speed.clear()
	var p:=from;var v:=0.0
	for tick in 750:
		var r:=current(which)
		if r.is_empty():return false
		if bool(r.satisfied):return true
		var waypoint:=Vector2(r.waypoint)
		var dest:=p.move_toward(waypoint,.27)
		var actual:=S.OpenMap.walk(p,dest,h.trade_sea_surface_y(),h._trade_obstacles())
		if p.distance_to(actual)<.001:
			printerr("way blocked: ",which," at ",p," waypoint ",waypoint," destination ",r.position);return false
		v+=p.distance_to(actual);p=actual;h.positions[1]=p
	print("too long path ",which," walked ",v," final ",p," next ",current(which));return false
func go()->void:
	h.name="Session";root.add_child(h)
	var scope:=Node.new();scope.name="GuestSide";root.add_child(scope);set_multiplayer(SceneMultiplayer.new(),scope.get_path());g.name="Session";scope.add_child(g)
	var port:=46891
	h.open(true,"127.0.0.1",port,null,false,true,true);h.set_physics_process(false)
	h.island_tide_mm=120
	ck(h.positions[1]==B.SPAWNS[0],"frozen work island spawn")
	ck(current().get("target_key",&"")==&"water" and not current().get("satisfied",false),"guide from first-person spawn to water, not sand")
	ck(current().get("position",Vector2.INF)==S.ShoreIntake.edge_at_x(S.ShoreIntake.CENTER_X,h.trade_sea_surface_y()),"target exact live shoreline")
	ck(walk_target(&"water",B.SPAWNS[0]),"fresh coconut: physically follow arrow until E valid")
	var old:Vector2=h.positions[1]
	h.hand_slot_local(0)
	ck(h.trade_holding_compass(0) and current().get("satisfied",false) and "сосуд" in current().get("title",""),"compass in hand still locates water and requests vessel at wet target")
	h.interact_local();ck(h.cargo[0]==0 and h.ocean_used_ml==0,"compass cannot scoop")
	h.hand_slot_local(1)
	var before:=[h.tokens,h.tank_units,h.cargo.duplicate(),h.ocean_used_km3,h.ocean_used_ml,h.served_count,h.odd_remaining_ms]
	for i in 25:current()
	ck(before==[h.tokens,h.tank_units,h.cargo,h.ocean_used_km3,h.ocean_used_ml,h.served_count,h.odd_remaining_ms],"25 observations never draw, sell or award")
	h.interact_local();ck(h.cargo[0]==500 and current().get("target_key",&"")==&"tank","real scoop switches to physical tank")
	ck(walk_target(&"tank",old),"from water to legal tank E")
	h.hand_slot_local(0);ck(current().get("target_key",&"")==&"tank" and "сосуд" in current().get("title",""),"compass guides existing load; never pretends to pour without vessel")
	h.interact_local();ck(h.tank_units==0 and h.cargo[0]==500,"compass cannot pour")
	h.hand_slot_local(1);h.interact_local();ck(h.tank_units==500 and current().get("target_key",&"")==&"sale","real pour points to cashier")
	ck(walk_target(&"sale",h.positions[1]),"from tank to legal cashier E")
	h.interact_local();ck(h.served_count==1 and h.register_tokens>0,"real sale")
	h.register_tokens=16*S.TradeRules.SUBUNITS_PER_TOKEN
	ck(current().get("target_key",&"")==&"collect","existing first-upgrade tutorial wins over loop")
	h.interact_local(true);ck(current().get("target_key",&"")==&"workshop","actual collection unlocks guide to bucket")
	ck(walk_target(&"workshop",h.positions[1]),"from cashier to legal workshop E")
	h.purchase_local("bucket",0)
	h.buckets[0]=true;h.trade_tool_tiers[0]=1
	h.market.route=1;h.market.built=2;h.tokens=10*S.TradeRules.SUBUNITS_PER_TOKEN
	var join:=current(&"pipe");ck(join.position==S.Growth.ROUTES[1][3],"selected pipeline points to actual next paid socket, not fixed register")
	h.market.built=4;h.market.pressure=100
	ck(current(&"pipe").is_empty(),"complete and working pipe not offered for repair")
	h.market.pressure=20;ck(current(&"pipe").get("position",Vector2.INF)==B.REGISTER,"low pressure uses actual service outlet")
	h.ocean_used_km3=int(float(S.OceanVolume.TOTAL_KM3)*.95);h.ocean_used_ml=0;h.island_tide_mm=-180;h.positions[1]=old;h._send_world(false)
	var retreat:=current(&"water");ck(not retreat.get("satisfied",true) and Vector2(retreat.get("position",Vector2.INF)).distance_to(old)>.6,"former wet point now dry; no false E")
	ck(walk_target(&"water",old),"can walk to truly receded sea")
	h._vertical_speed[1]=2.;ck(not current(&"water").get("satisfied",false),"wet but airborne is not a valid contact");h._vertical_speed.clear()
	ck(compass.resolve(h,5,h.positions[1]).is_empty() and compass.resolve(h,0,Vector2.INF).is_empty(),"invalid state never points north arbitrarily")
	h.courier_done=1;h.courier_remaining_ms=54000;h.positions[1]=B.WATER_TO_MARKET.back()
	ck(current().get("target_key",&"")==&"courier" and current().get("position",Vector2.INF)==S.Activities.courier_destination(1),"active shared assignment overrides shops/intro")
	ck(current(&"water").get("target_key",&"")==&"water","explicit valid selection wins over automatic assignment")
	ck(walk_target(&"courier",B.WATER_TO_MARKET.back()),"follow actual trails to far-bay courier, collision checked throughout")
	h.odd_remaining_ms=42000;h.cargo[0]=3000;h._send_world(false)
	ck(current().get("target_key",&"")==&"odd_timed" and current().get("position",Vector2.INF)==S.OddOrders.DELIVERY_AT,"active water order leads to real delivery with 3 L")
	h.cargo[0]=0;h._send_world(false)
	var refill:=current()
	var coast_target:Vector2=refill.get("position",Vector2.INF)
	ck(refill.get("target_key",&"")==&"odd_timed" and coast_target.is_finite() and absf(S.OpenMap.ground_y(coast_target)-h.trade_sea_surface_y())<.005,"empty active order leads to an actual wet local coast, not necessarily the tutorial beach")
	h.cargo[0]=500;h._send_world(false)
	ck(current().get("position",Vector2.INF)==B.TANK_FRONT,"non-refillable partial bucket is first emptied, not sent to impossible delivery")
	h.cargo[0]=0;h.buckets=[false,true];h.trade_tool_tiers=[0,1]
	ck(current().get("position",Vector2.INF)==B.TANK_TO_WORKSHOP.back(),"an undersized coconut is sent to get a real 3 L vessel")
	h.buckets=[true,false];h.trade_tool_tiers=[1,0]
	h.odd_remaining_ms=0;h.courier_remaining_ms=0;h.positions[1]=B.SPAWNS[0];h.cargo=[0,0];h._send_world(false)
	h.set_physics_process(true);g.open(false,"127.0.0.1",port);ck(await until(func():return g.trade_mode and h.positions.size()==2 and g.positions.size()==2 and not g.connecting),"real two-peer fixture")
	if h.positions.size()==2 and g.positions.size()==2:
		var gid:=g.multiplayer.get_unique_id();h.set_physics_process(false);g.set_physics_process(false)
		h.courier_done=2;h.courier_remaining_ms=38000;h._send_world(false)
		ck(await until(func():return g.courier_done==2 and g.courier_remaining_ms>0),"guest receives live task")
		var gf:=guest_compass.resolve(g,1,g.positions[gid]);ck(gf.target_key==current().get("target_key",&"") and gf.position==current().get("position",Vector2.INF),"guest and host agree on shared destination")
		h.courier_remaining_ms=0;h.cargo=[500,0];h.tank_units=0;h._send_world(false)
		ck(await until(func():return g.cargo[0]==500 and g.courier_remaining_ms==0 and not g.buckets[1]),"guest receives own and partner vessels")
		g.hand_slot_local(0)
		ck(await until(func():return h.trade_holding_compass(1) and g.trade_holding_compass(1)),"guest actually switched to compass through host")
		gf=guest_compass.resolve(g,1,g.positions[gid]);ck(current().get("target_key",&"")==&"tank" and gf.target_key==&"water","personal container routes differ without forcing the partner")
	ck(compass.resolve(h,0,S.OpenMap.VIEW_MAX+Vector2.ONE).is_empty(),"no made-up target for an actor beyond playable bounds")
	h.trade_tool_tiers[0]=1;h.buckets[0]=true;h.ocean_used_km3=S.OceanVolume.TOTAL_KM3;h.ocean_used_ml=0;h._sync_trade_ocean_preview();h.cargo=[0,0];h.tank_units=0;h.register_tokens=0;h.tokens=0;h._send_world(false)
	ck(current().is_empty(),"empty ocean with no cargo, order or sale has no phantom destination")
	g.close("");h.close("");ck(compass.resolve(h,0,Vector2.ZERO).is_empty(),"disconnected world has no stale direction")
	print("COMPASS LIVE RULES checks=",n," failures=",bad);quit(0 if bad==0 else 1)
