extends Node3D
## Cosmetic infrastructure. No interaction, collision, nav or additional save state.
const Map = preload("res://gameplay/open_map.gd")
const ROOT_NAME := &"IsleResortWorks"
const ROAD_SECTIONS := [
	[Vector2(6.32,4.42),Vector2(7.85,4.47)], [Vector2(7.85,4.47),Vector2(9.03,4.18)],
	[Vector2(9.03,4.18),Vector2(10.24,3.55)], [Vector2(10.24,3.55),Vector2(11.42,3.18)],
	[Vector2(11.42,3.18),Vector2(12.54,3.07)], [Vector2(9.03,4.18),Vector2(10.00,4.85)],
	[Vector2(10.00,4.85),Vector2(10.65,5.75)], [Vector2(10.65,5.75),Vector2(10.75,6.63)],
	[Vector2(10.24,3.55),Vector2(10.47,2.38)], [Vector2(10.47,2.38),Vector2(10.42,1.35)],
	[Vector2(1.84,-0.52),Vector2(2.07,-2.02)], [Vector2(2.07,-2.02),Vector2(2.88,-2.55)],
	[Vector2(2.88,-2.55),Vector2(3.43,-2.79)],
]
const POLES: Array[Vector2] = [
	Vector2(7.15,5.04),Vector2(9.94,4.57),Vector2(10.99,6.32),Vector2(12.65,5.70),
	Vector2(10.89,2.81),Vector2(11.12,1.47),
]
const BEACH_SERVICE := Vector2(10.85,-0.20)
const EAST_SERVICE := Vector2(14.45,5.86)

var _height_at: Callable
var _levels := Vector3i(-1,-1,-1)
var _roads: Node3D
var _power: Node3D
var _service: Node3D
var _materials: Dictionary = {}

static func populate(parent: Node3D, ground: Callable) -> Node3D:
	var previous := parent.get_node_or_null(NodePath(ROOT_NAME)) as Node3D
	if previous:
		return previous
	var works := (load("res://gameplay/isle_resort_works.gd") as GDScript).new() as Node3D
	works.name = ROOT_NAME
	works._height_at = ground
	parent.add_child(works)
	works.set_levels(0,0,0)
	return works

func set_levels(roads: int,power: int,services: int) -> void:
	var next := Vector3i(clampi(roads,0,10),clampi(power,0,10),clampi(services,0,10))
	var old := _levels
	_levels = next
	if next.x != old.x:
		_roads = _replace(_roads,"RoadWorks")
		_build_roads(next.x)
	if next.y != old.y:
		_power = _replace(_power,"PowerWorks")
		_build_power(next.y)
	if next.z != old.z:
		_service = _replace(_service,"ResortServices")
		_build_services(next.z)

func _replace(old: Node3D,title: String) -> Node3D:
	if is_instance_valid(old):
		remove_child(old)
		old.queue_free()
	var branch := Node3D.new()
	branch.name = title
	add_child(branch)
	return branch

func _ground(at: Vector2) -> Vector3:
	var h := float(_height_at.call(at)) if _height_at.is_valid() else Map.ground_y(at)
	return Vector3(at.x,h,at.y)

func _build_roads(level: int) -> void:
	if level <= 0:
		return
	var surface := StandardMaterial3D.new()
	surface.roughness = 0.94
	surface.vertex_color_use_as_albedo = true
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var base := Color("#b69e73") if level < 4 else (Color("#b9af91") if level < 7 else Color("#aea992"))
	var trim := Color("#c7b695") if level < 7 else Color("#d0c3a6")
	var installed := range(level)
	if level >= 3:
		installed.append(10)
	if level >= 5:
		installed.append(11)
	if level >= 7:
		installed.append(12)
	# One shared planar tessellation of the union, not one translucent or
	# coplanar strip per segment. Turns and forks now have one paving surface.
	var eastern: Array = []
	var harbor: Array = []
	for i: int in installed:
		if i >= 10:
			harbor.append(ROAD_SECTIONS[i])
		else:
			eastern.append(ROAD_SECTIONS[i])
	var half_width := 0.47 + level * 0.012
	_road_union(st, eastern, half_width, base, trim, level)
	_road_union(st, harbor, half_width, base, trim, level)
	st.index()
	st.generate_normals()
	var road := _mesh(_roads,Vector3.ZERO,st.commit(),surface)
	road.name = &"JoinedRoadSurface"
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if level >= 5:
		var wood := _mat("#805f45",0.86)
		var navy := _mat("#3a6870",0.72)
		_sign(_roads,_ground(Vector2(9.26,4.82)),"ДОРОГИ • %02d" % level,wood,navy)

