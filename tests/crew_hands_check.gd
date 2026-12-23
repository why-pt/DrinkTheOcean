extends SceneTree
const Vessel=preload("res://gameplay/trade_vessel.gd")
const Rules=preload("res://economy/trade_rules.gd")
var bad:=0
func check(ok:bool,what:String)->void:
	if not ok:
		bad+=1
		printerr(what)
func _initialize()->void: call_deferred("run")
func run()->void:
	var camera:=Camera3D.new();root.add_child(camera)
	var v:=Vessel.new();v.set_crew_slot(1);camera.add_child(v)
	check(v._hands._skin.albedo_color.is_equal_approx(Color("#ca8e64")),"early guest seat")
	for seat in 2:
		v.set_crew_slot(seat)
		for tier in 10:
			for kit in 4:
				v.set_tool_contents(tier,800,kit,Rules.TOOL_CAPACITIES_ML[tier])
				check(v._hands._roots.size()==2 and v._hands._pose_key==tier+16*kit,"two equipped hands")
				check(v.coconut.visible==(tier==0 and kit==0),"coconut selection")
				check(v.bucket.visible==(tier==1 and kit==0),"bucket selection")
				check(v._active_kit==kit and (kit==0 or v._kit_models[kit].visible),"kit selection")
				check(v._active_advanced==(tier if kit==0 and tier>=4 else -1),"tier selection")
	for hand in v._hands._roots:
		check(hand.get_child_count()==1 and hand.get_child(0) is MeshInstance3D,"one batched mesh per hand")
		check((hand.get_child(0) as MeshInstance3D).mesh.get_surface_count()<=4,"draw budget")
	var max_sway:=0.0
	for i in 180:
		camera.position.z=-.03*i
		v._process(1.0/60)
		max_sway=maxf(max_sway,v.position.distance_to(v.hand_rest_position()))
	check(max_sway>0.009 and max_sway<.015,"walking hands and vessel sway together")
	for i in 120:
		camera.position.y+=.004
		v._process(1.0/60)
	check(v.position.distance_to(v.hand_rest_position())<0.0001,"returns to rest on vertical motion")
	camera.free()
	print("CREW HANDS ", "PASS" if bad==0 else "FAIL","; 2 roles x 10 tiers x 4 kits, two meshes, peak sway ",max_sway)
	quit(bad)
