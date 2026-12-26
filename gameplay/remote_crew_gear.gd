extends Node3D
## Partner and camera use the same prop builders and hand shapes. No Session data is
## written here. Bake each equipped silhouette once, outside the tree: no running
## viewmodel, duplicate camera animations, colliders or per-frame mesh rebuilding.
const Vessel = preload("res://gameplay/trade_vessel.gd")
const Hands = preload("res://gameplay/crew_hands.gd")
const CompassProp = preload("res://gameplay/pocket_compass_prop.gd")
const COMPASS_KEY := 100
static var _cache: Dictionary = {}
static var _sculpts: Dictionary = {}
var _body := MeshInstance3D.new()
var _fill := MeshInstance3D.new()
var _extra := MeshInstance3D.new()
var _compass_prop: Node3D
var _moving: Array = []
# Only the accepted water gesture opens the original authored hinges. Keep
# the completely baked idle mesh unchanged and cache the split version.
var _hinge:=MeshInstance3D.new()
var _hinge_rest:=Transform3D.IDENTITY
var _closed_body:Mesh
var _work_body:Mesh
var _art_points:Dictionary={}
var _art_frame:=Node3D.new()

func set_art_offset(xf:Transform3D)->void:
	# Presentation-only: the old solver still reads the stationary object-local
	# hull and hinge transforms. Never feed pose correction back into the solver.
	if not xf.is_finite():return
	_art_frame.transform=xf if not _art_points.is_empty() and not is_compass() else Transform3D.IDENTITY
	if is_instance_valid(_compass_prop):
		_compass_prop.transform=xf if is_compass() and not _compass_prop._art_parts.is_empty() else Transform3D.IDENTITY

var _key := -1
var _tier := 0
var _kit := 0
var _seat := 0
var _grip := Vector3.ZERO
var _support := Vector3.ZERO
var _skin := StandardMaterial3D.new()
var _left_rest:=Transform3D.IDENTITY
var _left_wrist:=Vector3.ZERO
var _one_hand_support:=0.
var _palms: Array[MeshInstance3D] = []

func _ready() -> void:
	_art_frame.name="VisibleArt";add_child(_art_frame)
	for node in [_body,_fill,_extra,_hinge]:
		_art_frame.add_child(node)
	_body.name = "ToolMesh"
	_fill.name = "WaterMark"
	_extra.name = "WaterVolume"
	_hinge.name="WorkingVesselHinge"
	_hinge.hide()
	for idx in 2:
		var hand := MeshInstance3D.new()
		hand.name = "FittedLeftHand" if idx==0 else "FittedRightHand"
		hand.material_override = _skin
		add_child(hand)
		_palms.append(hand)
	set_seat(_seat)

func set_seat(seat: int) -> void:
	_seat=clampi(seat,0,1)
	_skin.roughness=.76
	_skin.vertex_color_use_as_albedo=true
	_skin.albedo_color=Color("#dd9c75") if _seat==0 else Color("#ca8e64")

func art_socket(id:String,default_value:=Vector3.ZERO)->Vector3:
	if is_compass() and is_instance_valid(_compass_prop):
		var cp:Vector3=_compass_prop.art_socket(id,Vector3.INF)
		return _compass_prop.transform*cp if cp.is_finite() else default_value
	if not _art_points.has(id):return default_value
	var p:Vector3=_art_points[id]
	if id=="right" and _key==1 and _hinge.visible:
		p=_hinge.transform*_hinge_rest.affine_inverse()*p
	return _art_frame.transform*p

func grip() -> Vector3:
	return _grip

func support() -> Vector3:
	return _support

func two_hands() -> bool:
	return not is_compass() and (not hangs_by_handle() or _one_hand_support>=.999)

func hangs_by_handle()->bool:
	return _key in [1,2] and _kit==0

func is_compass() -> bool:
	return _key==COMPASS_KEY

static func _hand_mesh(kind: int, side: int) -> Mesh:
	var index:=kind*2+side
	if not _sculpts.has(index):
		var scenes: Array = [[Hands.CUP_L,Hands.CUP_R],[Hands.BAIL_L,Hands.BAIL_R],[Hands.TUBE_L,Hands.TUBE_R],[Hands.BAR_L,Hands.BAR_R],[Hands.BRACE_L,Hands.BRACE_R],[Hands.EDGE_L,Hands.BRACE_R]]
		var tmp: Node = scenes[kind][side].instantiate()
		var surface := tmp as MeshInstance3D
		if not surface: surface=tmp.find_child("GripShape",true,false) as MeshInstance3D
		_sculpts[index]=surface.mesh
		tmp.free()
	return _sculpts[index]

