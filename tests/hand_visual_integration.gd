extends SceneTree
# Uses the real trade Main and Session; no existing save, auth, or remote host.
const B=preload("res://economy/balance.gd")
const S=preload("res://network/session.gd")
const A=preload("res://gameplay/hand_item_art.gd")
var m
var s:S
var hud
var comp
var belt
var checked:=0
var failed:=0
func _initialize()->void:run.call_deferred()
func ck(ok:bool,msg:String)->void:
	checked+=1
	if not ok:failed+=1;printerr("FAIL: ",msg)
func settle()->void:
	for i in 6:await process_frame
func belt_check(slot:int,ids:Array,phase:String)->void:
	ck(belt.active==slot and belt.slots==ids and belt.visible,phase+" authoritative slots presented")
	var area:=Rect2(Vector2.ZERO,Vector2(root.size)).grow(-3)
	for i in 6:
		var id:int=ids[i] if i<5 else 0
		var cell:Panel=belt.cells[i]
		var rect:=cell.get_global_rect()
		ck(area.encloses(rect) and hud._gear.get_global_rect().grow(.02).encloses(rect),phase+" slot inside card "+str(i))
		ck(rect.size.x>=26 and rect.size.y>=30 and cell.mouse_filter==Control.MOUSE_FILTER_IGNORE,phase+" non-interactive usable slot "+str(i))
		ck(belt.keys[i].text==str(i+1 if i<5 else 0) and rect.encloses(belt.keys[i].get_global_rect()) and belt.keys[i].visible,phase+" readable key "+str(i))
		ck(belt.icons[i].visible==(i==5 or id!=0) and belt.stitches[i].visible==(i<5 and id==0),phase+" occupied/empty "+str(i))
		ck(belt.accent[i].visible==(slot==(i+1 if i<5 else 0)),phase+" active marker "+str(i))
		if i<5:ck(not rect.intersects(belt.cells[i+1].get_global_rect()),phase+" no neighbouring overlap "+str(i))
	for other in [hud._tank_card,hud._money,hud._action]:
		if other.visible:ck(not other.get_global_rect().intersects(hud._gear.get_global_rect()),phase+" separated "+str(other.name))
func capture(tag:String)->void:
	var path:=OS.get_environment("HAND_BELT_CAPTURE_DIR")
	if path.is_empty() or DisplayServer.get_name()=="headless" or not path.is_absolute_path():return
	# Opt-in viewport capture only. No desktop capture/mouse input.
	for i in 2:await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	ck(img!=null and not img.is_empty() and img.save_png(path.path_join(tag+".png"))==OK,"actual native "+tag)