# Marching triangles on a shared grid. Each road triangle stays inside one
# lattice half-cell; neighboring halves can share edges but never area.
const ROAD_CELL := 0.105
const ROAD_LIFT := 0.044

func _road_union(out: SurfaceTool, sections: Array, half_width: float,
		base: Color, trim: Color, level: int) -> void:
	if sections.is_empty():
		return
	var bounds := Rect2(sections[0][0],Vector2.ZERO)
	for section: Array in sections:
		bounds = bounds.expand(section[0]).expand(section[1])
	bounds = bounds.grow(half_width + ROAD_CELL * 2.0)
	var first := Vector2i((bounds.position / ROAD_CELL).floor())
	var last := Vector2i((bounds.end / ROAD_CELL).ceil())
	var count := last - first + Vector2i.ONE
	var values := PackedFloat32Array()
	values.resize(count.x * count.y)
	for row in count.y:
		for col in count.x:
			var at := Vector2(first + Vector2i(col,row)) * ROAD_CELL
			var distance := INF
			for section: Array in sections:
				var nearest := Geometry2D.get_closest_point_to_segment(at,section[0],section[1])
				distance = minf(distance, at.distance_squared_to(nearest))
			values[row*count.x+col] = half_width - sqrt(distance)
	var heights := {}
	for row in range(count.y - 1):
		for col in range(count.x - 1):
			var k := row*count.x + col
			var a := Vector2(first + Vector2i(col,row)) * ROAD_CELL
			var b := Vector2(first + Vector2i(col+1,row)) * ROAD_CELL
			var c := Vector2(first + Vector2i(col+1,row+1)) * ROAD_CELL
			var d := Vector2(first + Vector2i(col,row+1)) * ROAD_CELL
			var f0 := values[k]
			var f1 := values[k+1]
			var f2 := values[k+count.x+1]
			var f3 := values[k+count.x]
			if maxf(maxf(f0,f1),maxf(f2,f3)) <= 0.0:
				continue
			_road_clip(out, [a,b,c], [f0,f1,f2], heights, base, trim, level)
			_road_clip(out, [a,c,d], [f0,f2,f3], heights, base, trim, level)

func _road_clip(out: SurfaceTool, points: Array[Vector2], values: Array[float],
		heights: Dictionary, base: Color, trim: Color, level: int) -> void:
	var shape := PackedVector2Array()
	var depth := PackedFloat32Array()
	for i in 3:
		var j := (i+1)%3
		var a := values[i]
		var b := values[j]
		if a >= 0.0:
			shape.append(points[i])
			depth.append(a)
		if (a > 0.0 and b < 0.0) or (a < 0.0 and b > 0.0):
			shape.append(points[i].lerp(points[j],a/(a-b)))
			depth.append(0.0)
	for i in range(1, shape.size()-1):
		if absf((shape[i]-shape[0]).cross(shape[i+1]-shape[0])) <= 0.00000001:
			continue
		for j in [0,i,i+1]:
			var p := shape[j]
			var h: float
			if heights.has(p):
				h = heights[p]
			else:
				h = _ground(p).y
				heights[p] = h
			var variation := 0.035 + 0.025*sin(p.x*7.9+p.y*5.7) + 0.018*cos(p.y*18.1-p.x*11.3)
			var color := base.darkened(variation)
			if level >= 3:
				# A single continuous shoulder; no disconnected edge blocks
				# can protrude through the interior of a branch intersection.
				var shoulder := (1.0 - smoothstep(0.015,0.090,depth[j])) * 0.69
				color = color.lerp(trim, shoulder)
			out.set_color(color)
			out.add_vertex(Vector3(p.x,h + ROAD_LIFT,p.y))

