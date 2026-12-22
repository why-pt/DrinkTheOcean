extends SceneTree
# Isolated gameplay regression for the western road and both rest stops.
const S=preload("res://network/session.gd")
const Ring=preload("res://gameplay/isle_west_ring.gd")
const Map=S.OpenMap
const Contact=S.ActorContact
const Housing=preload("res://gameplay/isle_housing_layout.gd")
const Lots=preload("res://economy/isle_build_lots.gd")
const Biomes=preload("res://gameplay/north_biomes.gd")
const Grass=preload("res://gameplay/isle_grass_cover.gd")
const HIGH:=Map.TIDE_FULL+.12
var checks:=0
var bad:=PackedStringArray()
func _initialize()->void: call_deferred("_run")
func ck(value:bool,label:String)->void:
	checks+=1
	if not value:
		bad.append(label)
		if bad.size()<=25:printerr("FAIL: ",label)
func wait_for(pred:Callable,count:=160)->bool:
	for i in count:
		if pred.call():return true
		await create_timer(.014).timeout
	return false
func _kit(s:S)->void:
	s.trade_mode=true
	s.tourism={"port":10,"beach":10,"cabins":10}
	s.attractions={"statue":10,"tower":10,"fountain":10}
	s.spicy_stall_level=10
	s.plot_lots=[4,4,4]
func _geometry(s:S)->void:
	var solid:=s._trade_obstacles()
	var total:=0.0
	for curve in Ring.sampled_paths():
		for i in curve.size()-1:
			var a:=curve[i]
			var b:=curve[i+1]
			var across:Vector2=(b-a).normalized().orthogonal()
			total+=a.distance_to(b)
			for offset:float in [-.42,0.0,.42]:
				var p:=a+across*offset
				var q:=b+across*offset
				ck(Map.foot_y(p)>HIGH+.08 and Map.walkable(p,HIGH),"lane dry at %s"%p)
				ck(Map.walk(p,q,HIGH,solid).distance_to(q)<.002,"walk forward %s to %s"%[p,q])
				ck(Map.walk(q,p,HIGH,solid).distance_to(p)<.002,"walk back %s to %s"%[q,p])
				ck(not Lots.in_reserved_footprint(p,.75),"reserved lot clear of lane "+str(p))
				for c:Vector2 in Housing.SITES:
					ck(c.distance_to(p)>3.1,"houses and doors clear of lane "+str(p))
	var near:=INF
	for a in range(Biomes.PATH_ANCHORS[1].size()-1):
		var route:Array=Biomes.PATH_ANCHORS[1]
		for i in 12:
			var p:Vector2=route[a].cubic_interpolate(route[a+1],route[maxi(a-1,0)],route[mini(a+2,route.size()-1)],float(i)/11.)
			near=minf(near,Ring.WEST_FORK.distance_to(p))
	ck(near<.4 and Biomes.PATH_ANCHORS[3].has(Ring.NORTH_FORK),"ties into two real old ribbon centers")
	ck(total>55. and total<120.,"substantial new branch length")
	print("WEST RING measured footpath xz metres=",snappedf(total,.01)," source junction delta=",near)
	var forest:=Biomes.new()
	root.add_child(forest)
	var linked:=0
	for row in forest._positions:
		ck(not Ring.clears_plant(row.position,int(row.kind)),"decorative plant exits keep-clear")
		if row.position.distance_to(Ring.GROVE)<11.0:linked+=1
	ck(linked>4,"keep shelter scenery beyond path rather than deforesting")
	await process_frame
	forest.queue_free()
func _bench(s:S)->void:
	var bench:=Ring.point(Ring.WEST_VIEW,Ring.VIEW_YAW,Ring.LOOKOUT_BENCH)
	var approach:=Ring.point(Ring.WEST_VIEW,Ring.VIEW_YAW,Ring.LOOKOUT_BENCH+Vector2(-1.07,0.0))
	var toward:=approach.direction_to(bench)
	s.positions[1]=approach
	var block:=Map.walk(approach,bench,HIGH,s._trade_obstacles())
	ck(block.distance_to(bench)>.895 and block.distance_to(approach)>.035,"real west bench collision and usable approach")
	ck(s._start_jump(1),"jump from bench approach")
	for i in 100:
		var p:Vector2=s.positions[1]
		s._move_trade_actor(1,toward if p.distance_to(bench)>.145 and i<28 else Vector2.ZERO,1.0/60,HIGH)
	var p:Vector2=s.positions[1]
	ck(not s.actor_airborne(1) and p.distance_to(bench)<.36 and absf(s.actor_foot_y(1)-Map.foot_y(p)-Ring.JUMP_PAD)<.014,
		"lands on bench not through it; pose %s %f height %f"%[p,p.distance_to(bench),s.actor_foot_y(1)-Map.foot_y(p)])
	s.positions.clear()
	s.feet_y.clear()
	s._vertical_speed.clear()
func _run()->void:
	var isolated:=S.new()
	_kit(isolated)
	await _geometry(isolated)
	_bench(isolated)
	isolated.free()
	var h:=S.new()
	h.name="Session";root.add_child(h)
	var scope:=Node.new();scope.name="Guest";root.add_child(scope)
	set_multiplayer(SceneMultiplayer.new(),scope.get_path())
	var g:=S.new();g.name="Session";scope.add_child(g)
	var port:=int(OS.get_environment("GAME_TEST_PORT"))
	if port<=0:port=43394
	h.open(true,"127.0.0.1",port,null,false,true)
	g.open(false,"127.0.0.1",port)
	var joined:=await wait_for(func():return g.positions.size()==2 and h.positions.size()==2 and g.trade_mode)
	ck(joined,"real ENet peers admitted")
	if joined:
		_kit(h)
		var id:=g.multiplayer.get_unique_id()
		var shade:=Ring.point(Ring.GROVE,Ring.GROVE_YAW,Ring.ROOF)
		h.positions[id]=shade
		h._send_world()
		ck(await wait_for(func():return Vector2(g.positions.get(id,Vector2.INF)).distance_to(shade)<.006),"guest arrives beneath canopy")
		ck(g.plot_lots==[4,4,4],"guest sees all plots intact")
		g.jump_local()
		ck(await wait_for(func():return g.actor_airborne(id) and g.feet_y.has(id)),"guest jump at new rest point is replicated")
		var peak:=0.0
		for i in 48:
			peak=maxf(peak,g.actor_foot_y(id)-Map.foot_y(shade))
			if i>12 and not g.actor_airborne(id):break
			await create_timer(.012).timeout
		ck(peak>.21 and peak<Ring.ROOF_BOTTOM-Contact.BODY_HEIGHT+.019 and not g.actor_airborne(id),"roof limits guest jump, then solid landing; peak="+str(peak))
		h.positions[1]=Ring.WEST_VIEW
		h.jump_local()
		ck(await wait_for(func():return g.actor_airborne(1) and g.actor_foot_y(1)>Map.foot_y(Ring.WEST_VIEW)+.52),"open lookout allows full jump and remote view")
	g.close("")
	h.close("")
	print("WEST RING checks=",checks," errors=",bad.size())
	quit(0 if bad.is_empty() else 1)
