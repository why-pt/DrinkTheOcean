extends RefCounted
## Western footpath links two existing trail branches. Layout is shared by
## trail paint, plant trimming, the two real rest stops and host collision.
const Map = preload("res://gameplay/open_map.gd")
const Surfaces = preload("res://gameplay/coast_surfaces.gd")
const ROOT := &"WestRingRestStops"
const WEST_FORK := Vector2(-30.8,47.51)
const NORTH_FORK := Vector2(-5.71,83.35)
const WEST_VIEW := Vector2(-52.05,55.56)
const GROVE := Vector2(-28.72,74.95)
const VIEW_YAW := PI/2.0
const GROVE_YAW := PI
const JUMP_PAD := 0.475
const ROOF_BOTTOM := 2.08
const LOOP: Array[Vector2] = [
	WEST_FORK,Vector2(-34.69,47.78),Vector2(-41.5,50.2),Vector2(-46.5,51.25),
	Vector2(-49.3,53.35),Vector2(-49.82,55.65),Vector2(-50.0,56.5),Vector2(-48.3,61.5),
	Vector2(-45,64.7),Vector2(-38.3,68.0),Vector2(-33.8,70.5),Vector2(-28.0,72.7),
	Vector2(-22.8,75.2),Vector2(-17.7,79.8),Vector2(-11.7,82.0),NORTH_FORK,
]
const VIEW_SPUR: Array[Vector2] = [LOOP[5],Vector2(-50.93,55.46),WEST_VIEW]
const GROVE_SPUR: Array[Vector2] = [LOOP[11],Vector2(-28.58,73.68),GROVE]
const LOOKOUT_RAIL := Vector2(0,-1.07)
const LOOKOUT_BENCH := Vector2(1.58,0.22)
const GROVE_BENCH := Vector2(0,-1.24)
const ROOF := Vector2(0,-0.41)
const GROVE_POSTS: Array[Vector2] = [Vector2(-1.27,-1.39), Vector2(1.27,-1.39),
	Vector2(-1.27,0.40), Vector2(1.27,0.40)]
static var _sampled: Array[PackedVector2Array] = []

static func paths() -> Array:
	return [LOOP, VIEW_SPUR, GROVE_SPUR]

static func point(at: Vector2, yaw: float, offset: Vector2) -> Vector2:
	return at + offset.rotated(-yaw)

static func sampled_paths() -> Array[PackedVector2Array]:
	if not _sampled.is_empty():
		return _sampled
	for route: Array in paths():
		var poly := PackedVector2Array()
		for i in route.size()-1:
			var a: Vector2=route[i]
			var b: Vector2=route[i+1]
			var before:Vector2=route[maxi(i-1,0)]
			var after:Vector2=route[mini(i+2,route.size()-1)]
			var n:=maxi(2,ceili(a.distance_to(b)/.29))
			for j in n:
				poly.append(a.cubic_interpolate(b,before,after,float(j)/n))
		poly.append(route.back())
		_sampled.append(poly)
	return _sampled

static func clears_plant(at: Vector2, kind: int) -> bool:
	# Coast plant placement isn't touched: the closest approach to sea is
	# still inland of the northern dune band. Preserve RNG outside the track.
	if kind == 2 or at.x > -2.5 or at.x < -57.0 or at.y < 44.0 or at.y > 88.0:
		return false
	var reach := 2.71 if kind == 0 else (1.03 if kind == 1 else .67)
	var pad := 3.48 if kind == 0 else 2.19
	if at.distance_squared_to(WEST_VIEW)<pad*pad or at.distance_squared_to(GROVE)<pad*pad:
		return true
	for curve in sampled_paths():
		for i in curve.size()-1:
			var a:=curve[i]
			var b:=curve[i+1]
			if at.x < minf(a.x,b.x)-reach or at.x > maxf(a.x,b.x)+reach or at.y < minf(a.y,b.y)-reach or at.y > maxf(a.y,b.y)+reach:
				continue
			if at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at,a,b))<reach*reach:
				return true
	return false