func _fit_hand(side:int,anchor:Dictionary) -> Vector3:
	var h := _palms[side]
	var k := int(anchor.shape)
	h.visible=true
	h.mesh=_hand_mesh(k,side)
	h.transform=anchor.xf
	# Camera grips start on the near half for POV readability. The partner
	# should instead see curved fingertips at both side rims, not an item
	# covering both hands. Follow the actual 0.91-depth shell, not its AABB.
	if k==Hands.Shape.CUP:
		var ellipse:=Basis.from_scale(Vector3(1.,1.,.91))
		var roll:=Basis(Vector3.UP,deg_to_rad(52. if side==1 else -52.))
		h.transform=Transform3D(ellipse*roll*ellipse.inverse(),Vector3.ZERO)*h.transform
	# End at the sculpted sleeve opening (not the palm centre); original
	# avatar forearms solve here and the replacement pads sit on the prop.
	if k==Hands.Shape.EDGE and side==0:
		# The camera view uses the near edge of a metal lip/box. Use its opposing
		# front edge for the onlooker: same rim/floor height, four hooked pads,
		# without asking the avatar's left wrist to cross the right shoulder.
		var old:=h.transform
		var forward_side:=Vector3(old.origin.x,old.origin.y,-old.origin.z)
		h.transform=Transform3D(Basis(Vector3.UP,PI)*old.basis,forward_side)
	var sx := -1. if side==0 else 1.
	var wrist:Vector3
	match k:
		Hands.Shape.CUP: wrist=Vector3(.137*sx,-.106,.133)
		Hands.Shape.BRACE, Hands.Shape.EDGE: wrist=Vector3(.086*sx,-.073,.115)
		_:
			var depth:float=[0.,.006,.011,.026][k]
			wrist=Vector3(.073*sx,-.025,.098+depth)
	return h.transform*wrist

func select_compass() -> bool:
	if is_compass(): return false
	_key=COMPASS_KEY
	set_art_offset(Transform3D.IDENTITY)
	if not is_instance_valid(_compass_prop):
		_compass_prop=CompassProp.new()
		_compass_prop.art_lod1=true
		_compass_prop.name="RemotePocketCompass"
		add_child(_compass_prop)
	_compass_prop.show()
	_body.hide()
	_fill.hide()
	_extra.hide()
	_hinge.hide()
	_grip=_fit_hand(0,Hands.compass_anchor())
	_support=Vector3.ZERO
	_palms[1].hide()
	return true

func select(tier:int,kit:int,amount:int,capacity:int)->bool:
	if is_instance_valid(_compass_prop): _compass_prop.hide()
	_body.show()
	_tier=clampi(tier,0,9)
	_kit=clampi(kit,0,3)
	var key := _tier if _kit==0 else 10+_kit
	var changed := key!=_key
	if changed:
		_key=key
		set_art_offset(Transform3D.IDENTITY)
		if not _cache.has(key):
			_cache[key]=_build(_tier,_kit)
		var data:Dictionary=_cache[key]
		_body.mesh=data.body
		_art_points=data.get("art_points",{})
		_closed_body=data.body
		_work_body=data.get("work_body")
		_hinge.mesh=data.get("hinge")
		_hinge_rest=data.get("hinge_rest",Transform3D.IDENTITY)
		_hinge.transform=_hinge_rest
		_hinge.hide()
		_moving=data.moving
		var anchors:=Hands.grip_anchors(_tier,_kit)
		# Side carry must not inherit camera-local pose rolls. Retain the actual
		# underside lip for work support, independent of the POV silhouette.
		if _key==1:
			anchors[0]={"shape":Hands.Shape.EDGE,"xf":Transform3D(Basis(Vector3.UP,deg_to_rad(142.)),Vector3(-.036,-.062,.046))}
		elif _key==2:
			anchors[0]={"shape":Hands.Shape.EDGE,"xf":Transform3D(Basis(Vector3.UP,PI),Vector3(-.056,-.1525,.0365))}
		_one_hand_support=0.

		_support=_fit_hand(0,anchors[0])
		_left_rest=_palms[0].transform
		_left_wrist=_left_rest.affine_inverse()*_support
		_grip=_fit_hand(1,anchors[1])
	var ratio:=clampf(float(amount)/maxf(1.,capacity),0.,1.)
	for i in 2:
		var node := _fill if i==0 else _extra
		node.visible=amount>0 and i<_moving.size()
		if i<_moving.size():
			var moving:Dictionary=_moving[i]
			node.mesh=moving.mesh
			if node.visible:
				var src:Transform3D=moving.lo
				var dst:Transform3D=moving.hi
				node.transform=src.interpolate_with(dst,ratio)
	return changed

