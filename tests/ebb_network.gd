extends SceneTree
# First-shore-stage regression: exact volumes, real ENet, rendering consumer,
# dry/wet bank, save reload and the pre-existing near-exhaustion F recovery.
const S=preload("res://network/session.gd")
const Sea=preload("res://economy/isle_sea_level.gd")
const Island=preload("res://gameplay/trade_island.gd")
const Intake=preload("res://gameplay/shore_intake_geometry.gd")
const Map=S.OpenMap
const O=S.OceanVolume
const MILLION_L:=1_000_000_000
var fails:=PackedStringArray()
var checks:=0
func _initialize()->void: call_deferred("_run")
func ck(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		fails.append(label)
		printerr("FAIL: ",label)
func wait_for(pred:Callable,count:=160)->bool:
	for i in count:
		if pred.call():return true
		await create_timer(.014).timeout
	return false
func _pure()->void:
	ck(is_equal_approx(Sea.surface_y(0,0,0),-.245),"initial world preserves stock coast")
	ck(is_equal_approx(Sea.surface_y(O.TOTAL_KM3,0,-165),-1.0),"retain audited lower extreme")
	var last:=0.0
	for token in range(1,1+600):
		var ml:=mini(O.ML_PER_KM3-1,roundi(pow(10.0,15.0*float(token)/600.0)))
		var now:=Sea.drawdown_m(0,ml)
		ck(now>=last and now<=Sea.LOCAL_MAX_DROP+.00000001,"local stages monotone, continuous, capped")
		last=now
	var nearly:=Sea.drawdown_m(0,O.ML_PER_KM3-1)
	ck(absf(nearly-Sea.drawdown_m(1,0))<.000000001,"carry to next km³ has no visible jump")
	for i in range(1,160):
		var km:=roundi(O.TOTAL_KM3*i/160.0)
		var stage:=Sea.drawdown_m(km,0)
		ck(stage>=last and stage<=Sea.MAX_DROP,"canonical ocean fraction preserves permanent retreat")
		last=stage
	ck(Sea.drawdown_m(0,20_000)<=.0031 and Sea.drawdown_m(0,1_000_000)>.06,"starter litres barely affect the coast, milestones become readable")
	ck(is_equal_approx(Sea.drawdown_m(O.TOTAL_KM3-1,O.ML_PER_KM3-181),Sea.drawdown_m(O.TOTAL_KM3,0)),
		"legitimate F refund cannot re-flood the first shore stage")
	print("MILESTONES ", [Sea.drawdown_m(0,20_000), Sea.drawdown_m(0,120_000),
		Sea.drawdown_m(0,1_000_000),Sea.drawdown_m(0,20_000_000),Sea.drawdown_m(0,MILLION_L)])
func _standing_at(s:S, nudge:float=.32)->Vector2:
	var edge:=Intake.edge_at_x(Intake.CENTER_X,s.trade_sea_surface_y())
	return Vector2(edge.x,minf(edge.y+nudge,Intake.NORTH_LIMIT-.025))
func _assert_coast(main:Node,s:S,base:float)->void:
	var art:Node=main.trade_island
	var level:=s.trade_sea_surface_y()
	# The real Main refresh, not a directly injected visual test value.
	main._refresh()
	ck(absf(art.sea.position.y+Sea.SHEET_LIFT-level)<.00001,"render plane follows single exact surface")
	ck(absf(art.sea_motion._water_y-level)<.00001 and absf(art.tourism_shore._water-level)<.00001,"fauna and boat use identical surface")
	ck(absf(float(art.sea_material.get_shader_parameter("tide"))+Sea.SHEET_LIFT-level)<.00001,"reflection/foam level aligns with physical surface")
	var dry:=_standing_at(s)
	var former:Vector2=s.positions[1]
	s.positions[1]=dry
	var result:=s.trade_intake_probe(dry,0)
	s.positions[1]=former
	ck(result.ok and Map.ground_y(Vector2(result.target.x,result.target.z))<level-.049,"actual new shoreline supplies submerged target")
	ck(result.ok and absf(result.target.y-0.012 - (art.sea.position.y+Sea.SHEET_LIFT))<.00001,"render plane and live E probe use exact same surface")
	if level<base-.065:
		var old:=Intake.edge_at_x(Intake.CENTER_X,base)
		var old_stand:=old+Vector2(0,.59)
		ck(not Intake.evaluate(old_stand,level,0,true,Map.foot_y(old_stand),s._trade_obstacles()).ok,"old dried shore cannot supply E target")
func _run()->void:
	_pure()
	var main=load("res://Main.tscn").instantiate()
	root.add_child(main)
	var h:S=main.session
	var port:=int(OS.get_environment("GAME_TEST_PORT"))
	if port<=0:port=43394
	var root_path:="user://ebb_world_%d"%OS.get_process_id()
	var store:=S.WorldStore.new(root_path)
	h.open(true,"",port,store,false,true,true)
	h.island_tide_mm=120
	h.set_physics_process(false)
	var guest_root:=Node.new();guest_root.name="EbbGuest";root.add_child(guest_root)
	set_multiplayer(SceneMultiplayer.new(),guest_root.get_path())
	var ghost:=Node.new();ghost.name=main.name;guest_root.add_child(ghost)
	var g:=S.new();g.name=h.name;ghost.add_child(g)
	g.open(false,"127.0.0.1",port)
	ck(await wait_for(func():return g.trade_mode and h.positions.size()==2 and not g.connecting),"actual ENet peers admitted")
	var base:=h.trade_sea_surface_y()
	_assert_coast(main,h,base)
	h.positions[1]=S.DRINK_AT
	h.interact_local(false)
	ck(h.ocean_used_ml==0,"dry legacy interaction no longer draws water")
	h.positions[1]=_standing_at(h)
	h.interact_local(false)
	ck(h.ocean_used_ml==500 and h.trade_sea_surface_y()<=base,"new high-water E debits exact canonical amount")
	h.ocean_used_km3=0;h.ocean_used_ml=MILLION_L;h._sync_trade_ocean_preview()
	h.island_tide_mm=-165
	h._send_world()
	h.apply_island_state.rpc({},h.island_tide_mm)
	var ebb:=h.trade_sea_surface_y()
	ck(await wait_for(func():return g.ocean_used_ml==MILLION_L and g.island_tide_mm==-165 and absf(g.trade_sea_surface_y()-ebb)<1e-8),"guest computes same level from replicated exact pair and tide")
	_assert_coast(main,h,base)
	var gid:=g.multiplayer.get_unique_id()
	h.positions[gid]=_standing_at(h)
	h.apply_positions.rpc(h.positions,h.feet_y,h._vertical_speed.keys())
	ck(await wait_for(func():return g.trade_intake_probe(_standing_at(g),1).ok),"guests receive low-water live shore probe")
	var host_probe:=h.trade_intake_probe(_standing_at(h),1)
	var guest_probe:=g.trade_intake_probe(_standing_at(g),1)
	ck(host_probe.ok and guest_probe.ok and host_probe.target.distance_to(guest_probe.target)<.00001,"guest and host probes target same water")
	g.interact_local(false)
	ck(await wait_for(func():return h.ocean_used_ml==MILLION_L+500 and g.cargo[1]==500),"real guest E draws precise amount at the low-water shoreline")
	# Pouring and earning do not move the shoreline or touch the ledger.
	var net_ml:=h.ocean_used_ml
	ebb=h.trade_sea_surface_y()
	h.positions[1]=S.Balance.TRADE_TANK
	h.interact_local(false)
	ck(h.tank_units>0 and h.ocean_used_ml==net_ml and absf(ebb-h.trade_sea_surface_y())<1e-8,"pouring leaves the level and exact count unchanged")
	g.close("")
	ck(await wait_for(func():return h.positions.size()==1),"guest leaves cleanly")
	# Return stranded guest cargo only at an actual wet shore, not the
	# decommissioned Classic station. The 750 mL must fit that guest's vessel.
	h.tank_units=0;h.cargo=[0,750];h.buckets[1]=true;h.trade_tool_tiers[1]=1
	h.ocean_used_km3=O.TOTAL_KM3;h.ocean_used_ml=0
	h._sync_trade_ocean_preview()
	h.positions[1]=S.DRINK_AT
	var near_zero:=h.trade_sea_surface_y()
	ck(h.trade_can_recover_guest_water(),"near-exhausted emergency return remains available")
	h.interact_local(true)
	ck(h.cargo[1]==750 and h.ocean_used_ml==0,"F cannot return water onto the dry legacy station")
	var a:Vector2=Map.DRY_RIM[35];var b:Vector2=Map.DRY_RIM[36];var e:Vector2=(b-a).normalized()
	h.positions[1]=(a+b)*.5+Vector2(e.y,-e.x)*(-near_zero/Map.SHORE_SLOPE)
	ck(h.trade_intake_probe(h.positions[1],0).ok,"F recovery at a remote actual wet bank")
	h.interact_local(true)
	ck(h.cargo[1]==0 and h.ocean_used_km3==O.TOTAL_KM3-1 and h.ocean_used_ml==O.ML_PER_KM3-750,"F returns the exact 750mL to canonical reserve")
	ck(absf(h.trade_sea_surface_y()-near_zero)<1e-8,"F cannot undo permanent first-stage retreat")
	h.ocean_used_km3=0;h.ocean_used_ml=MILLION_L;h._sync_trade_ocean_preview()
	h.close("")
	await process_frame
	h.open(true,"127.0.0.1",port,store,true,false,true)
	ck(h.trade_mode and h.ocean_used_ml==MILLION_L and absf(h.trade_sea_drawdown_m()-Sea.drawdown_m(0,MILLION_L))<1e-8,"world reload preserves permanent shore shift; tide remains separate")
	h.close("")
	for i in 2:
		if FileAccess.file_exists(store._path(i)):
			DirAccess.remove_absolute(store._path(i))
	print("EBB NETWORK checks=",checks," errors=",fails)
	quit(fails.size())
