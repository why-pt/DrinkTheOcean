extends Node3D
## Decorative harbor and beach stages. No collision, navigation or schedule changes.
const Map = preload("res://gameplay/open_map.gd")
const FERRY_BERTH := Vector2(1.98,-6.62)
const REST_SITES: Array[Vector2] = [Vector2(7.21,-2.62),Vector2(9.29,-2.52),Vector2(11.13,-1.92)]
var height_at: Callable
var _port_level := -1
var _beach_level := -1
var _port: Node3D
var _beach: Node3D
var _ferry: Node3D
var _water := Map.TIDE_FULL
var _resident_rank := 0
var _resident_clock := 0
var _materials: Dictionary = {}

static func populate(parent: Node3D, ground: Callable) -> Node3D:
	var reused := parent.get_node_or_null("IsleTourismShore") as Node3D
	if reused:
		return reused
	var node := (load("res://gameplay/isle_tourism_shore.gd") as GDScript).new() as Node3D
	node.name = "IsleTourismShore"
	node.height_at = ground
	parent.add_child(node)
	node.set_levels(0,0)
	return node

func set_levels(port: int, beach: int) -> void:
	var p := clampi(port,0,10)
	var b := clampi(beach,0,10)
	if p != _port_level:
		_port_level = p
		_build_port()
	if b != _beach_level:
		_beach_level = b
		_build_beach()

func set_water_height(y: float) -> void:
	if not is_finite(y):
		return
	_water = y
	if is_instance_valid(_ferry):
		_ferry.position.y = y

# The physics path remains the original pier. This visual moves the boat
# along the open-water side and never changes walkable geometry.
func set_resident_ferry(ship_rank: int, remaining_ms: int) -> void:
	_resident_rank = clampi(ship_rank,0,10)
	_resident_clock = maxi(0,remaining_ms)
	if is_instance_valid(_ferry):
		var approach := 1.0 - smoothstep(0.0, 11000.0, float(_resident_clock))
		_ferry.position.z = FERRY_BERTH.y - (1.0 - approach) * 11.0
		_ferry.scale = Vector3(1.0, 1.0 + _resident_rank * 0.027, 1.0 + _resident_rank * 0.019)

func _replace(old: Node3D, title: String) -> Node3D:
	if is_instance_valid(old):
		remove_child(old)
		old.queue_free()
	var node := Node3D.new()
	node.name = title
	add_child(node)
	return node

func _ground(at: Vector2) -> Vector3:
	var h := float(height_at.call(at)) if height_at.is_valid() else Map.ground_y(at)
	return Vector3(at.x,h,at.y)

func _build_port() -> void:
	_port = _replace(_port,"PortDecor")
	_ferry = null
	if _port_level < 1:
		return
	var wood := _mat("#987552",0.86)
	var steel := _mat("#465d66",0.49,0.22)
	var brass := _mat("#bc9158",0.48,0.28)
	var cloth := _mat("#e6d3a6",0.87)
	var bright := _mat("#83c0b9",0.61)
	var hull := _mat("#327b82",0.52,0.12)
	for x: float in [3.41,4.43]:
		for z: float in [-3.23,-4.81,-6.44]:
			_cyl(_port,Vector3(x,0.668,z),0.103,0.113,0.065,steel)
			_cyl(_port,Vector3(x,0.701,z),0.082,0.098,0.028,brass if _port_level >= 5 else wood)
	if _port_level >= 2:
		var head := Vector3(3.330,1.255,-3.015)
		_beam(_port,head-Vector3.UP*1.259,head+Vector3.UP*0.145,0.071,wood)
		_box(_port,head+Vector3(-0.334,0.06,0.001),Vector3(0.707,0.312,0.081),wood)
		_box(_port,head+Vector3(-0.334,0.059,0.050),Vector3(0.671,0.274,0.021),steel)
		_text(_port,"ПРИЧАЛ",head+Vector3(-0.334,0.109,0.065),0.00162)
		_text(_port,"ПОРТ • %02d" % _port_level,head+Vector3(-0.334,-0.009,0.065),0.00102)
	if _port_level >= 1:
		_build_ferry(wood,steel,brass,cloth,bright,hull)
	if _port_level >= 4:
		_lamp(Vector3(3.410,0.716,-4.81),steel,brass)
	if _port_level >= 5:
		for z in [-5.03,-5.69,-6.37]:
			var ring := TorusMesh.new()
			ring.inner_radius = 0.041
			ring.outer_radius = 0.086
			ring.rings = 10
			ring.ring_segments = 8
			_mesh(_port,Vector3(3.326,-0.025,z),ring,steel).rotation.z = PI*0.50
	if _port_level >= 7:
		_lamp(Vector3(4.430,0.716,-6.44),steel,brass)
	if _port_level >= 9:
		_lamp(Vector3(4.430,0.716,-3.23),steel,brass)