# Merge authored instances by material so e.g. dozens of coconut husk fibres
# require only a few draw calls rather than duplicating a second viewmodel.
static func _gather(n:Node3D, parent_xf:Transform3D, skip:Array, groups:Dictionary)->void:
	if n in skip: return
	var xf:=parent_xf*n.transform
	var leaf:=n as MeshInstance3D
	if leaf and leaf.mesh:
		for s in leaf.mesh.get_surface_count():
			var mat:Material=leaf.material_override if leaf.material_override else leaf.get_active_material(s)
			var arrays:=leaf.mesh.surface_get_arrays(s)
			var format:=0
			for channel in arrays.size():
				if arrays[channel]!=null and not arrays[channel].is_empty():format|=1<<channel
			var material_key:=mat.get_instance_id() if mat else 0
			var group_key:=str(material_key)+":"+str(format)
			# An indexed primitive appended to a non-indexed surface does not
			# implicitly index the earlier vertices. Keep formats separate so
			# the full solid shell and all stamped details survive mesh baking.
			if not groups.has(group_key):
				var st:=SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				st.set_material(mat)
				groups[group_key]=st
			(groups[group_key] as SurfaceTool).append_from(leaf.mesh,s,xf)
	for child in n.get_children():
		if child is Node3D: _gather(child,xf,skip,groups)

static func _batch(n:Node3D,xf:Transform3D,skip:Array)->ArrayMesh:
	var groups:Dictionary={}
	_gather(n,xf,skip,groups)
	var result:=ArrayMesh.new()
	for st:SurfaceTool in groups.values():
		st.commit(result)
	return result

static func _to_root(n:Node3D,owner_node:Node)->Transform3D:
	var xf:=n.transform
	var p:=n.get_parent() as Node3D
	while p and p!=owner_node:
		xf=p.transform*xf
		p=p.get_parent() as Node3D
	return xf

static func _build(tier:int,kit:int)->Dictionary:
	# Construct only this variant. The staging node never enters the SceneTree,
	# so it cannot poll input, run a viewmodel, or touch a camera.
	var src:=Vessel.new()
	src.art_lod1=true
	for node in [src.coconut,src.bucket,src.jerrycan,src.field_tank,src._hands]:
		src.add_child(node)
	var model:Node3D
	var moving_nodes:Array=[]
	if kit>0:
		src._make_kit(kit)
		src._active_kit=kit
		model=src._kit_models[kit]
		moving_nodes.append(src._kit_gauges[kit].bar)
		if kit==1: moving_nodes.append(src._kit_surface)
		if kit==3: moving_nodes.append(src._bladder_fill)
	elif tier>=4:
		src._make_advanced_tool(tier)
		model=src._advanced_tools[tier]
		src._active_advanced=tier
		moving_nodes.append(src._advanced_fills[tier])
		if tier==4 and is_instance_valid(src._art_boot_water):moving_nodes.append(src._art_boot_water)
	else:
		match tier:
			0:
				src._make_coconut()
				model=src.coconut
				moving_nodes.append(src.coconut_water)
			1:
				src._make_bucket()
				model=src.bucket
				moving_nodes.append(src.bucket_water)
			2:
				src._make_jerrycan()
				model=src.jerrycan
				moving_nodes.append(src.jerrycan_fill)
			3:
				src._make_field_tank()
				model=src.field_tank
				moving_nodes.append(src.field_tank_fill)
	# Paint supplies the exact same water height/radius/gauge extents as the
	# camera outfit. Placeholder nodes for the two unselected open vessels
	# remain off-tree and are freed with the scratch builder.
	for property in [&"bucket_water",&"coconut_water"]:
		if not is_instance_valid(src.get(property)):
			var dummy:=Node3D.new()
			src.set(property,dummy)
			src.add_child(dummy)
	src._contents_tier=tier if kit==0 else 0
	src._contents_kit=kit
	var body:=_batch(model,Transform3D.IDENTITY,moving_nodes)
	var work_body:Mesh
	var hinge_mesh:Mesh
	var hinge_rest:=Transform3D.IDENTITY
	if kit==0 and tier in [1,2]:
		var hinge:=model.get_node_or_null("PourBailHinge" if tier==1 else "PourCapHinge") as Node3D
		if hinge:
			var split:=moving_nodes.duplicate()
			split.append(hinge)
			work_body=_batch(model,Transform3D.IDENTITY,split)
			hinge_rest=_to_root(hinge,src)
			var original:=hinge.transform
			hinge.transform=Transform3D.IDENTITY
			hinge_mesh=_batch(hinge,Transform3D.IDENTITY,[])
			hinge.transform=original
	src._paint_contents(.00001)
	var water:Array=[]
	for n:Node3D in moving_nodes:
		var unit:Transform3D=n.transform
		n.transform=Transform3D.IDENTITY
		water.append({"mesh":_batch(n,Transform3D.IDENTITY,[]),"lo":Transform3D.IDENTITY})
		n.transform=unit
		water.back().lo=_to_root(n,src)
	src._paint_contents(1.)
	for i in moving_nodes.size():
		water[i].hi=_to_root(moving_nodes[i],src)
	var points:Dictionary={}
	for id in ["left","right","outlet"]:
		var pt:=src.art_socket(id,Vector3.INF)
		if pt.is_finite():points[id]=pt
	src.free()
	return {"body":body,"art_points":points,"moving":water,"work_body":work_body,"hinge":hinge_mesh,"hinge_rest":hinge_rest}