func dial()->void:
	var cam:Camera3D=m.view_camera
	var original:=cam.global_transform
	for basis_check in [[0.,180,"Ю"],[PI/2.,270,"З"],[PI,0,"С"],[-PI/2.,90,"В"]]:
		cam.rotation=Vector3(0,basis_check[0],0);comp.clear_target()
		comp._fresh=true;comp._update(.15)
		ck(comp.direction_readout()=="%s · курс %03d°"%[basis_check[2],basis_check[1]],"correct heading "+str(basis_check))
		var v:Vector3=comp._face._north.basis*Vector3.FORWARD
		var f:Vector3=-cam.global_basis.z;var right:=cam.global_basis.x
		ck((f*(-v.z)+right*v.x).dot(Vector3.BACK)>.999,"true north from face "+str(basis_check))
		for goal:Vector2 in [Vector2(12.,0),Vector2(-12,0),Vector2(0,12),Vector2(0,-12)]:
			comp.set_target(Vector2(cam.global_position.x,cam.global_position.z)+goal,"Бак",12.);comp._fresh=true;comp._update(.15)
			var n:Vector3=comp._face._needle.basis*Vector3.FORWARD
			ck((f*(-n.z)+right*n.x).dot(Vector3(goal.x,0,goal.y).normalized())>.999 and "Бак" in comp.direction_readout(),"needle points to waypoint "+str(goal)+" from "+str(basis_check[2]))
	# Look essentially straight up. Preserve last known yaw instead of spinning.
	comp.clear_target();cam.rotation=Vector3(0,PI*.5,0);comp._fresh=true;comp._update(.15)
	var hold:float=comp._face._north.rotation.y
	cam.rotation.x=PI*.5;comp._fresh=true;comp._update(.15)
	ck(absf(angle_difference(hold,comp._face._north.rotation.y))<.001,"vertical view stable")
	cam.global_transform=original
	for skin in 2:
		comp.set_crew_slot(skin)
		ck(comp._palm._seat==skin and comp._palm.get_node("LeftHand").visible and not comp._palm.get_node("RightHand").visible and comp._palm.get_node("LeftHand/FittedHandAndSleeve").mesh!=null,"real supported grip skin "+str(skin))
	# Support pose: the actual sculpt touches the underside; it never
	# penetrates the painted dial. Use surface vertices, not a bounding box.
	var hand:MeshInstance3D=comp._palm.get_node("LeftHand/FittedHandAndSleeve")
	var to_dial:Transform3D=comp._face.global_transform.affine_inverse()*hand.global_transform
	var nearest:=INF;var inside_face:=0
	for k in hand.mesh.get_surface_count():
		for vertex:Vector3 in hand.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]:
			var q:Vector3=to_dial*vertex;var r:=Vector2(q.x,q.z).length()
			if r<.081 and q.y>.014:inside_face+=1
			# The final .15 has an actual leather boot below the brass .14 case.
			if r<.081:nearest=minf(nearest,absf(q.y+.0315))
	ck(inside_face==0 and nearest<.001,"actual finger/case contact without covering face: "+str(nearest)+" m")
	comp.set_crew_slot(s.slot(1))
	var ticks:MultiMeshInstance3D=comp._face.get_node("MinuteMarks")
	ck(ticks.multimesh.instance_count==60 and comp._face.get_node_or_null("TideLid/Sun")!=null,"actual 3D marks and engraved lid")
	# Geometry from active game camera, not an unrestricted screen shot.
	var bounds:=Rect2()
	var first:=true
	for path in ["PatinatedCase","DialPorcelain","TideLid/LidBody"]:
		var mesh:MeshInstance3D=comp._face.get_node(path)
		var aabb:=mesh.get_aabb()
		for i in 8:
			var world:=mesh.to_global(aabb.get_endpoint(i))
			ck(not cam.is_position_behind(world),"visible side of camera")
			var screen:=cam.unproject_position(world)
			if first:bounds=Rect2(screen,Vector2.ZERO);first=false
			else:bounds=bounds.expand(screen)
	var face_pixels:=cam.unproject_position(comp._face.to_global(Vector3(.083,.012,0))).distance_to(cam.unproject_position(comp._face.to_global(Vector3(-.083,.012,0))))
	ck(Rect2(Vector2.ZERO,Vector2(root.size)).encloses(bounds) and not bounds.has_point(Vector2(root.size)*.5) and face_pixels>=75,"legible real face clear of aim "+str(bounds)+" px "+str(face_pixels))
	var centre:=cam.unproject_position(comp._face.to_global(Vector3(0,.015,0)))
	var cover:Rect2=hud._action.get_global_rect()
	print("DIAL_HUD centre=",centre," action=",cover," gear=",hud._gear.get_global_rect())
	ck(not hud._action.visible or not cover.has_point(centre),"action leaves jewel and needle readable")
	var dial_rect:=Rect2(centre,Vector2.ZERO)
	for i in 48:
		var angle:=TAU*i/48.
		var edge:Vector3=comp._face.to_global(Vector3(.083*sin(angle),.015,.083*cos(angle)))
		dial_rect=dial_rect.expand(cam.unproject_position(edge))
	for card in [hud._action,hud._gear,hud._tank_card,hud._money]:
		ck(not card.visible or not dial_rect.intersects(card.get_global_rect()),"whole physical dial clear of "+card.name+" "+str(dial_rect))
	print("DIAL_VIEWPORT ",root.size," bounds=",bounds," face_px=",face_pixels)