func _build_ferry(wood: Material,steel: Material,brass: Material,cloth: Material,bright: Material,hull: Material) -> void:
	_ferry = Node3D.new()
	_ferry.name = "IslandShuttle"
	_port.add_child(_ferry)
	_ferry.position = Vector3(FERRY_BERTH.x,_water,FERRY_BERTH.y)
	var rim := PackedVector2Array([Vector2(-0.42,-1.25),Vector2(-0.68,-0.83),Vector2(-0.73,0.64),
		Vector2(-0.62,1.12),Vector2(-0.42,1.44),Vector2(0.42,1.44),Vector2(0.62,1.12),
		Vector2(0.73,0.64),Vector2(0.68,-0.83),Vector2(0.42,-1.25),Vector2(0,-1.53)])
	var boat := ArrayMesh.new()
	for layer in 4:
		var mesh := SurfaceTool.new()
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		mesh.set_material([steel,hull,cloth,wood][layer])
		for i in rim.size():
			var a := rim[i]
			var b := rim[(i+1)%rim.size()]
			if layer == 3:
				_tri(mesh,Vector3(0,0.357,0),Vector3(b.x,0.357,b.y),Vector3(a.x,0.357,a.y))
				continue
			var low: float = [-0.105,0.167,0.283][layer]
			var high: float = [0.167,0.283,0.357][layer]
			var inner: float = [0.68,0.93,1.0][layer]
			var outer: float = [0.93,1.0,1.0][layer]
			var aa := Vector3(a.x*inner,low,a.y*inner)
			var bb := Vector3(b.x*inner,low,b.y*inner)
			var au := Vector3(a.x*outer,high,a.y*outer)
			var bu := Vector3(b.x*outer,high,b.y*outer)
			_tri(mesh,aa,bu,bb)
			_tri(mesh,aa,au,bu)
		mesh.index()
		mesh.generate_normals()
		mesh.commit(boat)
	_mesh(_ferry,Vector3.ZERO,boat,null)
	for x: float in [-0.55,0.55]:
		for z in [-0.79,0.95]:
			_cyl(_ferry,Vector3(x,0.473,z),0.019,0.023,0.232,brass)
		_beam(_ferry,Vector3(x,0.589,-0.79),Vector3(x,0.589,0.95 if x < 0 else -0.31),0.027,steel)
	for z in [0.51,0.92]:
		_box(_ferry,Vector3(-0.28,0.483,z),Vector3(0.63,0.067,0.179),cloth)
		_beam(_ferry,Vector3(-0.53,0.355,z),Vector3(-0.53,0.478,z),0.042,steel)
	if _port_level >= 6:
		_box(_ferry,Vector3(0,0.612,-0.78),Vector3(0.812,0.501,0.617),hull)
		_box(_ferry,Vector3(0,0.862,-0.782),Vector3(0.937,0.071,0.705),cloth)
		for x in [-0.209,0.209]:
			_box(_ferry,Vector3(x,0.687,-0.464),Vector3(0.30,0.21,0.021),steel)
			_box(_ferry,Vector3(x,0.711,-0.450),Vector3(0.259,0.106,0.010),bright)
			_box(_ferry,Vector3(signf(x)*0.417,0.693,-0.78),Vector3(0.013,0.204,0.287),steel)
	if _port_level >= 7:
		_cyl(_ferry,Vector3(-0.339,1.038,-0.826),0.029,0.043,0.34,steel)
		_cyl(_ferry,Vector3(-0.339,1.223,-0.826),0.046,0.041,0.047,bright)
	if _port_level >= 8:
		for x in [-0.55,0.55]:
			_beam(_ferry,Vector3(x,0.357,1.08),Vector3(x,1.031,1.08),0.046,steel)
		_box(_ferry,Vector3(0,1.069,0.49),Vector3(1.19,0.058,1.34),brass if _port_level >= 9 else hull)
		for z in [0.04,0.36,0.69,1.02]:
			_box(_ferry,Vector3(0,1.104,z),Vector3(1.178,0.019,0.058),cloth)
	if _port_level >= 10:
		_cyl(_ferry,Vector3(0.35,1.289,-0.88),0.016,0.028,0.502,brass)
		_box(_ferry,Vector3(0.476,1.438,-0.882),Vector3(0.245,0.133,0.031),bright)
		_text(_ferry,"ОСТРОВ",Vector3(0,0.627,-0.441),0.00092)

