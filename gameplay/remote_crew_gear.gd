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
var _key := -1
var _tier := 0
var _kit := 0
var _seat := 0
var _grip := Vector3.ZERO
var _support := Vector3.ZERO
var _skin := StandardMaterial3D.new()
var _left_rest:=Transform3D.IDENTITY
var _left_wrist:=Vector3.ZERO
var _palms: Array[MeshInstance3D] = []

func _ready() -> void:
	for node in [_body,_fill,_extra]:
		add_child(node)
	_body.name = "ToolMesh"
	_fill.name = "WaterMark"
	_extra.name = "WaterVolume"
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

func grip() -> Vector3:
	return _grip

func support() -> Vector3:
	return _support

func two_hands() -> bool:
	return not is_compass()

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
	if not is_instance_valid(_compass_prop):
		_compass_prop=CompassProp.new()
		_compass_prop.name="RemotePocketCompass"
		add_child(_compass_prop)
	_compass_prop.show()
	_body.hide()
	_fill.hide()
	_extra.hide()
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
		if not _cache.has(key):
			_cache[key]=_build(_tier,_kit)
		var data:Dictionary=_cache[key]
		_body.mesh=data.body
		_moving=data.moving
		var anchors:=Hands.grip_anchors(_tier,_kit)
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
			if not groups.has(mat):
				var st:=SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				st.set_material(mat)
				groups[mat]=st
			(groups[mat] as SurfaceTool).append_from(leaf.mesh,s,xf)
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
	src.free()
	return {"body":body,"moving":water}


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
