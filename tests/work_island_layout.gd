extends SceneTree
# Loaded Main, host collision/interaction code and genuine wet samples. Remote
# networking and the final visual art are checked separately in the paired suite.
const S=preload("res://network/session.gd")
const B=S.Balance.TradeBase
var s:S
var m:Node
var errors:=PackedStringArray()
var checks:=0
func _initialize()->void: call_deferred("_run")
func ck(ok:bool,what:String)->void:
	checks+=1
	if not ok: errors.append(what)
func go(target:Vector2,label:String)->bool:
	for frame in 340:
		var at:Vector2=s.positions[1];var d:=target-at
		if d.length()<.026: return true
		var speed:=3.5*S.OpenMap.walk_speed(at,s._local_water_surface())
		s._move_trade_actor(1,d.normalized()*minf(1.,d.length()*60/speed),1./60.,s._local_water_surface())
		if at.distance_squared_to(s.positions[1])<.000000001:break
	var hit:Vector2=s.positions[1];ck(false,"%s: %s vs %s"%( [label,hit,target] ));return false
func walk(line:Array,label:String)->bool:
	for p:Vector2 in line:
		if not go(p,label):return false
	ck(true,label);return true
func place(at:Vector2)->void:
	s.positions[1]=at;s.feet_y.erase(1);s._vertical_speed.erase(1)
func sign_test()->void:
	var fork:=m.trade_island.find_child("TradeJunctionSign",true,false) as Node3D
	var start:=m.trade_island.ocean_goal_board.get_node_or_null("WorkIslandDirections") as Label3D
	ck(fork!=null and start!=null,"real published-direction signs are integrated")
	if not fork or not start:return
	var labels:=fork.find_children("*","Label3D",true,false)
	ck(labels.size()==3,"all three physical junction arrows exist")
	var approach:=B.ARRIVAL_TO_JUNCTION[6]
	for label:Label3D in labels:
		var words:=label.text
		var goal:=B.REGISTER if words.contains("КАССА") else (B.WORKSHOP if words.contains("МАСТЕРСКАЯ") else B.TANK)
		var d:=goal-B.AT_SPLIT
		var arrow:String=["↑","↗","→","↘","↓","↙","←","↖"][posmod(roundi(rad_to_deg(atan2(-d.x,d.y))/45.),8)]
		ck(words.ends_with(arrow),"text arrow points at %s (%s)"%[goal,words])
		var eye:=Vector3(approach.x,S.OpenMap.foot_y(approach)+1.65,approach.y)
		ck(label.global_basis.z.dot(eye-label.global_position)>0,"marked lane sees printed side")
		ck(unobstructed(eye,label),"actual ink occluded on pier approach: "+words)
	for spawn in B.SPAWNS:
		var camera:=m.view_camera as Camera3D
		var eye:=Vector3(spawn.x,S.OpenMap.foot_y(spawn)+1.65,spawn.y)
		var c:=Transform3D(Basis.from_euler(Vector3(m.pitch,m.yaw,0)),eye).affine_inverse()*start.global_position
		var half_h:float=-c.z*tan(deg_to_rad(camera.fov*.5))
		for aspect in [1.50,1.60,16./9.]:
			ck(c.z<0 and absf(c.x)+.62<float(aspect)*half_h and absf(c.y)+.16<half_h,"direction face entirely in default camera at %s"%spawn)
		ck(unobstructed(eye,start),"spawn direction panel is occluded at %s"%spawn)
# Cast a segment from eye to center of enamel against the actual opaque mesh
# triangles. Only its last millimetres and the ink itself are excluded.
func unobstructed(eye:Vector3,label:Label3D)->bool:
	var dest:=label.to_global(Vector3(0,0,.001))
	var end:=dest+(eye-dest).normalized()*.004
	for mesh:MeshInstance3D in m.trade_island.find_children("*","MeshInstance3D",true,false):
		if not mesh.is_visible_in_tree() or not mesh.mesh or label.is_ancestor_of(mesh):continue
		if mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:continue
		var inv:=mesh.global_transform.affine_inverse()
		var a:=inv*eye;var b:=inv*end
		if mesh.mesh.get_aabb().intersects_segment(a,b)==null:continue
		var tris:=mesh.mesh.get_faces()
		for j in range(0,tris.size(),3):
			if Geometry3D.segment_intersects_triangle(a,b,tris[j],tris[j+1],tris[j+2])!=null:
				printerr("occluded ",label.text, " by ",mesh.get_path());return false
	return true