func run()->void:
	root.size=Vector2i(960,640)
	m=load("res://Main.tscn").instantiate();root.add_child(m);s=m.session
	s.open(true,"127.0.0.1",35000+OS.get_process_id()%10000,null,false,true,true)
	ck(s.peer!=null and m.trade_active,"actual local trade entry")
	if s.peer==null:quit(1);return
	s.set_physics_process(false);m.set_physics_process(false)
	hud=m.trade_hud;comp=m.pocket_compass;belt=hud._belt
	for i in 10:ck(A.texture(1,i).get_size()==Vector2(96,96) and A.title(1,i)==S.TradeRules.TOOL_NAMES[i],"icon tier "+str(i))
	for i in [2,3,4]:ck(A.texture(i,0)!=null and not A.title(i,0).is_empty(),"addon icon "+str(i))
	ck(A.texture(0,0)==null and A.texture(0,0,true)!=null,"empty and compass genuinely differ")
	for scale in [Vector2i(960,640),Vector2i(1920,1200)]:
		root.size=scale;await settle()
		s.hand_slot_local(1);m._refresh();await settle()
		belt_check(1,s.hand_slots(0),str(scale)+" base")
		s.hand_slot_local(5);ck(s.hand_active_slot(0)==1,"empty key does not equip")
		s.hand_slot_local(0);m._refresh();await settle()
		belt_check(0,s.hand_slots(0),str(scale)+" compass")
		ck(comp.is_visible_in_tree() and not m.trade_vessel.visible and hud._vessel.text=="Карманный компас","physical equipped only")
		dial()
		await capture("belt-compass-%dx%d"%[scale.x,scale.y])
		s.hand_slot_local(1);m._refresh()
		ck(not comp.visible and m.trade_vessel.visible,"stowed compass")
	s.positions[1]=B.TRADE_SHOP;s.tokens=1000000;s.purchase_local("bucket",0);s.purchase_local("scoop_buy_1",0)
	m.trade_shop.show_shop();var panel=m.trade_shop._panel;panel._show_tab(5);await settle()
	var rack=panel._hand_rack
	ck(rack.visible and rack.selectors.size()==5 and rack.slots==[1,2,0,0,0],"five editable workshop slots")
	for scale in [Vector2i(960,640),Vector2i(1920,1200)]:
		root.size=scale;m.trade_shop._resize_panel();await settle()
		var sc:Rect2=panel._scroll.get_global_rect()
		for i in 5:
			var box:OptionButton=rack.selectors[i]
			ck(sc.encloses(box.get_global_rect()) and box.text.begins_with(str(i+1)+" · ") and box.size.x>=105,"workshop slot visible + labelled "+str(scale)+" "+str(i))
			ck(box.get_item_index(3)==-1 and box.get_item_index(4)==-1,"unowned kits not offered")
		await capture("workshop-slots-%dx%d"%[scale.x,scale.y])
	var box:OptionButton=rack.selectors[4]
	box.item_selected.emit(box.get_item_index(2));await settle()
	ck(s.hand_slots(0)==[1,0,0,0,2] and rack.slots==s.hand_slots(0),"actual shop-to-host assignment")
	ck(rack.selectors[0].get_item_index(0)==-1,"no discard for mandatory vessel")
	s.cargo[0]=500;s.changed.emit();await settle()
	ck(rack.locked and rack.selectors.all(func(b):return b.disabled) and "бак" in rack._summary.text,"carrying locks all five controls")
	m.trade_shop.hide_shop();s.close("");print("HAND_VISUAL checks=",checked," failures=",failed," display=",DisplayServer.get_name())
	quit(1 if failed>0 else 0)
