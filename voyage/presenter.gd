extends Node3D
## World-only boat and separate staffed piers. Child of the trade island so hidden in lobby.
const Routes=preload("res://voyage/routes.gd")
var session:Node
var main:Node
const MarineLOD=preload("res://voyage/marine_visual_lod19.gd")
const LAUNCH_FILE := "Coastal_Cargo_Launch.glb"
const LAUNCH_ART_PATH := MarineLOD.ART+LAUNCH_FILE
const FALLBACK_LAUNCH := "res://assets/boats/Coastal_Cargo_Launch.glb"
var boat_lod:=MarineLOD.new()
var _launch_art:Node3D
var _helm_wheel:Node3D
var _launch_asset_path:=LAUNCH_ART_PATH
var boat:=Node3D.new()
var barrel:=Node3D.new()
var hint:=Label.new()
var hazard_view:Node3D
var mats:Dictionary={}
var floating_aids:Array[Node3D]=[]
var first:=true
var _target_id:=0
var _screen:=CanvasLayer.new()

func _material(c:Color)->StandardMaterial3D:
	if not mats.has(c):
		var m:=StandardMaterial3D.new()
		m.albedo_color=c;m.roughness=.69;mats[c]=m
	return mats[c]

func _mesh(parent:Node3D,mesh:Mesh,at:Vector3,c:Color)->MeshInstance3D:
	var i:=MeshInstance3D.new()
	i.mesh=mesh;i.material_override=_material(c);i.position=at;parent.add_child(i)
	return i

func _box(p:Node3D,at:Vector3,size:Vector3,color:Color)->MeshInstance3D:
	var b:=BoxMesh.new();b.size=size
	return _mesh(p,b,at,color)

func _cyl(p:Node3D,at:Vector3,top:float,bottom:float,h:float,col:Color,segments:int=16)->MeshInstance3D:
	var c:=CylinderMesh.new()
	c.top_radius=top;c.bottom_radius=bottom;c.height=h;c.radial_segments=segments
	return _mesh(p,c,at,col)

func _sign(p:Node3D,caption:String,at:Vector3,scale_px:float)->void:
	var l:=Label3D.new();l.text=caption;l.pixel_size=scale_px;l.font_size=42;l.outline_size=8
	l.modulate=Color("#ffefd1");l.outline_modulate=Color("#173438");l.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	l.position=at;p.add_child(l)

func _attach_launch_art()->bool:
	if _replace_launch_art(MarineLOD.guarded_scene(_launch_asset_path)):
		boat_lod.active=0;boat_lod.enabled=_launch_asset_path==LAUNCH_ART_PATH
		return true
	boat_lod.enabled=false
	return _launch_asset_path==LAUNCH_ART_PATH and _replace_launch_art(MarineLOD.guarded_scene(FALLBACK_LAUNCH))

func _replace_launch_art(packed:PackedScene)->bool:
	var art:=MarineLOD.from_pack(packed)
	if art==null:return false
	var payload:=art.find_child("CargoVisual",true,false) as Node3D
	var hull:=art.find_child("LaunchHullAndFittings",true,false) as MeshInstance3D
	var cask:=art.find_child("CaskCargoMesh",true,false) as MeshInstance3D
	if not art.transform.is_equal_approx(Transform3D.IDENTITY) or payload==null or hull==null or cask==null or hull.mesh==null or cask.mesh==null or not payload.is_ancestor_of(cask) or payload.is_ancestor_of(hull) or not art.find_children("*","CollisionObject3D",true,false).is_empty():
		art.free();return false
	var bounds:=hull.get_aabb()
	if absf(bounds.size.x-1.44)>.01 or absf(bounds.size.z-3.)>.01 or absf(bounds.position.y+.19)>.01:
		art.free();return false
	# A correct-sized mesh can still put the floor, payload, helm or entire hull off the host footprint.
	if absf(bounds.position.x+.72)>.008 or absf(bounds.position.z+1.70)>.008:
		art.free();return false
	var marker_spec:={
		"WaterlineOrigin":Vector3.ZERO, "HelmFeet":Vector3(.29,.36,.10), "MateFeet":Vector3(-.30,.36,-.29),
		"CargoLeftMount":Vector3(-.22,.36,.77), "CargoRightMount":Vector3(.22,.36,.77)
	}
	if packed.resource_path==FALLBACK_LAUNCH:
		marker_spec["HelmWheel"]=Vector3(.15,.99,-.48)
	else:
		marker_spec["HelmWheel"]=Vector3(.27,1.358,-.255)
		marker_spec["HazardBellPull"]=Vector3(-.101,1.155,-.319)
		marker_spec["HazardSignalLens"]=Vector3(.11046,.81461,-1.36352)
	for key:String in marker_spec:
		var marker:=art.find_child(key,true,false) as Node3D
		if marker==null:
			art.free();return false
		# This runs off-tree; global_transform is not defined until acceptance.
		var xform:=marker.transform;var ancestor:=marker.get_parent() as Node3D
		while ancestor!=null and ancestor!=art:
			xform=ancestor.transform*xform;ancestor=ancestor.get_parent() as Node3D
		if ancestor!=art or not xform.basis.is_equal_approx(Basis.IDENTITY) or not xform.origin.is_finite() or xform.origin.distance_to(marker_spec[key])>.003:
			art.free();return false
	var wheel:=art.find_child("HelmWheel",true,false) as Node3D
	var had_cargo:=is_instance_valid(_launch_art) and barrel.visible
	if is_instance_valid(_launch_art):
		boat.remove_child(_launch_art);_launch_art.free()
	else:
		barrel.free()
	art.name="LaunchArt";boat.add_child(art)
	_launch_art=art;_helm_wheel=wheel;barrel=payload;barrel.visible=had_cargo
	return true

