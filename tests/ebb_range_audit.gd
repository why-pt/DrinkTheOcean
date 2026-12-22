extends SceneTree
# Full-range coast audit before applying a new progression curve.
const Island=preload("res://gameplay/trade_island.gd")
const S=preload("res://network/session.gd")
const Map=S.OpenMap
const Intake=preload("res://gameplay/shore_intake_geometry.gd")
const Walkers=preload("res://gameplay/isle_resident_walkers.gd")
const Cycle=preload("res://economy/isle_ferry_cycle.gd")
const LEVELS: Array[float]=[-.095,-.125,-.245,-.410,-.490,-.835,-1.000,-.245]
var failed:=0
var checks:=0
func _initialize()->void: call_deferred("_run")
func ck(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failed+=1
		printerr("FAIL: ",label)
func _run()->void:
	var isle:=Island.new();root.add_child(isle)
	isle.update_tourism({"cabins":10,"beach":10,"port":10},10)
	var s:=S.new()
	s.trade_mode=true
	s.tourism={"cabins":10,"beach":10,"port":10}
	s.attractions={"statue":10,"tower":10,"fountain":10}
	s.spicy_stall_level=10;s.plot_lots=[4,4,4]
	var obs:=s._trade_obstacles()
	var previous_z:=INF
	for level:float in LEVELS:
		var min_z:=INF
		var accepted:=0
		for x:float in [Intake.CENTER_X-.45,Intake.CENTER_X,Intake.CENTER_X+.45]:
			var edge:=Intake.edge_at_x(x,level)
			ck(edge.is_finite(),"finite shoreline crossing at "+str(level))
			if not edge.is_finite(): continue
			min_z=minf(min_z,edge.y)
			var dry:=Vector2(x,minf(edge.y+.37,Intake.NORTH_LIMIT-.025))
			var natural:=Map.ground_y(dry)
			var hand:=Intake.evaluate(dry,level,0,true,natural,obs)
			ck(hand.ok and Map.ground_y(Vector2(hand.target.x,hand.target.z))<level-.049,"grounded hand reaches truly submerged water")
			ck(not Intake.evaluate(dry,level,0,false,natural+.4,obs).ok,"jump cannot harvest")
			if edge.y+.99<Intake.NORTH_LIMIT:
				var dry_ahead:=edge+Vector2(0,.99)
				ck(not Intake.evaluate(dry_ahead,level,0,true,Map.ground_y(dry_ahead),obs).ok,"hand can't draw from old dry sand")
			accepted+=int(hand.ok)
			var origin:=Vector2(x,-2.61)
			var at:=origin
			for i in 145:
				if at.distance_to(dry)<.02:break
				at=Map.walk(at,at.move_toward(dry,.062),level,obs)
			ck(at.distance_to(dry)<.026,"bank is reachable on foot from inland")
		if level<=-.245 and not is_equal_approx(level,LEVELS.back()):
			ck(min_z<=previous_z,"lower water extends dry shore monotonically")
		previous_z=min_z
		isle.update_state(10000,10000,0,12000,0,true,0,0,level+.245)
		var shore:=isle.tourism_shore
		ck(absf(isle.sea.position.y+.045-level)<.00001,"real water plane follows requested physical level")
		var length_max:=0.
		var grade_max:=0.
		for ship_rank in range(11):
			shore.set_resident_ferry(ship_rank,0)
			shore.set_ferry_cycle({"phase":Cycle.AT_BERTH,"left_ms":1600,"total_ms":1600})
			var f:Node3D=shore.ferry_art()
			var ramp:MeshInstance3D=shore._gangway
			var bridge_a:=ramp.position+ramp.basis.x*.5+ramp.basis.y*.0225
			var bridge_b:=ramp.position-ramp.basis.x*.5+ramp.basis.y*.0225
			var deck:Vector3=f.position + f.boarding_local()
			var pier:=Vector3(Walkers.ARRIVAL.x,Map.foot_y(Walkers.ARRIVAL),Walkers.ARRIVAL.y)
			var run:=Vector2(deck.x-pier.x,deck.z-pier.z).length()
			var grade:=rad_to_deg(atan2(absf(deck.y-pier.y),run))
			length_max=maxf(length_max,deck.distance_to(pier))
			grade_max=maxf(grade_max,grade)
			ck(ramp.visible and bridge_a.distance_to(pier)<.013 and bridge_b.distance_to(deck)<.013,"actual hinged ramp remains attached at level %s, ferry rank %s"%[level,ship_rank])
			ck(grade<44.0,"ramp is walkable under 44 degrees %s %s"%[level,grade])
		var fauna:=isle.sea_motion
		for i in 160: fauna.advance(.035)
		var visible:=0
		for i in fauna._swimmers.size():
			var creature:Dictionary=fauna.sample(i)
			if not bool(creature.visible):continue
			visible+=1
			var at:=Vector2(creature.position.x,creature.position.z)
			ck(fauna._clearance(at,fauna._swimmers[i].radius)>.032,"visible fish/ray remains submerged")
			ck(absf(float(creature.position.y)-level-.004)<.002,"fish plane follows actual water")
		ck(visible>0,"fauna stays alive even at deepest ebb")
		print("EBB AUDIT level=%.3f x3 edge_z_min=%.3f accepted=%s ramp max %.2fm/%.2fdeg fauna=%d"%
			[level,min_z,accepted,length_max,grade_max,visible])
	s.free()
	print("EBB AUDIT checks=",checks," errors=",failed)
	quit(failed)
