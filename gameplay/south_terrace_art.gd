extends Node3D
## The new dry beach rest reads the existing beach rank; no local economy.
const Plan = preload("res://gameplay/south_terrace_layout.gd")
const Map = preload("res://gameplay/open_map.gd")
const Printed = preload("res://gameplay/boardwalk_print/printed_sign.gd")
var _rank := -1
var _palette := {}

static func populate(parent:Node3D)->Node3D:
	var item:=new()
	item.name="SouthBeachTerrace"
	parent.add_child(item)
	item.set_level(0)
	return item

func _ready()->void:
	for pair in [["oak","#815b40"],["sand","#d5af7e"],["chalk","#eee1c1"],["deep","#1f5a60"],["blue","#568f8e"],["sun","#bd6950"],["brass","#c69755"]]:
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color(pair[1])
		mat.roughness=.92
		_palette[pair[0]]=mat

func set_level(level:int)->void:
	var rank:=clampi(level,0,10)
	if rank==_rank:return
	_rank=rank
	for old in get_children():
		remove_child(old)
		old.queue_free()
	if not Plan.active(rank):return
	for i in 12:
		box(Vector2(18.66+.276*i,26.24),.008,Vector3(.269,.028,1.94),"sand" if i%5<3 else "oak")
	for x:float in [-1.12,0.0,1.12]:
		box(Plan.BENCH+Vector2(x,.035),.199,Vector3(.087,.397,.38),"oak")
	for row in 4:
		box(Plan.BENCH+Vector2(0,-.196+row*.126),.398,Vector3(2.84,.045,.112),"sand")
	for row in 2:
		box(Plan.BENCH+Vector2(0,-.213),.57+row*.11,Vector3(2.82,.086,.061),"oak")
	box(Plan.WAYMARK,.70,Vector3(.075,1.40,.081),"oak")
	var sign_center:=Plan.WAYMARK+Vector2(0,.039)
	box(sign_center,1.223,Vector3(.74,.245,.051),"deep")
	var label:=Printed.new()
	label.text="БЕРЕГОВОЙ ПРИВАЛ"
	label.font_size=28
	label.pixel_size=.00121
	label.modulate=Color("#fff0cf")
	label.position=point(sign_center+Vector2(0,.033),1.238)
	add_child(label)
	if rank>=2:_canopy(rank)
	if rank>=7:_rack(rank)

func _canopy(rank:int)->void:
	var rim:=Plan.ROOF
	var center:=rim.get_center()
	var ceiling:=Map.foot_y(center)
	for site in Plan.POSTS:
		var h:=2.13+ceiling-Map.foot_y(site)
		box(site,h*.5,Vector3(.122,h,.122),"oak")
		box(site,.086,Vector3(.128,.17,.128),"deep")
	for depth:float in [25.48,27.24]:
		box(Vector2(center.x,depth),2.11,Vector3(3.43,.107,.101),"oak")
	for width:float in [18.57,21.79]:
		box(Vector2(width,center.y),2.12,Vector3(.098,.086,1.95),"oak")
	var span:=rim.size.x/10.0
	for stripe in 10:
		var surface:=SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var fabric:StandardMaterial3D = _palette["chalk" if stripe%3!=1 else ("sun" if rank>=5 else "blue")].duplicate()
		fabric.cull_mode=BaseMaterial3D.CULL_DISABLED
		surface.set_material(fabric)
		var lo:=rim.position.x+stripe*span
		var hi:=lo+span
		for band in 8:
			var t:=float(band)/8.0
			var u:=float(band+1)/8.0
			var near:=rim.position.y+t*rim.size.y
			var far:=rim.position.y+u*rim.size.y
			var ya:=ceiling+2.18-.083*sin(t*PI)+.022*t
			var yb:=ceiling+2.18-.083*sin(u*PI)+.022*u
			for p:Vector3 in [Vector3(lo,ya,near),Vector3(hi,yb,far),Vector3(hi,ya,near),Vector3(lo,ya,near),Vector3(lo,yb,far),Vector3(hi,yb,far)]:
				surface.add_vertex(p)
		surface.generate_normals()
		var cloth:=MeshInstance3D.new()
		cloth.mesh=surface.commit()
		add_child(cloth)
	if rank>=3:
		for side:int in [-1,1]:
			for i in mini(rank-2,3):
				box(Vector2(center.x+side*(1.60-i*.198),27.22),2.079,Vector3(.156,.091,.012),"deep" if i%2==0 else "chalk").rotation.z=.08*side
	if rank>=6:
		for i in [2,3]:box(Plan.POSTS[i]+Vector2(0,.01),1.70,Vector3(.091,.123,.090),"brass")
	if rank>=9:box(Vector2(center.x,25.46),2.112,Vector3(2.76,.097,.022),"deep")
	if rank>=10:
		for at in Plan.POSTS:box(at,2.145,Vector3(.09,.068,.09),"brass")

func _rack(rank:int)->void:
	for z:float in [-.60,.60]:box(Plan.RACK+Vector2(0,z),.61,Vector3(.112,1.22,.10),"oak")
	for j in 2:
		box(Plan.RACK,.32+j*.54,Vector3(.60,.065,1.40),"oak")
		# Rounded full hull, not a row of angular boxes. Still inside the same rack footprint.
		var transport := .43+j*.54
		board(Plan.RACK,transport,1.30,.204,.28,"blue" if j==0 else "sun")
		if rank>=8:board(Plan.RACK,transport+.056,.74,.071,.15,"chalk")
		board(Plan.RACK+Vector2(0,-.045),transport+.062,.30,.087,.13,"deep")

func board(at:Vector2,lift:float,long:float,width:float,flat:float,material:String)->void:
	var shape:=CapsuleMesh.new()
	shape.radius=width
	shape.height=long
	shape.radial_segments=18
	shape.rings=5
	var hull:=MeshInstance3D.new()
	hull.mesh=shape
	hull.material_override=_palette[material]
	add_child(hull)
	hull.position=point(at,lift)
	hull.rotation.x=PI*.5
	hull.scale=Vector3(1,1,flat)

func point(at:Vector2,lift:float)->Vector3:
	return Vector3(at.x,Map.foot_y(at)+lift,at.y)

func box(at:Vector2,lift:float,dimensions:Vector3,material:String)->MeshInstance3D:
	var mesh:=BoxMesh.new()
	mesh.size=dimensions
	var item:=MeshInstance3D.new()
	item.mesh=mesh
	item.material_override=_palette[material]
	add_child(item)
	item.position=point(at,lift)
	return item