## 10 and 2 o'clock on the actual rim. Model x right, +y up, bow -z.
func helm_grip_targets()->PackedVector3Array:
	if not is_instance_valid(_helm_wheel) or not _helm_wheel.is_inside_tree():return PackedVector3Array()
	return PackedVector3Array([_helm_wheel.to_global(Vector3(-.132502,.0612,-.0459)),_helm_wheel.to_global(Vector3(.132502,.0612,-.0459))])

func _hull()->void:
	if _attach_launch_art():return
	var outline:=[Vector2(0,-1.7),Vector2(.44,-1.37),Vector2(.69,-.74),Vector2(.72,.74),Vector2(.52,1.30),Vector2(-.52,1.30),Vector2(-.72,.74),Vector2(-.69,-.74),Vector2(-.44,-1.37)]
	var surf:=SurfaceTool.new();surf.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in outline.size():
		var a:Vector2=outline[i]
		var b:Vector2=outline[(i+1)%outline.size()]
		var t:=Vector3(a.x,.36,a.y);var u:=Vector3(b.x,.36,b.y)
		var d:=Vector3(a.x*.70,-.19,a.y*.86);var e:=Vector3(b.x*.70,-.19,b.y*.86)
		# Clockwise faces viewed from outside, and closed upper deck.
		for point:Vector3 in [t,d,u,u,d,e,Vector3(0,.35,0),t,u,Vector3(0,-.19,0),e,d]:
			surf.add_vertex(point)
	surf.generate_normals()
	var hull:=_mesh(boat,surf.commit(),Vector3.ZERO,Color("#226a70"))
	var m:StandardMaterial3D=hull.material_override
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	for z in [-.60,0.,.60]:_box(boat,Vector3(0,.37,z),Vector3(1.19,.075,.49),Color("#bd925a"))
	for sign_x in [-1,1]:
		_box(boat,Vector3(.687*sign_x,.38,.01),Vector3(.065,.11,1.60),Color("#f6d8a2"))
	_box(boat,Vector3(0,.53,1.14),Vector3(.29,.46,.24),Color("#48626a"))
	_box(boat,Vector3(.15,.80,-.50),Vector3(.13,.53,.14),Color("#b79762"))
	var wheel:=TorusMesh.new();wheel.inner_radius=.13;wheel.outer_radius=.164;wheel.rings=16;wheel.ring_segments=7
	_mesh(boat,wheel,Vector3(.15,.99,-.48),Color("#313f46")).rotation.x=.64
	boat.add_child(barrel)
	for x in [-.22,.22]:
		_cyl(barrel,Vector3(x,.63,.77),.16,.16,.51,Color("#508f91"))
		for y in [.47,.82]:_cyl(barrel,Vector3(x,y,.77),.17,.17,.052,Color("#d1c49b"))

func _fairway_aid(at:Vector2)->void:
	var mark:=Node3D.new();mark.position=Vector3(at.x,0,at.y);add_child(mark);floating_aids.append(mark)
	_cyl(mark,Vector3(0,.01,0),.14,.20,.27,Color("#d78b39"),10)
	_cyl(mark,Vector3(0,.24,0),.056,.065,.30,Color("#fff0b4"),8)

func _build_pier()->void:
	for along in [-12.0,-20.0,-29.3]:
		_fairway_aid(Vector2(-1.4,along));_fairway_aid(Vector2(3.55,along))
	for off in [-2.4,2.4]:
		var bv:=Node3D.new();bv.position=Vector3(Routes.MOUTH.x+off,0,Routes.MOUTH.y);add_child(bv);floating_aids.append(bv)
		_cyl(bv,Vector3(0,-.52,0),.23,.51,1.10,Color("#bf644e") if off<0 else Color("#528574"))
		_cyl(bv,Vector3(0,.15,0),.097,.12,.43,Color("#efc765"))
	var x:=Routes.BOARD.x
	for i in 30:
		var z:=-3.12-.238*i
		_box(self,Vector3(x,.105,z),Vector3(1.08,.085,.224),Color("#bd9d71") if i%3 else Color("#a9885d"))
		if i%6==0:
			for n in [-1,1]:_cyl(self,Vector3(x+.44*n,-.58,z),.075,.089,1.55,Color("#765f4a"),8)
	_box(self,Vector3(x+.39,.81,-7.75),Vector3(.07,1.32,.08),Color("#735941"))
	_box(self,Vector3(x+.39,1.29,-7.75),Vector3(.90,.47,.09),Color("#316c69"))
	_sign(self,"ГРУЗОВОЙ ПРИЧАЛ\nЗаказы воды · B",Vector3(x+.39,1.33,-7.64),.0017)