func _build_beach() -> void:
	_beach = _replace(_beach,"BeachDecor")
	if _beach_level < 1:
		return
	var teal := _mat("#4d9d9a",0.74)
	var warm := _mat("#c37d5a",0.80)
	var pale := _mat("#eed9a3",0.91)
	var moss := _mat("#7e9e71",0.84)
	var timber := _mat("#866843",0.86)
	var rail := _mat("#a79874",0.78)
	for i in REST_SITES.size():
		var cutoff: int = [1,3,7][i]
		if _beach_level < cutoff:
			continue
		var group := Node3D.new()
		_beach.add_child(group)
		group.position = _ground(REST_SITES[i])
		group.rotation.y = 0.92-i*0.081
		var cloth := teal if i == 0 else (warm if i == 1 else moss)
		_lounger(group,Vector3(-0.31,0,0.34),timber,cloth)
		if _beach_level >= cutoff + 2:
			_lounger(group,Vector3(0.31,0,0.26),timber,cloth)
		if _beach_level >= [2,5,8][i]:
			_umbrella(group,Vector3(0,0,0.08),rail,cloth,pale)
		if _beach_level >= 6 and i < 2:
			_box(group,Vector3(0,0.305,-0.315),Vector3(0.361,0.056,0.309),timber)
			_cyl(group,Vector3(0,0.155,-0.315),0.031,0.044,0.32,rail)
			_cyl(group,Vector3(-0.047,0.364,-0.36),0.043,0.044,0.055,pale)
			_cyl(group,Vector3(0.053,0.357,-0.26),0.043,0.039,0.049,cloth)
	if _beach_level >= 4:
		var sign := _ground(Vector2(7.04,-1.07))
		_beam(_beach,sign,sign+Vector3.UP*1.06,0.072,timber)
		_box(_beach,sign+Vector3.UP*0.947,Vector3(0.75,0.27,0.063),teal)
		_text(_beach,"ПЛЯЖ • %02d" % _beach_level,sign+Vector3(0,0.950,0.039),0.00142)
	if _beach_level >= 9:
		var frame := _ground(Vector2(11.25,-3.08))
		for x in [-0.31,0.31]:
			_beam(_beach,frame+Vector3(x,0,0),frame+Vector3(x,1.094,0),0.053,timber)
		_beam(_beach,frame+Vector3(-0.349,1.079,0),frame+Vector3(0.349,1.079,0),0.043,rail)
		for i in 3:
			_box(_beach,frame+Vector3(-0.208+0.201*i,0.842,0.012),Vector3(0.169,0.395-i*0.03,0.028),[warm,pale,moss][i]).rotation.z = (i-1)*0.064
	if _beach_level >= 10:
		var crate := _ground(Vector2(9.70,-1.28))
		_box(_beach,crate+Vector3.UP*0.165,Vector3(0.56,0.33,0.38),teal)
		_box(_beach,crate+Vector3.UP*0.339,Vector3(0.583,0.063,0.404),pale)
		_box(_beach,crate+Vector3(0,0.256,0.201),Vector3(0.116,0.042,0.015),rail)

