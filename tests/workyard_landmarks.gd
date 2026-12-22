extends SceneTree
# Mounted playable scene, true presentation geometry. No writes except opt-in
# viewport capture under a pre-existing, explicitly supplied QA directory.
const Session = preload("res://network/session.gd")
const Shore = preload("res://gameplay/shore_intake_geometry.gd")
const Map = preload("res://gameplay/open_map.gd")
const Balance = preload("res://economy/balance.gd")
var checks:=0
var bad:=0
var game:Node
var session:Session
var cam:Camera3D
var capture_dir:=""
func _initialize()->void: _run.call_deferred()
func expect(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		bad+=1;printerr("FAIL: ",what)
func capture(tag:String)->void:
	if capture_dir.is_empty() or DisplayServer.get_name()=="headless":return
	for i in 3: await RenderingServer.frame_post_draw
	var filename:=capture_dir.path_join(tag+".png")
	expect(root.get_texture().get_image().save_png(filename)==OK,"viewport saved: "+tag)

func _view(at:Vector2,aim:Vector3,natural_spawn:=false)->void:
	cam.position=Vector3(at.x,Map.foot_y(at)+1.65,at.y)
	if natural_spawn:cam.rotation=Vector3(game.pitch,game.yaw,0)
	else:cam.look_at(aim)
func _project_sign(tag: String, sign:Label3D, at:Vector2, natural_spawn:bool, minw:float,minh:float)->void:
	_view(at,sign.global_position,natural_spawn)
	var model:=sign.get_node("PrintedEnamel") as MeshInstance3D
	var rect:=Rect2()
	var aabb:=model.mesh.get_aabb()
	for i in 4:
		var local:=Vector3(aabb.position.x if i%2==0 else aabb.end.x,aabb.position.y if i<2 else aabb.end.y,aabb.end.z)
		var point:=model.global_transform*local
		var proj:=cam.unproject_position(point)
		expect(not cam.is_position_behind(point),tag+" corner is forward")
		if i==0:rect=Rect2(proj,Vector2.ZERO)
		else:rect=rect.expand(proj)
	expect(Rect2(Vector2.ZERO,root.get_visible_rect().size).encloses(rect),tag+" fits viewport "+str(rect))
	expect(rect.size.x>=minw and rect.size.y>=minh,tag+" sufficient physical print pixel width/height "+str(rect))
	expect(sign.global_basis.z.dot((cam.position-sign.global_position).normalized())>.23,tag+" sees front ink")
	# Check actual triangle occlusion at the printed centre, not just camera FOV.
	var blockers:=[]
	for factor:float in [-.8,-.4,0,.4,.8]:
		var probe:=model.to_global(Vector3(factor*aabb.size.x*.5,0,aabb.end.z+.025))
		blockers.append_array(_blockers(cam.global_position,probe,game.trade_island,model))
	expect(blockers.is_empty(),tag+" occlusion: "+str(blockers))
	if natural_spawn:
		for card:PanelContainer in game.trade_hud.find_children("*","PanelContainer",true,false):
			if card.is_visible_in_tree():
				expect(not rect.intersects(card.get_global_rect()),tag+" physical board is not hidden by HUD / "+str(card.get_global_rect()))
	print(tag," sign_pixel_box=",rect," blockers=",blockers)
func _identity(n:Node)->String:
	var current:=n
	while current and current!=game.trade_island:
		if current.get_script():return str(current.get_script().resource_path)
		current=current.get_parent()
	return "island"

func _blockers(start:Vector3,finish:Vector3,world:Node,face:Node)->Array:
	var result:=[]
	for node:MeshInstance3D in world.find_children("*","MeshInstance3D",true,false):
		if not node.is_visible_in_tree() or not node.mesh or node==face or node.layers==0:continue
		if absf(node.global_transform.basis.determinant())<.000000001:continue
		var inverse:=node.global_transform.affine_inverse()
		var p:=inverse*start; var q:=inverse*finish
		if not node.mesh.get_aabb().intersects_segment(p,q):continue
		var vertices:=node.mesh.get_faces()
		for i in range(0,vertices.size(),3):
			if Geometry3D.segment_intersects_triangle(p,q,vertices[i],vertices[i+1],vertices[i+2])!=null:
				result.append("%s %s at %s"%[world.get_path_to(node),_identity(node),node.global_position]);break
	return result
func _run()->void:
	root.size=Vector2i(960,640)
	capture_dir=OS.get_environment("WORKYARD_CAPTURE_DIR")
	if not capture_dir.is_empty() and not DirAccess.dir_exists_absolute(capture_dir):
		printerr("Capture directory does not exist");quit(2);return
	game=load("res://Main.tscn").instantiate();root.add_child(game)
	session=game.session;session.open(true,"127.0.0.1",int(OS.get_environment("WORKYARD_PORT")) if OS.has_environment("WORKYARD_PORT") else 46223,null,false,true,true)
	session.set_physics_process(false);game.set_physics_process(false)
	expect(session.peer!=null and game.trade_active,"actual Main trade mode")
	await process_frame
	cam=game.view_camera
	var marker:Node3D=game.trade_island.get_node("OceanShoreWaymark")
	var label:Label3D=marker.get_node("IntakeEntrance/IntakeLettering")
	var bench:Node3D=game.trade_island.workshop_dressing
	var workshop:Label3D=bench.get_node("WorkshopLettering")
	var badge:Label3D=bench.get_node("RepairBadge")
	expect(label.text=="НАБОР ВОДЫ" and label.layers==0 and label.get_node("PrintedEnamel").is_visible_in_tree(),"physical water name, no billboard")
	expect(workshop.text=="МАСТЕРСКАЯ" and workshop.layers==0,"physical workshop fascia")
	expect(bench.has_node("FoldedMetalRoof") and bench.has_node("PaverApron") and bench.has_node("FixedVise"),"repair shed silhouette/boundary")
	expect(marker.find_children("*","CollisionObject3D",true,false).is_empty(),"decoration cannot create intake triggers")
	for row in 2:
		var left:MeshInstance3D=marker.get_node("Range%sL"%row);var right:MeshInstance3D=marker.get_node("Range%sR"%row)
		var lane_width:=right.global_position.x-left.global_position.x-.114
		expect(lane_width>2.0*Shore.HALF_WIDTH+.45,"two delineators leave genuine lane clear")
		print("range ",row," free=",lane_width)
	for which in ["L","R"]:
		var post:MeshInstance3D=marker.get_node("IntakeEntrance/BoardPost"+which)
		var at:=Vector2(post.global_position.x,post.global_position.z)
		var foot:=post.global_position.y-post.mesh.get_aabb().size.y*.5
		expect(absf(foot-Map.ground_y(at))<.006 and foot>-.125,"grounded above the high shoreline: "+which)
	var high_surface:=Session.SeaLevel.surface_y(0,0,Session.SeaLevel.HIGH_TIDE_RESERVE_MM)
	var low_surface:=Session.SeaLevel.surface_y(Session.OceanVolume.TOTAL_KM3,0,Session.SeaLevel.LOW_TIDE_MM)
	var hi:=Shore.edge_at_x(Shore.CENTER_X,high_surface)+Vector2(0,.27)
	var low:=Shore.edge_at_x(Shore.CENTER_X,low_surface)+Vector2(0,.27)
	var obstacles:=session._trade_obstacles()
	expect(bool(Shore.evaluate(hi,high_surface,0,true,Map.foot_y(hi),obstacles).ok),"wet reach at high tide")
	expect(not bool(Shore.evaluate(hi,low_surface,0,true,Map.foot_y(hi),obstacles).ok),"old reach is dry")
	expect(bool(Shore.evaluate(low,low_surface,0,true,Map.foot_y(low),obstacles).ok),"reachable after retreat")
	_project_sign("host",label,session.positions[1],true,86,17)
	await capture("01-spawn-visible-intake")
	_project_sign("guest",label,Balance.TradeBase.SPAWNS[1],true,81,15)
	var front:=Balance.TradeBase.WORKSHOP+Vector2(0,-2.27)
	_project_sign("bench-front",workshop,front,false,92,16)
	await capture("02-service-workbench")
	_project_sign("east-badge",badge,Balance.TradeBase.WORKSHOP_FRAME+Vector2(2.12,-.62),false,65,13)
	_project_sign("from-shore",workshop,hi,false,35,10)
	await capture("03-shore-to-workshop")
	session.close("")
	print("WORKYARD LANDMARKS checks=",checks," errors=",bad," renderer=",DisplayServer.get_name())
	quit(0 if bad==0 else 1)
