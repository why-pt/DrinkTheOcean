extends Node3D
## Decorative harbor and beach stages. No collision, navigation or schedule changes.
const Map = preload("res://gameplay/open_map.gd")
const FerryArt = preload("res://gameplay/island_ferry_art.gd")
const FerryCycle = preload("res://economy/isle_ferry_cycle.gd")
const Walkers = preload("res://gameplay/isle_resident_walkers.gd")
const REST_SITES: Array[Vector2] = [Vector2(7.21,-2.62),Vector2(9.29,-2.52),Vector2(11.13,-1.92)]
var height_at: Callable
var _port_level := -1
var _beach_level := -1
var _port: Node3D
var _beach: Node3D
var _ferry: Node3D
var _water := Map.TIDE_FULL
var _resident_rank := 0
var _ferry_phase := FerryCycle.IDLE
var _ferry_left := 0.0
var _ferry_total := 1.0
var _gangway: MeshInstance3D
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
		_update_ferry_pose(0.0)

# The physics path remains the original pier. This visual moves the boat
# along the open-water side and never changes walkable geometry.
func set_resident_ferry(ship_rank: int, _remaining_ms: int) -> void:
	_resident_rank = clampi(ship_rank,0,10)
	if is_instance_valid(_ferry):
		_ferry.set_rank(_resident_rank)

func ferry_art() -> Node3D:
	return _ferry

func set_ferry_cycle(state: Dictionary) -> void:
	_ferry_phase = int(state.get("phase", FerryCycle.IDLE))
	_ferry_left = float(state.get("left_ms", 0))
	_ferry_total = maxf(1.0, float(state.get("total_ms", 0)))
	_update_ferry_pose(0.0)

func _process(delta: float) -> void:
	if is_instance_valid(_ferry) and is_visible_in_tree():
		_update_ferry_pose(delta)

func _update_ferry_pose(delta: float) -> void:
	if not is_instance_valid(_ferry):
		return
	_ferry_left = maxf(0.0, _ferry_left - 1000.0 * delta)
	var berth: Vector2 = _ferry.berth_for_water(_water)
	var t := smoothstep(0.0, 1.0, 1.0 - _ferry_left / _ferry_total)
	var distance := 16.0
	var attached := _ferry_phase == FerryCycle.AT_BERTH or _ferry_phase == FerryCycle.UNLOADING
	match _ferry_phase:
		FerryCycle.APPROACH: distance = lerpf(16.0, 0.0, t)
		FerryCycle.AT_BERTH, FerryCycle.UNLOADING: distance = 0.0
		FerryCycle.RETURN: distance = lerpf(0.0, 16.0, t)
	_ferry.visible = _ferry_phase not in [FerryCycle.IDLE, FerryCycle.TURNAROUND]
	_ferry.position = Vector3(berth.x - distance * 0.10 - smoothstep(0.22,0.61,absf(_water + 0.245)) * 0.42, _water, berth.y - distance)
	if is_instance_valid(_gangway):
		var pier := Walkers.ARRIVAL
		var point := Vector3(pier.x, Map.foot_y(pier), pier.y)
		var deck: Vector3 = _ferry.position + _ferry.boarding_local()
		var bridge := point - deck
		_gangway.visible = attached
		if _gangway.visible:
			# The gangway hinges at the same two walking anchors when the hull
			# shifts along the shore. Align its top face in full 3D, not XY only.
			var axis := bridge.normalized()
			var cross_axis := axis.cross(Vector3.UP).normalized()
			var up := cross_axis.cross(axis).normalized()
			_gangway.transform = Transform3D(Basis(bridge, up, cross_axis),
				(point + deck) * 0.5 - up * 0.0225)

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
	_gangway = null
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
			if x < 4.0 and z < -6.0:
				continue # TradeIsland._build_pier leaves this pile out for the gangway.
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

func _build_ferry(wood: Material, _steel: Material, _brass: Material, _cloth: Material, _bright: Material, _hull: Material) -> void:
	_ferry = FerryArt.new()
	_ferry.name = "IslandShuttle"
	_port.add_child(_ferry)
	_ferry.set_rank(_resident_rank)
	var deck := BoxMesh.new()
	deck.size = Vector3(1.0, 0.045, 0.76)
	_gangway = _mesh(_port, Vector3.ZERO, deck, wood)
	_gangway.name = "PassengerGangway"
	_update_ferry_pose(0.0)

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