static func _shape(at: Vector2,yaw:float,local:Vector2,half:Vector2,top:float,bottom:float=0.)->Dictionary:
	return {"center":point(at,yaw,local),"half":half,"yaw":yaw,"top":top,"bottom":bottom}

static func _bench_shapes(o:Array, at:Vector2, yaw:float, local:Vector2, back:float)->void:
	o.append(_shape(at,yaw,local,Vector2(.74,.2275),JUMP_PAD))
	o.append(_shape(at,yaw,local+Vector2(0,back*.193),Vector2(.67,.043),.84))

static func obstacles() -> Array:
	var result: Array=[]
	_bench_shapes(result,WEST_VIEW,VIEW_YAW,LOOKOUT_BENCH,1.0)
	_bench_shapes(result,GROVE,GROVE_YAW,GROVE_BENCH,-1.0)
	result.append(_shape(WEST_VIEW,VIEW_YAW,LOOKOUT_RAIL,Vector2(1.56,.055),.93))
	for offset:Vector2 in GROVE_POSTS:
		result.append(_shape(GROVE,GROVE_YAW,offset,Vector2(.065,.065),2.28))
	result.append(_shape(GROVE,GROVE_YAW,ROOF,Vector2(1.49,1.07),2.28,ROOF_BOTTOM))
	return result

static func populate(parent:Node3D)->Node3D:
	var previous:=parent.get_node_or_null(NodePath(ROOT)) as Node3D
	if previous:
		return previous
	var ring:=Node3D.new()
	ring.name=ROOT
	parent.add_child(ring)
	var wood:=Surfaces.wood()
	var slate:=_paint(Color("#6d8580"),.86)
	var chalk:=_paint(Color("#e1c49b"),.87)
	var canvas:=_paint(Color("#dec18b"),.95)
	var stripe:=_paint(Color("#73968d"),.95)
	var canvas_gold:=_paint(Color("#b98957"),.94)
	_pad(ring,WEST_VIEW,Vector2(1.71,1.93),VIEW_YAW)
	_pad(ring,GROVE,Vector2(1.89,2.14),GROVE_YAW)
	var outlook:=_group(ring,&"WindLedge",WEST_VIEW,VIEW_YAW)
	var clearing:=_group(ring,&"QuietGrove",GROVE,GROVE_YAW)
	_bench(outlook,WEST_VIEW,VIEW_YAW,LOOKOUT_BENCH,1.0,wood,slate)
	_bench(clearing,GROVE,GROVE_YAW,GROVE_BENCH,-1.0,wood,slate)
	_rail(outlook,WEST_VIEW,VIEW_YAW,wood,chalk)
	for offset:Vector2 in GROVE_POSTS:
		_post(clearing,GROVE,GROVE_YAW,offset,2.27,.13,wood)
		_box(clearing,Vector3(offset.x,2.145,offset.y),Vector3(.158,.136,.16),slate)
	for x:float in [-1.27,1.27]:
		_box(clearing,Vector3(x,2.12,ROOF.y-.08),Vector3(.083,.08,1.98),wood)
	for z:float in [-1.39,0.40]:
		_box(clearing,Vector3(0,2.127,z),Vector3(2.75,.078,.117),wood)
	for i in 7:
		var x:float=(float(i)-3.0)*.417
		var bow:=.061*cos(float(i-3)*.52)
		var m:=canvas if i%2==0 else stripe
		_box(clearing,Vector3(x,2.158+bow,ROOF.y),Vector3(.42,.033,2.14),m)
		_box(clearing,Vector3(x,2.123+bow,ROOF.y+1.052),Vector3(.406,.082,.026),m)
	_box(clearing,Vector3(0,2.08,ROOF.y+1.058),Vector3(2.88,.038,.033),canvas_gold)
	return ring

static func _group(parent:Node3D,name_:StringName,at:Vector2,yaw:float)->Node3D:
	var site:=Node3D.new()
	site.name=name_
	site.position=Vector3(at.x,Map.foot_y(at),at.y)
	site.rotation.y=yaw
	parent.add_child(site)
	return site

