extends Node3D
const Layout = preload("res://gameplay/harbor_arrival_layout.gd")
const Housing = preload("res://gameplay/isle_housing_layout.gd")
const Map = preload("res://gameplay/open_map.gd")
const Print = preload("res://gameplay/boardwalk_print/printed_sign.gd")
const STONES: Array[Vector3] = [Vector3(13.13,7.99,.92), Vector3(8.67,11.42,.88)]
const PATCHES: Array[Vector4] = [Vector4(8.28,7.87,1.25,.84),Vector4(8.89,8.64,.72,.56),Vector4(11.72,7.54,1.03,.96),Vector4(12.29,8.52,.68,.67),Vector4(14.20,10.43,1.10,.76),Vector4(13.71,11.12,.70,.70),Vector4(10.21,11.62,1.13,.77),Vector4(10.75,12.21,.77,.68)]
const GRASS_BASE:=Color("#6a7042")
const GRASS_TIP:=Color("#9ea45b")
const LEAF:=Color("#728345")
var _shade:Node3D
var _wood:StandardMaterial3D
var _light:StandardMaterial3D
var _cream:StandardMaterial3D
var _teal:StandardMaterial3D
var _metal:StandardMaterial3D
var _navy:StandardMaterial3D

static func populate(parent:Node3D)->Node3D:
	var reused:=parent.get_node_or_null("HarborArrivalArt") as Node3D
	if reused:return reused
	var node:Node3D=(load("res://gameplay/harbor_arrival_art.gd") as GDScript).new()
	node.name="HarborArrivalArt"
	parent.add_child(node)
	return node

func _ready()->void:
	_wood=_mat("#9b734d")
	_light=_mat("#ce9e61")
	_cream=_mat("#ead4a6")
	_teal=_mat("#4d8c83")
	_metal=_mat("#4b5757")
	_navy=_mat("#255057")
	_sign()
	_supplies()
	_flora()
	set_port_rank(0)

func set_port_rank(rank:int)->void:
	if is_instance_valid(_shade):_shade.visible=rank>=Layout.MIN_SERVICE_RANK

func _sign()->void:
	var n:=_at("ArrivalWayfinder",Layout.SIGN)
	n.rotation.y=Layout.SIGN_YAW
	for x in [-.42,.42]:
		_box(n,Vector3(x,.765,-.040),Vector3(.068,1.55,.086),_wood)
		_box(n,Vector3(x,.052,-.053),Vector3(.109,.104,.118),_navy)
	_box(n,Vector3(0,1.382,.003),Vector3(1.16,.480,.081),_wood)
	_box(n,Vector3(0,1.382,.024),Vector3(1.106,.439,.052),_cream)
	_bake(n)
	var label:Label3D=Print.new()
	label.name="IslandWayfindingInk"
	label.text="ПРИБЫТИЕ\nКАССА · ПОСЁЛОК ↑"
	label.font_size=42
	label.pixel_size=.0022
	label.modulate=Color("#fff0c7")
	label.painted_face_color=Color("#23585b")
	label.painted_face_size=Vector2(1.072,.404)
	label.position=Vector3(0,1.382,.054)
	n.add_child(label)