func _build_power(level: int) -> void:
	if level <= 0:
		return
	var wood := _mat("#89694e",0.80)
	var navy := _mat("#425f66",0.55,0.22)
	var brass := _mat("#ba8b57",0.47,0.28)
	var warm := _mat("#f2d89e",0.59)
	for i in mini(POLES.size(),ceili(float(level)*0.67)):
		if not Map.walkable(POLES[i]):
			continue
		var at := _ground(POLES[i])
		var tall := 1.49 if level < 6 else 1.71
		_cyl(_power,at+Vector3.UP*(tall*0.5),0.041,0.059,tall,wood)
		_cyl(_power,at+Vector3.UP*0.073,0.072,0.087,0.142,navy)
		_beam(_power,at+Vector3.UP*(tall-0.09),at+Vector3(-0.177,tall-0.09,0),0.039,navy)
		var lamp := at+Vector3(-0.172,tall-0.100,0)
		_cyl(_power,lamp,0.040,0.089,0.074,brass if level >= 5 else navy)
		_cyl(_power,lamp-Vector3.UP*0.036,0.059,0.059,0.012,warm)
		if level >= 7:
			_box(_power,at+Vector3(0,0.84,0.044),Vector3(0.099,0.146,0.053),navy)
		if level >= 9 and i in [0,2,4]:
			var light := OmniLight3D.new()
			light.light_color = Color("#ffe4b2")
			light.light_energy = 0.22
			light.omni_range = 1.98
			light.position = lamp - Vector3.UP*0.09
			_power.add_child(light)
	if level >= 4:
		var at := _ground(Vector2(12.17,5.17))
		_box(_power,at+Vector3.UP*0.143,Vector3(0.531,0.277,0.342),navy)
		_box(_power,at+Vector3.UP*0.304,Vector3(0.557,0.069,0.365),brass)
		_text(_power,"СЕТЬ • %02d" % level,at+Vector3(0,0.177,0.178),0.00103)
		if level >= 10:
			var solar := _mat("#3a5369",0.48,0.28)
			var panel_center := at + Vector3(-0.02,0.595,-0.093)
			_beam(_power,at+Vector3(-0.11,0.324,-0.10),panel_center+Vector3(-0.11,0,0),0.041,navy)
			_box(_power,panel_center,Vector3(0.474,0.049,0.273),solar).rotation.x = 0.26
			for i in 4:
				_box(_power,panel_center+Vector3(-0.171+i*0.114,0.023,0),Vector3(0.009,0.006,0.251),brass).rotation.x = 0.26
		if level >= 8:
			for z in [-0.103,0.10]:
				_cyl(_power,at+Vector3(0.14,0.378,z),0.052,0.066,0.105,navy)

func _build_services(level: int) -> void:
	if level <= 0:
		return
	var wood := _mat("#967050",0.86)
	var teal := _mat("#427d7b",0.68,0.10)
	var cream := _mat("#e0cba6",0.76)
	var steel := _mat("#4a6267",0.62,0.24)
	var aqua := _mat("#8fbcb3",0.70)
	var sand := _ground(BEACH_SERVICE)
	_bin(sand,teal,steel)
	if level >= 2:
		_bench(_ground(Vector2(11.57,0.48)),wood,steel)
	if level >= 3:
		_sign(_service,sand+Vector3(-0.49,0,0.06),"СЕРВИС • %02d" % level,wood,teal)
	if level >= 4:
		_bin(_ground(Vector2(12.54,5.08)),teal,steel)
	if level >= 5:
		_bench(_ground(EAST_SERVICE),wood,steel)
	if level >= 6:
		_rinse(sand+Vector3(0.65,0,0.32),steel,cream,teal)
	if level >= 7:
		var rest := _ground(Vector2(14.55,5.87))
		for x in [-0.62,0.62]:
			_beam(_service,rest+Vector3(x,0,-0.236),rest+Vector3(x,1.58,-0.236),0.068,wood)
		_beam(_service,rest+Vector3(-0.66,1.545,-0.22),rest+Vector3(0.66,1.545,-0.22),0.074,wood)
		var cap := _box(_service,rest+Vector3(0,1.587,-0.178),Vector3(1.48,0.059,0.73),teal)
		cap.rotation.x = 0.13
		_box(_service,rest+Vector3(0.025,1.38,-0.22),Vector3(0.72,0.16,0.065),steel)
		_text(_service,"ЗОНА ОТДЫХА",rest+Vector3(0.025,1.38,-0.180),0.00128)
	if level >= 8:
		_bin(_ground(Vector2(15.15,5.25)),aqua,steel)
	if level >= 9:
		var store := _ground(Vector2(14.59,6.42))
		_box(_service,store+Vector3.UP*0.238,Vector3(0.75,0.46,0.319),teal)
		_box(_service,store+Vector3.UP*0.486,Vector3(0.774,0.054,0.356),cream)
		for x in [-0.11,0.11]:
			_box(_service,store+Vector3(x,0.269,0.166),Vector3(0.028,0.093,0.020),steel)
	if level >= 10:
		var welcome := _ground(Vector2(13.14,5.96))
		_sign(_service,welcome,"КУРОРТ",wood,teal)
		for x in [-0.22,0.19]:
			_cyl(_service,welcome+Vector3(x,0.07,0.08),0.117,0.096,0.146,cream)
			for k in 5:
				var a := float(k)*TAU/5.0
				_beam(_service,welcome+Vector3(x,0.122,0.08),
					welcome+Vector3(x+cos(a)*0.11,0.246+0.026*sin(a),0.08+sin(a)*0.111),0.021,aqua)