func _island(index:int)->void:
	var p:Dictionary=Routes.PORTS[index]
	var island:=Node3D.new();island.position=Vector3(p.land.x,0,p.land.y);add_child(island)
	var r:=float(p.r)
	_cyl(island,Vector3(0,-.73,0),r,r+1.15,2.,Color("#d0b482"),16)
	_cyl(island,Vector3(0,.34,0),r*.76,r,.22,Color("#799a62"),16)
	var d:Vector2=(Vector2(p.dock)-Vector2(p.land)).normalized()
	for i in 8:
		var q:=d*(r*.66+i*.36)
		_box(island,Vector3(q.x,.42,q.y),Vector3(.34,.11,.93),Color("#aa845c"))
	var trim:=Color("#bc644a") if index==0 else Color("#529591")
	if index==0:
		_cyl(island,Vector3(0,2.4,0),.78,1.05,4.,Color("#f2dfb6"),12)
		_cyl(island,Vector3(0,3.21,0),.84,.85,.67,trim,12)
		_cyl(island,Vector3(0,4.62,0),.72,.73,.60,Color("#ecc776"),10)
		_cyl(island,Vector3(0,5.08,0),.1,1.0,.48,trim,10)
	else:
		_box(island,Vector3(0,1.05,0),Vector3(2.6,1.25,2.06),Color("#c79c70"))
		_cyl(island,Vector3(0,2.02,0),.35,2.24,.94,trim,4).rotation.y=.785
		for k in 6:
			var a:=TAU*float(k)/6.
			_cyl(island,Vector3(cos(a)*2.65,.71,sin(a)*2.65),.37,.57,.60,Color("#53794b"),7)
	_sign(island,p.name+"\nПриём воды",Vector3(d.x*(r-.05),1.81,d.y*(r-.05)),.0033)

func _ready()->void:
	add_child(boat);_hull();_build_pier()
	for n in Routes.PORTS.size():_island(n)
	if ResourceLoader.exists("res://voyage/hazard_visual.gd"):
		hazard_view=load("res://voyage/hazard_visual.gd").new();add_child(hazard_view)
	add_child(_screen);_screen.layer=3
	_screen.add_child(hint);hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	hint.anchor_left=.30;hint.anchor_right=.70;hint.offset_left=0;hint.offset_right=0
	hint.offset_top=57.;hint.offset_bottom=133.;hint.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size",15)
	hint.add_theme_constant_override("outline_size",6);hint.add_theme_color_override("font_outline_color",Color("#192b31"))
	hint.hide()

func _process(dt:float)->void:
	if session==null or session.peer==null or not session.trade_mode or not is_visible_in_tree() or not main.trade_active:
		hint.hide();first=true;return
	var ch:Node=session.freight
	var id:=multiplayer.get_unique_id()
	var level:float=session.trade_sea_surface_y()
	for aid in floating_aids:aid.position.y=level
	var desired:=Vector3(ch.boat.x,level,ch.boat.y)
	if first or boat.position.distance_to(desired)>3.5:boat.position=desired
	else:boat.position=boat.position.lerp(desired,1.-exp(-22.*dt))
	first=false
	var direction:Vector2=ch.heading
	boat.rotation.y=atan2(-direction.x,-direction.y)
	barrel.visible=int(ch.ledger.cargo_ml)>0
	if is_instance_valid(main.view_camera):
		boat_lod.update(dt,main.view_camera.global_position.distance_to(boat.global_position),LAUNCH_FILE,_replace_launch_art)
	if hazard_view!=null:hazard_view.call("show_state",ch.hazard,level,direction)
	var msg:String=ch.hint(id) if session.positions.has(id) and not main._trade_modal_open() else ""
	if not msg.is_empty() and ch.aboard(id):
		var target:=Routes.navigation_goal(ch.ledger,ch.boat)
		var to:Vector2=target-ch.boat
		if to.length()>3.0:
			var view:Vector3=-main.view_camera.global_basis.z
			var angle:=Vector2(view.x,view.z).angle_to(to)
			var arrows:=["↑","↗","→","↘","↓","↙","←","↖"]
			msg=String(arrows[posmod(roundi(rad_to_deg(angle)/45.),8)])+"   "+msg
	hint.visible=not msg.is_empty()
	if hint.text!=msg:hint.text=msg