static func _paint(color:Color,roughness:float)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=color
	m.roughness=roughness
	return m

static func _box(parent:Node3D,at:Vector3,size:Vector3,material:Material)->void:
	var part:=BoxMesh.new()
	part.size=size
	var node:=MeshInstance3D.new()
	node.mesh=part
	node.material_override=material
	node.position=at
	parent.add_child(node)

static func _post(parent:Node3D,at:Vector2,yaw:float,offset:Vector2,top_y:float,width:float,material:Material)->void:
	var base:=Map.foot_y(point(at,yaw,offset))-parent.position.y-.035
	var height:=maxf(.07,top_y-base)
	_box(parent,Vector3(offset.x,base+height*.5,offset.y),Vector3(width,height,width),material)

static func _bench(parent:Node3D,at:Vector2,yaw:float,local:Vector2,back:float,wood:Material,paint:Material)->void:
	# Levelling to nearby ground does not require either a stair or a platform.
	var seat:=Map.foot_y(point(at,yaw,local))-parent.position.y+JUMP_PAD
	for x:float in [-.53,.53]:
		for z:float in [-.151,.151]:
			_post(parent,at,yaw,local+Vector2(x,z),seat-.055,.104,paint)
		_post(parent,at,yaw,local+Vector2(x,back*.196),seat+.34,.073,paint)
	for j in 3:
		_box(parent,Vector3(local.x,seat-.026,local.y+(float(j)-1.)*.1475),Vector3(1.48,.052,.145),wood)
	for y:float in [seat+.166,seat+.29]:
		_box(parent,Vector3(local.x,y,local.y+back*.196),Vector3(1.34,.103,.071),wood)

static func _rail(parent:Node3D,at:Vector2,yaw:float,wood:Material,edge:Material)->void:
	for x:float in [-1.48,0.0,1.48]:
		var local:=LOOKOUT_RAIL+Vector2(x,0.)
		_post(parent,at,yaw,local,.943,.12,wood)
		_box(parent,Vector3(local.x,.946,local.y),Vector3(.151,.046,.15),edge)
	for y:float in [.58,.86]:
		_box(parent,Vector3(LOOKOUT_RAIL.x,y,LOOKOUT_RAIL.y),Vector3(3.12,.071,.105),wood)

static func _pad(parent:Node3D,at:Vector2,radius:Vector2,yaw:float)->void:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 5:
		for i in 31:
			var a:=_gravel_vertex(at,radius,yaw,row,i)
			var b:=_gravel_vertex(at,radius,yaw,row,i+1)
			var c:=_gravel_vertex(at,radius,yaw,row+1,i)
			var d:=_gravel_vertex(at,radius,yaw,row+1,i+1)
			if row>0:
				_gravel_face(tool,a,b,c,row)
			_gravel_face(tool,c,b,d,row)
	tool.index()
	tool.generate_normals()
	var surface:=MeshInstance3D.new()
	surface.mesh=tool.commit()
	var m:=_paint(Color.WHITE,.97)
	m.vertex_color_use_as_albedo=true
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	surface.material_override=m
	surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(surface)

static func _gravel_vertex(at:Vector2,radius:Vector2,yaw:float,row:int,index:int)->Vector3:
	var t:=float(row)/5.
	var a:=TAU*float(index%31)/31.
	var wiggle:=1.0+.066*sin(a*5.+.6)+.047*cos(a*3.1)
	var p:=point(at,yaw,Vector2(cos(a),sin(a))*radius*(t*wiggle))
	return Vector3(p.x,Map.ground_y(p)+.014,p.y)

static func _gravel_face(tool:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,row:int)->void:
	var shade:=Color("#ae936c")
	var opacity:=1.-smoothstep(2.,5.,float(row))
	for p:Vector3 in [a,b,c]:
		var ink:=shade.lerp(Color("#beaa7d"),.28+.17*sin(p.x*7.+p.z*6.))
		ink.a=opacity*.32
		tool.set_color(ink)
		tool.add_vertex(p)