func lift_support(weight:float,kind:int)->void:
	if is_compass() or _key<0:return
	var pad:=_left_rest
	if weight>0.:
		var pivot:=_left_rest*_left_wrist
		var twist:=Basis(Vector3.RIGHT,(-.30 if kind==4 else -.19)*weight)
		pad.basis=twist*_left_rest.basis
		pad.origin=pivot-pad.basis*_left_wrist+weight*Vector3(-.044,.061,-.108)
	_palms[0].transform=pad
	_support=pad*_left_wrist


# Closed palm rotates about the physical bar, never translates the grip away.
# Contact points remain identical to the held-prop geometry already authored.
func side_handle_pose(work:float,tip:float,support_amount:float,pour_t:float=-1.,aim_weight:=1.)->void:
	_one_hand_support=support_amount
	var roll:=lerpf(lerpf(-100.,-116.,work*(1.-tip)),-18. if _key==1 else 0.,tip)
	var scale:=Vector3(1.,1.12,1.12) if _key==1 else Vector3(.87,1.02,1.06)
	var at:=Hands.BAIL_CENTER if _key==1 else Vector3(-.029,.092,0.)
	var kind:=Hands.Shape.BAIL if _key==1 else Hands.Shape.BAR
	_grip=_fit_hand(1,{"shape":kind,"xf":Transform3D(Basis(Vector3.RIGHT,deg_to_rad(roll))*Basis.from_scale(scale),at)})
	_palms[0].transform=_left_rest
	_support=_left_rest*_left_wrist
	# Match the same hinges used by the first-person model. The actual
	# bucket grip travels with its bail about the hinge; never skate the hand
	# across a rotating bar. The can handle itself stays fixed.
	if _work_body and _hinge.mesh:
		var turn:=smoothstep(.30,.43,minf(pour_t,1.-pour_t)) if pour_t>=0. else 0.
		var opening:=smoothstep(.29,.43,minf(pour_t,1.-pour_t)) if pour_t>=0. else 0.
		turn*=aim_weight;opening*=aim_weight
		var spin:=Basis(Vector3.RIGHT,deg_to_rad(78.)*turn) if _key==1 else Basis(Vector3.BACK,deg_to_rad(-116.)*opening)
		_hinge.visible=(turn if _key==1 else opening)>.00001
		_body.mesh=_work_body if _hinge.visible else _closed_body
		_hinge.transform=_hinge_rest*Transform3D(spin,Vector3.ZERO)
		if _key==1 and _hinge.visible:
			var swivel:=_hinge.transform*_hinge_rest.affine_inverse()
			_palms[1].transform=swivel*_palms[1].transform
			_grip=swivel*_grip

func hanging_wrist()->Vector3:
	var scale:=Vector3(1.,1.12,1.12) if _key==1 else Vector3(.87,1.02,1.06)
	var at:=Hands.BAIL_CENTER if _key==1 else Vector3(-.029,.092,0.)
	var cuff:=Vector3(.073,-.025,.104 if _key==1 else .124)
	return at+Basis(Vector3.RIGHT,deg_to_rad(-100.))*Basis.from_scale(scale)*cuff