func range_test()->void:
	var entry:Node=m.trade_island.find_child("OceanShoreWaymark",true,false)
	if not entry or not entry.has_node("IntakeEntrance"):
		ck(false,"final two-post intake sign not mounted");return
	var mesh_count:=0
	var shapes:=s._trade_obstacles()
	for mesh:MeshInstance3D in entry.find_children("*","MeshInstance3D",true,false):
		if not (str(mesh.name).begins_with("Range") or str(mesh.name).begins_with("BoardPost")):continue
		var point:=Vector2(mesh.global_position.x,mesh.global_position.z)
		var found:=false
		for ob:Dictionary in shapes:
			if ob.center.distance_to(point)>.01:continue
			var top:=float(ob.top)+S.OpenMap.foot_y(point)
			var actual_top:float=(mesh.global_transform*mesh.mesh.get_aabb()).end.y
			if absf(top-actual_top)<.012:found=true
		ck(found,"no collider fits actual timber at %s"%point);mesh_count+=1
	ck(mesh_count==6,"two sign posts + four range marks are audited")
func _run()->void:
	m=load("res://Main.tscn").instantiate();root.add_child(m);s=m.session
	s.open(true,"127.0.0.1",46591,null,false,true,true)
	if not s.peer or not m.trade_active: quit(2);return
	s.set_physics_process(false);m.set_physics_process(false)
	ck(Vector2(s.positions[1]).is_equal_approx(B.SPAWNS[0]),"fresh host spawn")
	sign_test();range_test()
	for rank in [0,10]:
		s.tourism.port=rank;s.tourism.cabins=rank;s.tourism.beach=rank;s.market.ad=rank;s.market.stall=mini(9,rank)
		for low in [false,true]:
			s.island_tide_mm=-165 if low else 120
			s.ocean_used_km3=S.OceanVolume.TOTAL_KM3-1 if low else 0
			s.ocean_used_ml=0;s._sync_trade_ocean_preview();s._send_world()
			var surface:=s._local_water_surface()
			var dip:=S.ShoreIntake.edge_at_x(S.ShoreIntake.CENTER_X,surface)+Vector2(0,.27)
			for x in [S.ShoreIntake.CENTER_X-S.ShoreIntake.HALF_WIDTH+.003,S.ShoreIntake.CENTER_X+S.ShoreIntake.HALF_WIDTH-.003]:
				var edge:=S.ShoreIntake.edge_at_x(x,surface)+Vector2(0,.27)
				place(Vector2(x,-2.62))
				ck(go(edge,"outer marked lane") and s.trade_can_draw_at(s.positions[1],0),"full intake width")
			for spawn:Vector2 in B.SPAWNS:
				place(spawn)
				var amount:=int(s.tank_units);var used:=int(s.ocean_used_ml)
				ck(not s.trade_can_draw_at(spawn,0),"dry at spawn")
				if not walk(B.START_TO_SHORE,"spawns to shore") or not go(dip,"dip"):continue
				ck(s.trade_can_draw_at(s.positions[1],0),"true wet edge")
				s.interact_local(false);s.interact_local(false)
				ck(int(s.ocean_used_ml)==used+500 and s.cargo[0]==500,"one coconut debit")
				if not walk(B.WATER_TO_TANK,"wet edge to tank"):continue
				s.interact_local(false)
				ck(s.tank_units==amount+500 and s.cargo[0]==0,"single pour")
				if not walk(B.WATER_TO_MARKET,"tank to market"):continue
				s.register_tokens=3
				s.interact_local(true);ck(s.register_tokens==0,"cash E/F")
				var rev:=B.WATER_TO_MARKET.duplicate();rev.reverse()
				if not walk(rev,"cash to production"):continue
				if not walk(B.TANK_TO_WORKSHOP,"dry workshop lane"):continue
				ck(Vector2(s.positions[1]).distance_to(B.WORKSHOP)<S.Balance.SHOP_RADIUS,"equipment in reach")
				walk(B.WORKSHOP_TO_BEACON,"workshop to beacon")
				var bench_from:Vector2=s.positions[1]
				for tick in 60:
					var v:=B.LOOKOUT_BENCH-Vector2(s.positions[1])
					if v.length()<.01:break
					s._move_trade_actor(1,v.normalized(),1./60.,surface)
				var stopped:Vector2=s.positions[1]
				ck(stopped.distance_to(B.LOOKOUT_BENCH)>.28 and stopped.distance_to(bench_from)>.10,"lookout seat stops body, not the public lane")
				go(B.WORKSHOP_TO_BEACON[-1],"return from lookout seat")
			place(B.ARRIVAL_TO_JUNCTION[0]);walk(B.ARRIVAL_TO_JUNCTION,"pier to junction")
			for lane:Array in [B.PUBLIC_MARKET_SPUR,B.INLAND_SPUR,B.COVE_SPUR]:
				place(B.ARRIVAL_TO_JUNCTION[-1]);walk(lane,"visitor branch")
			print("WORK_LOOP ",rank," water=",surface," dip=",dip)
	for e in errors:printerr(e)
	print("WORK_ISLAND actual Main checks=",checks," errors=",errors.size())
	s.close("");m.queue_free();await process_frame;quit(1 if errors.size() else 0)
