extends RefCounted
## Pure scenery and a shared centerline. The live photo/water/save rules own
## their existing world coords, immutable here.
const Map = preload("res://gameplay/open_map.gd")
const Post = preload("res://economy/isle_photo_postcard.gd")
const Printed = preload("res://gameplay/boardwalk_print/printed_sign.gd")
const ROOT := &"FarWalks8"
const EAST_GATE := Vector2(35.74,45.78)
const NORTH_RETURN := Vector2(-8.32,92.15)
const EAST_SPLIT := Vector2(47.10,69.10)
const EAST_APPROACH: Array[Vector2] = [EAST_GATE,Vector2(36.88,46.47),Vector2(38.52,45.59),
	Vector2(41.55,45.77),Vector2(44.20,46.83),Vector2(46.10,48.10),Post.STANDS[0]]
const EAST_LINK: Array[Vector2] = [EAST_SPLIT,Vector2(43,69.90),Vector2(38,66.10),
	Vector2(34.8,61.90),Vector2(33.20,55.00),Vector2(32.60,50.70),Vector2(33.65,46.60),EAST_GATE]
const NORTH_LINK: Array[Vector2] = [NORTH_RETURN,Vector2(-2.20,92.80),Vector2(4.80,92.30),
	Vector2(12.20,91.10),Vector2(19.80,89.00),Vector2(27.80,86.40),Vector2(35.00,84.00),
	Vector2(40.80,80.80),Vector2(44.80,76.80),Vector2(46.10,73.00),EAST_SPLIT]
const C2_ACCESS: Array[Vector2] = [EAST_SPLIT,Post.STANDS[1]]
# site, incoming observer, title, word below title
const SIGN_SITES := [
	[Vector2(35.13,47.52),Vector2(31.7,44.3),"ДАЛЬНЯЯ БУХТА","ДВЕ ФОТОТОЧКИ"],
	[Vector2(44.27,52.95),Vector2(46.9,49.8),"ДОМИК СЕТЕЙ","СУХИМ ОБХОДОМ"],
	[Vector2(45.75,68.04),Vector2(48.35,69.0),"К БУХТЕ","ВНУТРЕННИЙ ВОЗВРАТ"],
	[Vector2(47.62,71.22),Vector2(46.80,69.46),"СЕВЕРНЫЙ МЫС","ПОДЪЁМ"],
	[Vector2(-7.18,91.28),Vector2(-6.9,89.1),"ДАЛЬНЯЯ БУХТА","СЕВЕРО-ВОСТОК"],
]
static var _sampled: Array[PackedVector2Array] = []

static func photo_path() -> Array[Vector2]:
	var route: Array[Vector2] = []
	route.assign(Post.WALK_BETWEEN)
	return route

static func paths() -> Array:
	return [EAST_APPROACH,photo_path(),C2_ACCESS,EAST_LINK,NORTH_LINK]

static func sampled() -> Array[PackedVector2Array]:
	if not _sampled.is_empty():
		return _sampled
	for route:Array in paths():
		var segments:=PackedVector2Array()
		for i in route.size()-1:
			var a:Vector2=route[i]
			var b:Vector2=route[i+1]
			var pre:Vector2=route[maxi(i-1,0)]
			var post:Vector2=route[mini(i+2,route.size()-1)]
			var count:=maxi(2,ceili(a.distance_to(b)/.29))
			for j in count:
				segments.append(a.cubic_interpolate(b,pre,post,float(j)/count))
		segments.append(route.back())
		_sampled.append(segments)
	return _sampled

static func clears_plant(at:Vector2,radius:float) -> bool:
	if at.y<42.0 or at.y>96.0 or at.x< -10.0 or at.x>52.0:
		return false
	for route in sampled():
		if at.x < minf(route[0].x,route[-1].x)-7.0 or at.x > maxf(route[0].x,route[-1].x)+7.0:
			continue
		for i in route.size()-1:
			var a:=route[i]
			var b:=route[i+1]
			if at.x<minf(a.x,b.x)-radius or at.x>maxf(a.x,b.x)+radius or at.y<minf(a.y,b.y)-radius or at.y>maxf(a.y,b.y)+radius:
				continue
			if at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at,a,b))<radius*radius:
				return true
	return false