func _supplies()->void:
	_shade=_at("SuppliesLeanTo",Layout.SERVICE)
	for x in [-Layout.POST_X,Layout.POST_X]:
		for z in [-Layout.POST_Z,Layout.POST_Z]:
			var h:=2.075 if z<0 else 1.965
			# The metal foot replaces the first 88 mm of wood. Two boxes
			# with the same cross section here compete for the same pixels.
			var foot_h := .088
			_box(_shade,Vector3(x,(h+foot_h)*.5,z),Vector3(.07,h-foot_h,.07),_wood)
			_box(_shade,Vector3(x,foot_h*.5,z),Vector3(.07,foot_h,.07),_metal)
		_box(_shade,Vector3(x,2.018,0),Vector3(.079,.065,.855),_wood).rotation.x=.15
	# Adjacent fabric colours meet at a seam, without coplanar overlap.
	var stripe_w := .208
	for i in 5:
		_box(_shade,Vector3((float(i)-2.0)*stripe_w,2.075,0),Vector3(stripe_w,.034,.96),_cream if i%2==0 else _teal).rotation.x=.15
	for z in [-.459,.459]:
		_box(_shade,Vector3(0,2.075-.15*z,z),Vector3(1.045,.055,.034),_light)
	var cart:=_at_offset(_shade,"SupplyHandcart",Layout.CART)
	for i in 4:
		_box(cart,Vector3(-.095+slat(i),.17,.035),Vector3(.061,.039,.384),_light)
	for side in [-1,1]:
		_box(cart,Vector3(side*.119,.235,.034),Vector3(.039,.155,.38),_wood)
		_box(cart,Vector3(side*.142,.214,-.089),Vector3(.028,.032,.525),_wood).rotation.x=.11
		_cyl(cart,Vector3(side*.158,.096,.128),.086,.034,_metal,true)
		_cyl(cart,Vector3(side*.178,.096,.128),.052,.006,_light,true)
	_box(cart,Vector3(0,.052,-.15),Vector3(.184,.102,.049),_metal)
	_box(cart,Vector3(0,.248,.055),Vector3(.184,.117,.148),_cream).rotation.y=.11
	for x in [-.054,.054]:
		_box(cart,Vector3(x,.310,.055),Vector3(.017,.006,.136),_wood)
	var stack:=_at_offset(_shade,"StackedSupplies",Layout.STACK)
	for x in [-.074,.074]:
		_box(stack,Vector3(x,.022,0),Vector3(.068,.044,.339),_wood)
	_crate(stack,Vector3(0,.15,0),Vector3(.315,.199,.336))
	_crate(stack,Vector3(.013,.340,-.029),Vector3(.225,.179,.233))
	_cyl(stack,Vector3(.015,.447,-.020),.081,.018,_cream)
	_cyl(stack,Vector3(.015,.455,-.020),.036,.005,_wood)
	_bake(_shade)

func slat(i:int)->float:return float(i)*.063

func _crate(n:Node3D,at:Vector3,s:Vector3)->void:
	_box(n,at,s*.91,_light)
	for x in [-1,1]:
		for y in [-1,1]:
			_box(n,at+Vector3(x*s.x*.44,y*s.y*.445,0),Vector3(.024,.022,s.z),_wood)
		_box(n,at+Vector3(x*s.x*.375,0,s.z*.48),Vector3(.027,s.y,.017),_wood)

func _bake(kit:Node3D)->void:
	var batches:Dictionary={}
	var parts:Array[MeshInstance3D]=[]
	var bounds:Array[AABB]=[]
	var origin:=kit.global_transform.affine_inverse()
	for found in kit.find_children("*","MeshInstance3D",true,false):
		var part:=found as MeshInstance3D
		if not part or not part.mesh:continue
		var material:=part.material_override
		var relative:=origin*part.global_transform
		if not batches.has(material):
			var fresh:=SurfaceTool.new()
			fresh.begin(Mesh.PRIMITIVE_TRIANGLES)
			fresh.set_material(material)
			batches[material]=fresh
		var tool:SurfaceTool=batches[material]
		tool.append_from(part.mesh,0,relative)
		bounds.append(relative*part.mesh.get_aabb())
		parts.append(part)
	kit.set_meta(&"harbor_piece_bounds",bounds)
	var baked:=ArrayMesh.new()
	for material in batches:
		var tool:SurfaceTool=batches[material]
		tool.commit(baked)
	for part in parts:
		part.get_parent().remove_child(part)
		part.queue_free()
	var body:=MeshInstance3D.new()
	body.name="JoinedHarborTimber"
	body.mesh=baked
	kit.add_child(body)

func _flora()->void:
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_smooth_group(-1)
	var rng:=RandomNumberGenerator.new()
	rng.seed=820598
	for p in PATCHES:
		for j in 29:
			var a:=rng.randf_range(0,TAU)
			var r:=sqrt(rng.randf())*rng.randf_range(.52,1.0)
			var at:=Vector2(p.x,p.y)+Vector2(cos(a)*p.z,sin(a)*p.w)*r
			if _safe(at):_tuft(mesh,at,rng)
		for j in 4:
			var a:=rng.randf_range(0,TAU)
			var at:=Vector2(p.x,p.y)+Vector2(cos(a)*p.z,sin(a)*p.w)*rng.randf_range(.21,.56)
			if _safe(at):_rosette(mesh,at,rng)
	mesh.generate_normals()
	var finish:=StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo=true
	finish.vertex_color_is_srgb=true
	finish.cull_mode=BaseMaterial3D.CULL_DISABLED
	finish.roughness=.91
	var green:=MeshInstance3D.new()
	green.name="CoastalRegrowth"
	green.mesh=mesh.commit()
	green.material_override=finish
	green.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(green)