func _bin(at: Vector3,body: Material,lid: Material) -> void:
	_cyl(_service,at+Vector3.UP*0.214,0.164,0.132,0.436,body)
	_cyl(_service,at+Vector3.UP*0.449,0.159,0.171,0.041,lid)
	_box(_service,at+Vector3(0,0.344,0.16),Vector3(0.190,0.064,0.016),lid)

func _bench(at: Vector3,wood: Material,steel: Material) -> void:
	for x in [-0.42,0.42]:
		_beam(_service,at+Vector3(x,0,-0.142),at+Vector3(x,0.635,-0.142),0.054,steel)
		_beam(_service,at+Vector3(x,0,0.143),at+Vector3(x,0.303,0.143),0.049,steel)
	for z in [-0.126,0.0,0.126]:
		_box(_service,at+Vector3(0,0.294,z),Vector3(1.035,0.048,0.117),wood)
	for y in [0.431,0.572]:
		_box(_service,at+Vector3(0,y,-0.136),Vector3(1.041,0.111,0.043),wood)

func _rinse(at: Vector3,steel: Material,cream: Material,teal: Material) -> void:
	_cyl(_service,at+Vector3.UP*0.331,0.049,0.065,0.672,steel)
	_cyl(_service,at+Vector3.UP*0.675,0.162,0.105,0.103,cream)
	_cyl(_service,at+Vector3.UP*0.731,0.117,0.118,0.014,teal)
	_beam(_service,at+Vector3(0,0.725,-0.096),at+Vector3(0,0.854,-0.096),0.026,steel)
	_beam(_service,at+Vector3(0,0.854,-0.096),at+Vector3(0,0.854,-0.019),0.024,steel)

func _sign(parent: Node3D,at: Vector3,words: String,wood: Material,teal: Material) -> void:
	_beam(parent,at,at+Vector3.UP*1.043,0.062,wood)
	_box(parent,at+Vector3.UP*0.901,Vector3(0.686,0.241,0.071),wood)
	_box(parent,at+Vector3(0,0.901,0.039),Vector3(0.638,0.196,0.019),teal)
	_text(parent,words,at+Vector3(0,0.901,0.051),0.00136)

func _mat(c: String,r: float,m := 0.0) -> StandardMaterial3D:
	var key := "%s,%.2f,%.2f" % [c,r,m]
	if not _materials.has(key):
		var finish := StandardMaterial3D.new()
		finish.albedo_color = Color(c)
		finish.roughness = r
		finish.metallic = m
		_materials[key] = finish
	return _materials[key] as StandardMaterial3D

func _tri(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,tone: Color) -> void:
	for v in [a,c,b]:
		st.set_color(tone)
		st.add_vertex(v)

func _text(parent: Node3D,s: String,at: Vector3,px: float) -> void:
	var text := preload("res://gameplay/boardwalk_print/printed_sign.gd").new()
	text.text = s
	text.pixel_size = px
	text.font_size = 43
	text.outline_size = 0
	text.modulate = Color("#fff1d2")
	text.position = at
	parent.add_child(text)

func _mesh(parent: Node3D,at: Vector3,mesh: Mesh,material: Material) -> MeshInstance3D:
	var ins := MeshInstance3D.new()
	ins.mesh = mesh
	ins.material_override = material
	ins.position = at
	parent.add_child(ins)
	return ins

func _box(parent: Node3D,at: Vector3,size: Vector3,material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(parent,at,mesh,material)

func _cyl(parent: Node3D,at: Vector3,a: float,b: float,h: float,material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = a
	mesh.bottom_radius = b
	mesh.height = h
	mesh.radial_segments = 12
	mesh.rings = 0
	_mesh(parent,at,mesh,material)

func _beam(parent: Node3D,a: Vector3,b: Vector3,w: float,material: Material) -> void:
	var d := b-a
	if d.length_squared() > 0.000001:
		_box(parent,a.lerp(b,0.5),Vector3(w,d.length(),w),material).quaternion = Quaternion(Vector3.UP,d.normalized())
