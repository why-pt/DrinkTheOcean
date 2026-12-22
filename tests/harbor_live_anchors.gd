extends SceneTree
const S=preload("res://network/session.gd")
const Base=preload("res://gameplay/trade_base_layout.gd")
var s:S
var m:Node
var failures:=PackedStringArray()
func _initialize()->void: call_deferred("_run")
func ck(ok:bool,what:String)->void:
	if not ok: failures.append(what)
func go(target:Vector2)->Vector2:
	for tick in 240:
		var at:Vector2=s.positions[1]; var dir:=target-at
		if dir.length()<.026: break
		var surface:=s._local_water_surface()
		var step:=3.5*S.OpenMap.walk_speed(at,surface)/60.
		s._move_trade_actor(1,dir.normalized()*minf(1.0,dir.length()/step),1./60.,surface)
	return s.positions[1]
func _run()->void:
	m=load("res://Main.tscn").instantiate()
	root.add_child(m); s=m.session
	s.open(true,"127.0.0.1",46585,null,false,true,true)
	if not s.peer or not m.trade_active: quit(2); return
	s.set_physics_process(false); m.set_physics_process(false)
	var visible_close:=0
	var art:Node3D=m.trade_island.checkout_dressing._stage_art
	for piece:MeshInstance3D in art.find_children("*","MeshInstance3D",true,false):
		var pos:=Vector2(piece.global_position.x,piece.global_position.z)
		if pos.distance_to(Base.CHECKOUT_FRAME)<1.6: visible_close+=1
	ck(visible_close>10,"register missing at new junction")
	for route in 2:
		s.market.route=route;s.market.built=S.Growth.PIPE_PRICES[route].size();s.market.pressure=57
		s.register_tokens=3;s._send_world()
		var old:=Vector2(2.46,-.46)
		s.positions[1]=old
		s.market_work_local(s.market.built); s.interact_local(true)
		ck(s.register_tokens==3 and s.market.pressure==57,"legacy location still works")
		s.positions[1]=Base.TANK_FRONT
		for p in Base.WATER_TO_MARKET: ck(go(p).distance_to(p)<.026,"lane blocked %s"%p)
		var arrived:Vector2=s.positions[1]
		var pipe_model:PackedVector3Array=m.trade_island.pipeline._routes[route]
		var tip:=Vector2(pipe_model[-1].x,pipe_model[-1].z)
		ck(tip.is_equal_approx(s.market_work_position()),"rendered pipe socket and use anchor disagree")
		s.market_work_local(s.market.built);s.interact_local(true)
		ck(s.register_tokens==0 and s.market.pressure==100,"relocated checkout/service E/F failed")
		print("route=",route," old=",old," old distance=",old.distance_to(tip)," actual=",arrived," radius=",S.PIPE_TOUCH_RADIUS," distance=",arrived.distance_to(tip)," mesh tip=",tip," nearby checkout meshes=",visible_close)
	var ad:Node3D=m.trade_island.market_promo
	var point:=Vector2(ad.global_position.x,ad.global_position.z)
	ck(point.is_equal_approx(Base.PROMO_BOARD),"advertising mesh layout mismatch")
	for rank in [0,10]:
		s.market.ad=rank;s._send_world()
		s.positions[1]=point+Vector2(0,-.87)
		var end:=go(point)
		print("ad=",rank," site=",point," endpoint distance=",end.distance_to(point), " mesh present=",is_instance_valid(ad._art))
		ck((is_instance_valid(ad._art) and end.distance_to(point)>.24) if rank else (not is_instance_valid(ad._art) and end.distance_to(point)<.026),"advertising block/art mismatch")
	print("HARBOR_LIVE_ANCHORS errors=",failures)
	s.close("");m.queue_free(); await process_frame; quit(1 if failures.size() else 0)
