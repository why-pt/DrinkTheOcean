extends SceneTree
# Market/landing regression on the real island, not a mock collision scene.
const Base = preload("res://gameplay/trade_base_layout.gd")
const Buyers = preload("res://gameplay/trade_tourist.gd")
const Walk = preload("res://gameplay/buyer_walk_route.gd")
const Resident = preload("res://gameplay/resident_market_route.gd")
const Settlers = preload("res://gameplay/isle_resident_walkers.gd")
const Harbor = preload("res://gameplay/harbor_obstacles.gd")
const Resort = preload("res://gameplay/resort_obstacles.gd")
const Map = preload("res://gameplay/open_map.gd")
const Contact = preload("res://gameplay/actor_contact.gd")
var bad:=0
var checks:=0
var sampled:=0
var visited:=0
func _initialize()->void:
	_run.call_deferred()
func ck(ok:bool, note:String)->void:
	checks+=1
	if not ok:
		bad+=1
		printerr("FAIL ",note)
func lane(points:PackedVector2Array,props:Array,tide:float,name_:String)->void:
	var worst:=INF
	var wet:=false
	var where:=Vector2.ZERO
	var obstruction:Dictionary={}
	for k in range(1,points.size()):
		var start:=points[k-1];var end:=points[k]
		var n:=maxi(1,ceili(start.distance_to(end)/.095))
		for j in range(n+1):
			var p:=start.lerp(end,float(j)/n)
			sampled+=1
			if not Map.walkable(p,tide): wet=true
			for ob:Dictionary in props:
				var broad:float=maxf(float(ob.get("radius",0)),Vector2(ob.get("half",Vector2.ZERO)).length())+.55
				if p.distance_squared_to(ob.center)>broad*broad or float(ob.get("bottom",0))>=Contact.BODY_HEIGHT:continue
				var d:=Contact._distance(p,ob)
				if d<worst:
					worst=d;where=p;obstruction=ob
	ck(not wet and worst>=-.002,"%s: wet=%s worst=%.3f at=%s object=%s"%[name_,wet,worst,where,obstruction])
func legs(a:Vector2,b:Vector2)->PackedVector2Array:
	return PackedVector2Array([a,b])