func _safe(at:Vector2)->bool:
	if Map.coast_distance(at)>-1.10:return false
	var near:=false
	for p:Vector2 in Housing.OLD_SITES:
		near=near or at.distance_to(p)<1.9
	if not near:return false
	for r in STONES:
		if at.distance_to(Vector2(r.x,r.y))<r.z:return false
	return true

func _tuft(mesh:SurfaceTool,at:Vector2,rng:RandomNumberGenerator)->void:
	var p:=Vector3(at.x,Map.ground_y(at)-.012,at.y)
	var c:=GRASS_BASE.lerp(LEAF,rng.randf_range(0,.70))
	var h0:=rng.randf_range(.087,.245)
	for i in 6:
		var a:=rng.randf_range(0,TAU)
		var d:=Vector3(cos(a),0,sin(a))
		var h:=h0*rng.randf_range(.57,1.21)
		var w:=d.cross(Vector3.UP)*rng.randf_range(.012,.025)
		var foot:=p+d*rng.randf_range(.007,.03)
		var mid:=foot+d*h*.25+Vector3.UP*h*.58
		var tip:=foot+d*h*rng.randf_range(.44,.77)+Vector3.UP*h
		var bright:=c.lerp(GRASS_TIP,rng.randf_range(.45,.84))
		var m:=c.lerp(bright,.42)
		_tri(mesh,foot-w,foot+w,mid+w*.63,c,c,m)
		_tri(mesh,foot-w,mid+w*.63,mid-w*.63,c,m,m)
		_tri(mesh,mid-w*.63,mid+w*.63,tip,m,m,bright)

func _rosette(mesh:SurfaceTool,at:Vector2,rng:RandomNumberGenerator)->void:
	var p:=Vector3(at.x,Map.ground_y(at)+.016,at.y)
	var phase:=rng.randf_range(0,TAU)
	for i in 7:
		var a:=phase+float(i)*2.399
		var d:=Vector3(cos(a),0,sin(a))
		var w:=d.cross(Vector3.UP)*rng.randf_range(.031,.047)
		var span:=rng.randf_range(.10,.18)
		var mid:=p+d*span*.53+Vector3.UP*rng.randf_range(.067,.10)
		var tip:=p+d*span+Vector3.UP*rng.randf_range(.08,.14)
		var c:=LEAF.lerp(GRASS_TIP,rng.randf_range(.06,.32))
		_tri(mesh,p,mid-w,tip,GRASS_BASE,c,c.lightened(.10))
		_tri(mesh,p,tip,mid+w,GRASS_BASE,c.lightened(.10),c.darkened(.17))

func _tri(t:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,ca:Color,cb:Color,cc:Color)->void:
	t.set_color(ca);t.add_vertex(a)
	t.set_color(cb);t.add_vertex(b)
	t.set_color(cc);t.add_vertex(c)

func _at(title:StringName,p:Vector2)->Node3D:
	var n:=Node3D.new()
	n.name=title
	n.position=Vector3(p.x,Map.ground_y(p),p.y)
	add_child(n)
	return n

func _at_offset(parent:Node3D,title:StringName,p:Vector2)->Node3D:
	var n:=Node3D.new()
	n.name=title
	n.position=Vector3(p.x,Map.ground_y(Layout.SERVICE+p)-parent.position.y,p.y)
	parent.add_child(n)
	return n

func _mat(c:String)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color(c)
	m.roughness=.89
	return m

func _box(n:Node3D,p:Vector3,s:Vector3,m:Material)->MeshInstance3D:
	var mesh:=BoxMesh.new()
	mesh.size=s
	return _mesh(n,p,mesh,m)

func _cyl(n:Node3D,p:Vector3,r:float,h:float,m:Material,wheel:=false)->void:
	var mesh:=CylinderMesh.new()
	mesh.top_radius=r
	mesh.bottom_radius=r
	mesh.radial_segments=12
	mesh.rings=0
	mesh.height=h
	var part:=_mesh(n,p,mesh,m)
	if wheel:part.rotation.z=PI*.5

func _mesh(n:Node3D,p:Vector3,mesh:Mesh,m:Material)->MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.mesh=mesh
	part.material_override=m
	part.position=p
	n.add_child(part)
	return part