## One small additive mesh using the island's existing worn-sand ribbon
## and lit shader; no terrain rebuild, new pass, road width or new physics.
static func populate(parent:Node3D, source_trails:Node) -> Node3D:
	var previous:=parent.get_node_or_null(NodePath(ROOT)) as Node3D
	if previous:
		return previous
	var art:=Node3D.new()
	art.name=ROOT
	parent.add_child(art)
	var old_mesh:=source_trails.get_child(0) as MeshInstance3D
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(0)
	var widths:=[1.15,1.10,0.93,1.23,1.22]
	var middle:Color=source_trails.sand_middle
	var edge:Color=source_trails.sand_edge
	var routes:=paths()
	source_trails.sand_middle=Color("#cfb584")
	source_trails.sand_edge=Color("#b09a70")
	for i in routes.size():
		source_trails._ribbon(surface,routes[i],widths[i],26.1+float(i)*1.61)
	source_trails.sand_middle=middle
	source_trails.sand_edge=edge
	surface.index()
	surface.generate_normals()
	var road:=MeshInstance3D.new()
	road.name=&"WornGroundStrips"
	road.mesh=surface.commit()
	road.material_override=old_mesh.material_override
	road.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	art.add_child(road)
	_install_edge_stones(art)
	var wood:=StandardMaterial3D.new()
	wood.albedo_color=Color("#765842")
	wood.roughness=.91
	var cream:=StandardMaterial3D.new()
	cream.albedo_color=Color("#e0c49a")
	cream.roughness=.90
	for item:Array in SIGN_SITES:
		_install_sign(art,item,wood,cream)
	return art

## Small local stone pairs give a periodic walking cue on the dusk trail.
## One very small batch, no collider, no light and no props in a C lens.
static func _install_edge_stones(art:Node3D) -> void:
	var cues: Array[Transform3D]=[]
	var polys:=sampled()
	for index:int in [1,3,4]:
		var poly:=polys[index]
		var distance:=3.0
		var count:=0
		for i in poly.size()-1:
			var a:=poly[i]
			var b:=poly[i+1]
			var chord:=a.distance_to(b)
			distance-=chord
			if distance>0.0:
				continue
			distance=6.9+float((i+index)%4)
			var direction:=a.direction_to(b)
			var side:=1.0 if (count+index)%2==0 else -1.0
			count+=1
			for k in 2:
				var p:=a+direction*.145*k+direction.orthogonal()*(.65+.13*k)*side
				if Post.blocks_scatter(p,.44):
					continue
				var scale:=Vector3(.91,.42,.81) if k==0 else Vector3(.65,.29,.68)
				cues.append(Transform3D(Basis.from_scale(scale),Vector3(p.x,Map.foot_y(p)-.012,p.y)))
	var pebble:=SphereMesh.new()
	pebble.radius=.12
	pebble.height=.18
	pebble.radial_segments=7
	pebble.rings=3
	var beachstone:=StandardMaterial3D.new()
	beachstone.albedo_color=Color("#a99b80")
	beachstone.roughness=.97
	pebble.material=beachstone
	var buffer:=MultiMesh.new()
	buffer.transform_format=MultiMesh.TRANSFORM_3D
	buffer.mesh=pebble
	buffer.instance_count=cues.size()
	for i in cues.size():
		buffer.set_instance_transform(i,cues[i])
	var batch:=MultiMeshInstance3D.new()
	batch.name=&"EmbeddedTrailStones"
	batch.multimesh=buffer
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	art.add_child(batch)

static func _install_sign(art:Node3D, item:Array, wood:Material, cream:Material) -> void:
	var at:Vector2=item[0]
	var observer:Vector2=item[1]
	var front:Vector2=(observer-at).normalized()
	var sign:=Node3D.new()
	sign.name=&"SideStakedWaymark"
	sign.position=Vector3(at.x,Map.foot_y(at),at.y)
	sign.rotation.y=atan2(front.x,front.y)
	art.add_child(sign)
	_box(sign,Vector3(0,.433,0),Vector3(.080,.90,.072),wood)
	_box(sign,Vector3(0,.815,0.016),Vector3(.74,.30,.055),cream)
	var title:=Printed.new()
	title.text=String(item[2])+"\n"+String(item[3])
	title.modulate=Color("#fff0cf")
	title.painted_face_color=Color("#426464")
	title.painted_face_size=Vector2(.692,.254)
	title.painted_face_depth=.009
	title.position=Vector3(0,.815,.050)
	sign.add_child(title)

static func _box(host:Node3D, at:Vector3, size:Vector3, mat:Material) -> void:
	var mesh:=BoxMesh.new()
	mesh.size=size
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	node.material_override=mat
	node.position=at
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(node)