func _run()->void:
	var main=load("res://Main.tscn").instantiate()
	root.add_child(main)
	main.set_physics_process(false)
	var island=main.trade_island
	island.visible=true;island.set_process(false)
	var t:float=Map.TIDE_FULL+.12
	for rank:int in [0,5,10]:
		var town:Dictionary={"port":rank,"beach":rank,"cabins":rank}
		var props:Array=Harbor.obstacles({"ad":rank},town)+Resort.obstacles(town,{"tower":rank,"statue":rank,"fountain":rank},rank)
		var dock:=Walk.harbor_entrance()
		var arrival_local:=PackedVector2Array(Settlers.DOCK)
		lane(dock,props,t,"public path→market r%d"%rank)
		lane(arrival_local,props,t,"dock→mainland r%d"%rank)
		ck(Map.PIER.has_point(arrival_local[0]) and arrival_local.has(Settlers.CHECK_IN),"manifest retains the gangway and check-in")
		ck(dock[0].distance_to(Map.EAST_COVE)<4.5 and dock[0].distance_to(Settlers.ARRIVAL)>12,"ordinary arrival starts at the east lookout, not the ferry")
		var walk_m:=dock[-1].distance_to(Base.QUEUE_HEAD)
		var checkin_m:=INF
		for i in range(1,dock.size()):
			walk_m+=dock[i-1].distance_to(dock[i])
			checkin_m=minf(checkin_m,Settlers.CHECK_IN.distance_to(Geometry2D.get_closest_point_to_segment(Settlers.CHECK_IN,dock[i-1],dock[i])))
		ck(checkin_m>=4.0,"no crossing of check-in lane: %.2f m"%checkin_m)
		var travel_s:=walk_m/Walk.SPEED
		ck(absf(walk_m-17.3015)<.2 and travel_s<Walk.DOCK_TRAVEL_MS/1000.0,"public route still fits the unchanged existing authority gate: %.2f m / %.2f s"%[walk_m,travel_s])
		if rank==0:print("ordinary path: ",snappedf(walk_m,.01)," m / ",snappedf(travel_s,.01)," s; check-in clearance ",snappedf(checkin_m,.01)," m")

		for side in 2:
			for short_ in [false,true]:
				lane(Walk.entrance(side,short_),props,t,"market approach %d/%s r%d"%[side,short_,rank])
		var leaving:=PackedVector2Array([Base.QUEUE_HEAD]);leaving.append_array(Walk.departure())
		lane(leaving,props,t,"market exit r%d"%rank)
		for k in 3:
			lane(legs(Base.APPROACH,Base.queue_slot(k)),props,t,"approach→queue %d r%d"%[k,rank])
		for h:Vector2 in Base.HOLDING_POINTS:
			lane(legs(Base.APPROACH,h),props,t,"yard→hold %s r%d"%[h,rank])
			for k in 3:
				lane(legs(h,Base.queue_slot(k)),props,t,"hold %s→queue %d r%d"%[h,k,rank])
		var offset:=Base.REGISTER.distance_to(Settlers.CHECK_IN)
		ck(offset>3.0,"separate transit and serving counters (%.2f)"%offset)
		# Distances to regular pedestrian/spare-cashier bypass, not a make-believe wall.
		var nearest:=INF
		for center:Vector2 in [Base.queue_slot(0),Base.queue_slot(1),Base.queue_slot(2)]:
			for j in range(1,Base.WATER_TO_MARKET.size()):
				nearest=minf(nearest,center.distance_to(Geometry2D.get_closest_point_to_segment(center,Base.WATER_TO_MARKET[j-1],Base.WATER_TO_MARKET[j])))
		ck(nearest>.56,"queue intersects player hauling lane: %.2f m"%nearest)
		var spare:=INF
		for center:Vector2 in Base.HOLDING_POINTS:
			for j in range(1,Base.WATER_TO_MARKET.size()):
				spare=minf(spare,center.distance_to(Geometry2D.get_closest_point_to_segment(center,Base.WATER_TO_MARKET[j-1],Base.WATER_TO_MARKET[j])))
		ck(spare>.60,"waiting yard intersects player hauling lane: %.2f m"%spare)
		if rank==10:print("worker to FIFO / waiting spot: ",snappedf(nearest,.01)," / ",snappedf(spare,.01)," m")

		if rank==10:
			var homes:=4
			for id in 10:
				var p:=Resident.home_anchor(id,homes)
				var job:=Resident.make_plan(id,homes,p,t,props)
				ck(not job.is_empty(),"resident home %d connected"%id)
				if job.is_empty():continue
				for dt in 2000:
					Resident.advance(job,.12,t,props)
					if job.arrived or job.blocked:break
				ck(job.arrived and not job.blocked,"actual home→market %d"%id)
				var rev:=Resident.make_return(job,Base.QUEUE_HEAD)
				ck(not rev.is_empty(),"actual head has return %d"%id)
				if rev.is_empty():continue
				for dt in 2000:
					Resident.advance(rev,.12,t,props)
					if rev.arrived or rev.blocked:break
				ck(rev.arrived and not rev.blocked and Vector2(rev.at).distance_to(p)<.005,"actual market→home %d"%id)
	# Exercise all ten original skins through the real entrance and guarded departure.
	# Force a continuous scene: an initial, late-join snapshot is explicitly stationary.
	island.update_tourism({"port":10,"beach":10,"cabins":10},10)
	for id in 10:
		island.last_served=-1
		island.update_state(10000,10000,2000,12000,id,false,0,0,t)
		island.update_state(10000,10000,2000,12000,id,false,0,1,t)
		var actor=island.waiting.get(id)
		ck(is_instance_valid(actor) and island.walking_in.has(id),"real arrival for "+Buyers.DISPLAY_NAMES[id])
		if not is_instance_valid(actor):continue
		var birth:Vector2=island._buyer_position(actor)+island._queue_origin()
		ck(birth.distance_to(Walk.harbor_entrance()[0])<.001 and not Map.PIER.has_point(birth),"not spawned on ferry: "+Buyers.DISPLAY_NAMES[id])
		var elapsed:=0.0
		for frame in 720:
			elapsed+=1.0/30.0
			island._process(1.0/30.0)
			if not island.walking_in.has(id) and island._buyer_position(actor).distance_to(island._queue_slot(0))<.003:break
		ck(absf(elapsed-10.50)<.15 and elapsed<=Walk.DOCK_TRAVEL_MS/1000.0,"physical walk matches host ETA: %.2fs"%elapsed)
		ck(not island.walking_in.has(id) and island._buyer_position(actor).distance_to(island._queue_slot(0))<.003,"arrived at new head "+Buyers.DISPLAY_NAMES[id])
		island.update_state(10000,10000,1500,12000,id+1,false,0,0,t)
		ck(island.walking_out.has(actor),"successful sale keeps same actor "+Buyers.DISPLAY_NAMES[id])
		for frame in 480:
			island._process(1.0/30.0)
			if not island.walking_out.has(actor):break
		ck(not island.walking_out.has(actor) and actor.is_queued_for_deletion(),"same actor walked away "+Buyers.DISPLAY_NAMES[id])
		visited+=1
	print("WORK ISLAND NPC QA checks=",checks," route_samples=",sampled," market_styles=",visited," errors=",bad)
	quit(0 if bad==0 else 1)
