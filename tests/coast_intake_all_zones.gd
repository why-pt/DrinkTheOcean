extends SceneTree
# Geometry, compass continuity, solo and two-player public E on the real terrain.
const S=preload("res://network/session.gd")
const C=preload("res://gameplay/compass_targets.gd")
const Map=S.OpenMap
const Wet=S.ShoreIntake
var h:=S.new()
var g:=S.new()
var c:=C.new()
var gid:=0
var checks:=0
var bad:=0
var wet_checks:=0
var route_checks:=0
func _initialize()->void:run.call_deferred()
func ck(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		bad+=1
		if bad<25:printerr("FAIL: ",what)
func until(pred:Callable)->bool:
	for i in 200:
		if pred.call():return true
		await create_timer(.02).timeout
	return false
func sample(i:int,level:float,t:=.5,gap:=0.)->Vector2:
	var a:Vector2=Map.DRY_RIM[i];var b:Vector2=Map.DRY_RIM[(i+1)%Map.DRY_RIM.size()]
	var e:Vector2=(b-a).normalized()
	return a.lerp(b,t)+Vector2(e.y,-e.x)*(-level/Map.SHORE_SLOPE-gap)
func pose(s:S,id:int,at:Vector2)->void:
	s.positions[id]=at;s.feet_y.erase(id);s._vertical_speed.erase(id)
func placeboth(a:Vector2,b:Vector2)->void:
	pose(h,1,a);pose(h,gid,b)
	h._send_world(false);h.apply_island_state.rpc(h.island_event,h.island_tide_mm)
	h.apply_positions.rpc(h.positions,h.feet_y,h._vertical_speed.keys())
func follow(from:Vector2)->void:
	pose(h,1,from)
	var first:=c.resolve(h,0,from,&"water")
	ck(not first.is_empty(),"compass has coast above "+str(from))
	if first.is_empty():return
	ck(first.position.distance_to(from)<from.distance_to(Wet.POST_SITE)*.8,"remote coast stays in current area from "+str(from)+" got "+str(first.position))
	var p:=from
	for tick in 420:
		var step:=c.resolve(h,0,p,&"water")
		if step.is_empty():break
		if step.satisfied:
			ck(h.trade_intake_probe(p,0).ok,"navigator reached an actual legal stance")
			route_checks+=1;return
		var goal:=p.move_toward(step.waypoint,.32)
		var next:=Map.walk(p,goal,h.trade_sea_surface_y(),h._trade_obstacles())
		if next.distance_to(p)<.001:break
		p=next;pose(h,1,p)
	ck(false,"route stuck from "+str(from)+" at "+str(p))
func run()->void:
	h.name="Session";root.add_child(h)
	var port:=40600+OS.get_process_id()%1000
	h.open(true,"127.0.0.1",port,null,false,true,true);h.set_physics_process(false)
	h.island_tide_mm=120
	var high:=h.trade_sea_surface_y()
	var scopes:={}
	for phase in 2:
		if phase:
			h.ocean_used_km3=int(float(S.OceanVolume.TOTAL_KM3)*.95);h.ocean_used_ml=0;h.island_tide_mm=-180;h._sync_trade_ocean_preview()
		var level:=h.trade_sea_surface_y()
		for i in Map.DRY_RIM.size():
			for t:float in [.19,.5,.81]:
				var p:=sample(i,level,t)
				# At concave joins an offset from one segment can fall on the
				# OTHER arm. It is not the true coast and isn't counted.
				if absf(Map.ground_y(p)-level)>.003 or Map.PIER.has_point(p) or not Map.walkable(p,level):continue
				var hit:=Wet.evaluate(p,level,0,true,Map.foot_y(p))
				ck(hit.ok,"physical shoreline segment %d at %s phase %d should be open"%( [i,p,phase] ))
				if not hit.ok:continue
				ck(Map.ground_y(Vector2(hit.target.x,hit.target.z))<=level-Wet.WET_SAMPLE_DEPTH+.001,"valid hand target submerged")
				wet_checks+=1;scopes[i]=true
	# Use far banks with real obstacles and the actual host-authoritative E.
	var sectors:Array[int]=[]
	for i in Map.DRY_RIM.size():
		var a:=sample(i,high)
		if a.x>55 and a.y>32 and a.y<50 and not sectors.has(i):sectors.append(i);break
	for i in Map.DRY_RIM.size():
		var a:=sample(i,high)
		if a.y>120 and a.x>0:sectors.append(i);break
	for i in Map.DRY_RIM.size():
		var a:=sample(i,high)
		if a.x < -58 and a.y>35 and a.y<59:sectors.append(i);break
	ck(sectors.size()==3 and scopes.size()==Map.DRY_RIM.size() and wet_checks>425,"many independent east/north/west/south segments")
	h.ocean_used_km3=0;h.ocean_used_ml=0;h.island_tide_mm=120;h._sync_trade_ocean_preview()
	for i:int in sectors:
		var p:=sample(i,high,.5,.18);pose(h,1,p);h.cargo=[0,0];var prev:=h.ocean_used_ml
		ck(h.trade_can_draw_at(p,0),"real open distant bank "+str(p))
		h.interact_local();h.interact_local()
		ck(h.cargo[0]==500 and h.ocean_used_ml==prev+500,"actual solo E debits exactly .5 L")
		h.cargo=[0,0]
		var dry:=sample(i,high,.5,1.35);pose(h,1,dry);prev=h.ocean_used_ml;h.interact_local()
		ck(h.ocean_used_ml==prev and h.cargo[0]==0,"no collection on dry sand")
		pose(h,1,p);h.feet_y[1]=Map.foot_y(p)+.42;h._vertical_speed[1]=.9;h.interact_local()
		ck(h.ocean_used_ml==prev and h.cargo[0]==0,"no draw while jumping")
		var n:Vector2=(sample(i,high,.5)-p).normalized()
		var wall:Dictionary={"center":p+n*.12,"half":Vector2(.035,2.),"yaw":-n.angle(),"bottom":-2.0,"top":2.5}
		ck(not Wet.evaluate(p,high,0,true,Map.foot_y(p),[wall]).ok,"continuous wall cannot be reached through on "+str(p))
		var lowrail:Dictionary=wall.duplicate();lowrail.bottom=2.
		ck(Wet.evaluate(p,high,0,true,Map.foot_y(p),[lowrail]).ok,"overhead canopy does not block the arm below it")
		ck(not Wet.evaluate(sample(i,high,.5,.84),high,0,true,Map.foot_y(sample(i,high,.5,.84))).ok and Wet.evaluate(sample(i,high,.5,.84),high,S.ScoopGear.HOSE,true,Map.foot_y(sample(i,high,.5,.84))).ok,"hose has earned reach at remote coast")
	ck(not Wet.evaluate(Vector2(3.9,-5.7),high,0,true,Map.foot_y(Vector2(3.9,-5.7))).ok,"cannot draw through the ferry pier")
	h.cargo=[0,0];h.ocean_used_ml=0
	for from:Vector2 in [Vector2(36,46),Vector2(-32,48),Vector2(-8,100),Vector2(17,117),Vector2(54,75)]:
		follow(from)
	# Two true ENet endpoints, different coves and simultaneous action.
	var sub:=Node.new();sub.name="Other";root.add_child(sub);set_multiplayer(SceneMultiplayer.new(),sub.get_path())
	g.name="Session";sub.add_child(g);h.set_physics_process(true);g.open(false,"127.0.0.1",port)
	ck(await until(func():return not g.connecting and h.positions.size()==2 and g.positions.size()==2 and g.trade_mode),"P29 guest admitted")
	if h.positions.size()==2:
		h.set_physics_process(false);g.set_physics_process(false);gid=g.multiplayer.get_unique_id()
		var s1:int=sectors[0];var s2:int=sectors[1];var level:=h.trade_sea_surface_y()
		var a:=sample(s1,level,.31,.16);var b:=sample(s2,level,.74,.16)
		placeboth(a,b)
		ck(await until(func():return g.positions.get(gid,Vector2.INF)==b and g.trade_can_draw_at(b,1)),"guest prompt agrees at far north")
		var prev:=h.ocean_used_ml;h.interact_local();g.interact_local();g.interact_local()
		ck(await until(func():return g.cargo==[500,500] and g.ocean_used_ml==prev+1000),"simultaneous shores don't duplicate volume")
		h.cargo=[0,0];h.ocean_used_km3=int(float(S.OceanVolume.TOTAL_KM3)*.95);h.ocean_used_ml=0;h.island_tide_mm=-180;h._sync_trade_ocean_preview();placeboth(a,b)
		ck(await until(func():return is_equal_approx(g.trade_sea_surface_y(),h.trade_sea_surface_y()) and not g.trade_can_draw_at(b,1)),"old wet north bank is now dry on both hosts")
		h.interact_local();g.interact_local();await create_timer(.12).timeout
		ck(h.ocean_used_ml==0 and h.cargo==[0,0],"old spot yields zero after recession")
		var low:=h.trade_sea_surface_y();a=sample(s1,low,.31,.16);b=sample(s2,low,.74,.16);placeboth(a,b)
		ck(await until(func():return g.positions.get(gid,Vector2.INF)==b and g.trade_can_draw_at(b,1)),"new remote wet line agrees")
		h.interact_local();g.interact_local()
		ck(await until(func():return g.ocean_used_ml==1000 and g.cargo==[500,500]),"net low tide new scoop works each side")
	g.close("");h.close("")
	print("COAST ALL ZONES checks=",checks," failures=",bad," shoreline samples=",wet_checks," unique segments=",scopes.size()," remote compass walks=",route_checks)
	quit(1 if bad else 0)