func _lounger(parent: Node3D,at: Vector3,wood: Material,cloth: Material) -> void:
	for x in [-0.136,0.136]:
		_beam(parent,at+Vector3(x,0.023,-0.251),at+Vector3(x,0.302,0.21),0.041,wood)
		_beam(parent,at+Vector3(x,0.021,0.258),at+Vector3(x,0.434,-0.255),0.039,wood)
		_beam(parent,at+Vector3(x,0.21,0.375),at+Vector3(x,0.245,-0.07),0.031,wood)
		_beam(parent,at+Vector3(x,0.245,-0.07),at+Vector3(x,0.45,-0.287),0.031,wood)
	_box(parent,at+Vector3(0,0.233,0.162),Vector3(0.249,0.026,0.477),cloth).rotation.x = 0.072
	_box(parent,at+Vector3(0,0.350,-0.181),Vector3(0.249,0.025,0.307),cloth).rotation.x = 0.774

func _umbrella(parent: Node3D,at: Vector3,steel: Material,paint: Material,pale: Material) -> void:
	_cyl(parent,at+Vector3.UP*0.045,0.108,0.127,0.094,steel)
	_cyl(parent,at+Vector3.UP*0.687,0.022,0.028,1.38,steel)
	var canopy := ArrayMesh.new()
	var tool := SurfaceTool.new()
	for tone in 2:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var fabric := (paint if tone == 0 else pale).duplicate() as StandardMaterial3D
		fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
		tool.set_material(fabric)
		tool.set_smooth_group(0)
		for panel in range(tone,8,2):
			for along in 5:
				var a := (panel + float(along)/5.0)*TAU/8.0
				var b := (panel + float(along+1)/5.0)*TAU/8.0
				for band in 4:
					var v := float(band)/4.0
					var w := float(band+1)/4.0
					var pa := _silk(a,v)
					var pb := _silk(b,v)
					var pc := _silk(a,w)
					var pd := _silk(b,w)
					_tri(tool,pa,pc,pd)
					if band > 0:
						_tri(tool,pa,pd,pb)
		tool.index()
		tool.generate_normals()
		tool.commit(canopy)
	_mesh(parent,at,canopy,null)
	_cyl(parent,at+Vector3.UP*1.422,0.031,0.039,0.068,steel)

func _silk(a: float,u: float) -> Vector3:
	var rad := 0.652*u*(1.0+0.049*cos(a*8.0)*u*u)
	return Vector3(cos(a)*rad,1.407-u*u*0.216+0.016*sin(a*8.0)*u*u,sin(a)*rad)

func _lamp(at: Vector3,steel: Material,brass: Material) -> void:
	_cyl(_port,at+Vector3.UP*0.326,0.035,0.047,0.696,steel)
	_cyl(_port,at+Vector3.UP*0.693,0.056,0.068,0.056,brass)
	_cyl(_port,at+Vector3.UP*0.758,0.046,0.058,0.089,_mat("#f1dc9f",0.42))
	_cyl(_port,at+Vector3.UP*0.825,0.029,0.072,0.049,steel)

func _mat(c: String,r: float,m := 0.0) -> StandardMaterial3D:
	var key := "%s,%.2f,%.2f" % [c,r,m]
	if not _materials.has(key):
		var finish := StandardMaterial3D.new()
		finish.albedo_color = Color(c)
		finish.roughness = r
		finish.metallic = m
		_materials[key] = finish
	return _materials[key] as StandardMaterial3D

func _tri(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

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
	_box(parent,a.lerp(b,0.5),Vector3(w,d.length(),w),material).quaternion = Quaternion(Vector3.UP,d.normalized())
