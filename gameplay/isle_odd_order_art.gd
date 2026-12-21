extends Node3D
## Visuals for the two odd jobs. Server persists progress and owns the clock.
const Rules = preload("res://economy/odd_orders.gd")
const Map = preload("res://gameplay/open_map.gd")
const ROOT_NAME := &"IsleOddOrderArt"
const TEA_OFFSET := Vector2(-0.74,0.27)
const FISH_OFFSET := Vector2(0.73,0.25)

var _bulk := -1
var _done := false
var _seconds := -2
var _gauges: Array[MeshInstance3D] = []
var _bulk_readouts: Array[Label3D] = []
var _fish_readouts: Array[Label3D] = []
var _cache: Dictionary = {}
var _height_at: Callable

static func populate(parent: Node3D, ground: Callable) -> Node3D:
	var reused := parent.get_node_or_null(NodePath(ROOT_NAME)) as Node3D
	if reused:
		return reused
	var art := (load("res://gameplay/isle_odd_order_art.gd") as GDScript).new() as Node3D
	art.name = ROOT_NAME
	art._height_at = ground
	parent.add_child(art)
	art._build_kettle()
	art._build_fish()
	art.set_state(0,false,0)
	return art

func set_state(bulk_ml: int, express_done: bool, remaining_ms: int) -> void:
	var bulk := clampi(bulk_ml,0,Rules.BULK_TARGET_ML)
	var time := ceili(float(maxi(remaining_ms,0))/1000.0)
	if bulk != _bulk:
		_bulk = bulk
		var progress := float(bulk)/float(Rules.BULK_TARGET_ML)
		for bar in _gauges:
			bar.scale.y = maxf(progress,0.001)
			bar.position.y = float(bar.get_meta("base_y"))+0.548*progress*0.5
			bar.visible = progress > 0
		for label in _bulk_readouts:
			label.text = ("%s / 12 л" % _liters(_bulk)) if bulk < Rules.BULK_TARGET_ML else "ЧАЙ ГОТОВ"
			label.modulate = Color("#ffedc1") if bulk < Rules.BULK_TARGET_ML else Color("#a3e6ba")
	if _done != express_done or time != _seconds:
		_done = express_done
		_seconds = time
		for label in _fish_readouts:
			label.text = "ДОСТАВЛЕНО" if express_done else ("K · %d:%02d" % [time/60,time%60] if time>0 else "K · ДОСТАВКА 3 Л")
			label.modulate = Color("#ace3b3") if express_done else (Color("#ffd097") if time > 0 and time <= 15 else Color("#fff1d2"))

func _liters(ml: int) -> String:
	if ml % 1000 == 0:
		return str(ml/1000)
	var suffix := ("%03d" % (ml%1000)).rstrip("0")
	return "%d,%s" % [ml/1000,suffix]

func _site(title: String, at: Vector2, facing: Vector2) -> Node3D:
	var site := Node3D.new()
	site.name = title
	var y := float(_height_at.call(at)) if _height_at.is_valid() else Map.ground_y(at)
	site.position = Vector3(at.x,y,at.y)
	site.rotation.y = atan2(facing.x,facing.y)
	add_child(site)
	return site

func _build_kettle() -> void:
	var kettle := _site("GiantTeaKettle",Rules.BOARD_AT+TEA_OFFSET,Vector2(1.0,-0.75))
	var red := _mat("#ae583e",0.47,0.20)
	var rust := _mat("#824d3c",0.49,0.30)
	var cream := _mat("#e6cca1",0.49,0.15)
	var steel := _mat("#355760",0.46,0.31)
	var brass := _mat("#b89057",0.46,0.31)
	var oak := _mat("#826646",0.87)
	var stone := _mat("#aaa089",0.91)
	for x in [-0.38,0.38]:
		_box(kettle,Vector3(x,0.108,0),Vector3(0.262,0.233,0.64),stone)
	_box(kettle,Vector3(0,0.260,0),Vector3(0.951,0.106,0.70),oak)
	_profile(kettle, PackedVector2Array([Vector2(0.001,0.30),Vector2(.318,.30),Vector2(.412,.386),
		Vector2(.475,.55),Vector2(.481,.678),Vector2(.430,.811),Vector2(.311,.92), Vector2(.275,.954)]),red)
	_profile(kettle,PackedVector2Array([Vector2(.273,.945),Vector2(.300,.950),Vector2(.298,.987),Vector2(.268,1.016),
		Vector2(.201,1.061),Vector2(.001,1.085)]),cream)
	_cyl(kettle,Vector3(0,1.091,0),0.076,0.119,0.082,steel)
	_cyl(kettle,Vector3(0,1.129,0),0.087,0.077,0.025,brass)
	for y in [0.399,0.79]:
		var radius := 0.427 if y < 0.5 else 0.448
		_profile(kettle,PackedVector2Array([Vector2(radius-.014,y-.014),Vector2(radius+.004,y-.006),
			Vector2(radius+.006,y+.009),Vector2(radius-.015,y+.015)]),rust)
	var grip := PackedVector3Array()
	var sleeve := PackedVector3Array()
	for i in 25:
		var theta := float(i)*PI/24.0
		var at := Vector3(cos(theta)*0.419,0.820+0.422*sin(theta),-0.123-0.145*sin(theta))
		grip.append(at)
		if i >= 8 and i <= 16:
			sleeve.append(at)
	_tube(kettle,grip,0.023,steel)
	_tube(kettle,sleeve,0.042,oak)
	for x in [-0.426,0.426]:
		_box(kettle,Vector3(x,0.821,-0.125),Vector3(0.111,0.104,0.092),brass)
	var spout := PackedVector3Array([Vector3(-.386,.547,-.018),Vector3(-.490,.573,-.036),
		Vector3(-.590,.656,-.042),Vector3(-.658,.769,-.047),Vector3(-.718,.853,-.051),
		Vector3(-.802,.884,-.053)])
	_tube(kettle,spout,0.076,red,0.66)
	var tip := _cyl(kettle,spout[5],0.067,0.066,0.050,cream)
	tip.quaternion = Quaternion(Vector3.UP,(spout[5]-spout[4]).normalized())
	var dark_hole := _cyl(kettle,spout[5]+(spout[5]-spout[4]).normalized()*0.027,0.048,0.048,0.011,steel)
	dark_hole.quaternion = tip.quaternion
	# Sight glass is recessed in a heavy faceplate; progress advances in world scale.
	for side in [0,1]:
		var face := Node3D.new()
		kettle.add_child(face)
		face.rotation.y = PI*side
		_box(face,Vector3(0.055,0.594,0.471),Vector3(0.144,0.584,0.080),brass)
		_box(face,Vector3(0.055,0.598,0.516),Vector3(0.108,0.554,0.020),steel)
		var bar := _box(face,Vector3(0.037,0.324,0.530),Vector3(0.050,0.548,0.012),_mat("#65bfb2",0.40,0.14))
		bar.set_meta("base_y",0.324)
		_gauges.append(bar)
		for i in 7:
			_box(face,Vector3(0.084,0.324+i*0.090,0.530),Vector3(0.026 if i%2==0 else .015,0.009,0.014),cream)
		_board(face,Vector3(0,0.172,0.363),Vector2(0.848,0.255),steel,oak,"J · ЧАЙ ИЗ ОКЕАНА",_bulk_readouts)

func _build_fish() -> void:
	var cask := _site("FishlessSoupCask", Rules.DELIVERY_AT+FISH_OFFSET,Vector2(-1.0,-0.65))
	var oak := _mat("#aa8055",0.87)
	var dark := _mat("#6f5440",0.83)
	var iron := _mat("#41585b",0.50,0.32)
	var teal := _mat("#458386",0.63)
	var pale := _mat("#ead6a9",0.75)
	for x in [-0.31,0.31]:
		_box(cask,Vector3(x,0.171,0),Vector3(0.155,0.336,0.90),dark)
	var body := Node3D.new()
	cask.add_child(body)
	body.position.y = 0.59
	body.rotation.x = PI * 0.5
	_profile(body,PackedVector2Array([Vector2(.001,-.518),Vector2(.349,-.518),Vector2(.386,-.441),
		Vector2(.435,-.211),Vector2(.447,0),Vector2(.435,.211),Vector2(.386,.441),
		Vector2(.349,.518),Vector2(.001,.518)]),oak)
	for y in [-0.35,0.35]:
		_profile(body,PackedVector2Array([Vector2(.411,y-.040),Vector2(.422,y-.032),Vector2(.422,y+.032),Vector2(.412,y+.040)]),iron)
	for i in 14:
		var a := float(i)*TAU/14.0
		var grain := PackedVector3Array()
		for y: float in [-0.487,-0.337,-0.202,0,0.202,0.337,0.487]:
			var r := 0.449 - 0.078*pow(absf(y)/0.49,1.8)
			grain.append(Vector3(cos(a)*r,y,sin(a)*r))
		_tube(body,grain,0.0040,dark)
	var face := Node3D.new()
	cask.add_child(face)
	face.position = Vector3(0,0.637,0.527)
	# Fish head is a painted relief, deliberately no real fish in the water crate.
	var oval := BoxMesh.new()
	oval.size = Vector3(0.408,0.175,0.043)
	_box(face,Vector3(-0.014,0,0.017),oval.size,teal)
	var cheek := _cyl(face,Vector3(0.18,0,0.025),0.086,0.041,0.043,teal)
	cheek.rotation.x = PI*0.5
	var eye := _cyl(face,Vector3(0.164,0.036,0.053),0.030,0.030,0.013,pale)
	eye.rotation.x = PI*0.5
	var pupil := _cyl(face,Vector3(0.169,0.035,0.062),0.013,0.013,0.010,iron)
	pupil.rotation.x = PI*0.5
	_beam(face,Vector3(-0.18,0.001,0.031),Vector3(-0.268,0.082,0.035),0.057,teal)
	_beam(face,Vector3(-0.18,0.001,0.031),Vector3(-0.270,-0.078,0.035),0.057,teal)
	_beam(cask,Vector3(-0.447,0,-0.442),Vector3(-0.447,1.346,-0.442),0.073,dark)
	_beam(cask,Vector3(0.447,0,-0.442),Vector3(0.447,1.346,-0.442),0.073,dark)
	_board(cask,Vector3(0,1.263,-0.414),Vector2(1.046,0.337),teal,dark,"УХА БЕЗ РЫБЫ",_fish_readouts)

func _board(parent: Node3D,at: Vector3,dims: Vector2,front: Material,edge: Material,words: String,labels: Array[Label3D]) -> void:
	_box(parent,at,Vector3(dims.x,dims.y,0.064),edge)
	_box(parent,at+Vector3(0,0,0.042),Vector3(dims.x-0.036,dims.y-0.027,0.026),front)
	_label(parent,words,at+Vector3(0,dims.y*0.228,0.058),0.00146 if dims.y < 0.3 else 0.00193)
	labels.append(_label(parent,"",at+Vector3(0,-dims.y*0.207,0.057),0.00137 if dims.y < 0.3 else 0.00174))

func _label(parent: Node3D,words: String,at: Vector3,pixels: float) -> Label3D:
	var label := preload("res://gameplay/boardwalk_print/printed_sign.gd").new()
	label.text = words
	label.font_size = 48
	label.pixel_size = pixels
	label.outline_size = 0
	label.modulate = Color("#fff2d5")
	label.position = at
	parent.add_child(label)
	return label

func _mat(c: String,r: float,m := 0.0) -> StandardMaterial3D:
	var key := "%s,%.2f,%.2f" % [c,r,m]
	if not _cache.has(key):
		var finish := StandardMaterial3D.new()
		finish.albedo_color = Color(c)
		finish.roughness = r
		finish.metallic = m
		_cache[key] = finish
	return _cache[key] as StandardMaterial3D

func _profile(parent: Node3D, section: PackedVector2Array, mat: Material) -> void:
	const STEPS := 32
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for j in range(section.size()-1):
		for i in STEPS:
			var a := TAU*float(i)/STEPS
			var b := TAU*float((i+1)%STEPS)/STEPS
			var low := section[j]
			var high := section[j+1]
			_quad(st,Vector3(cos(a)*low.x,low.y,sin(a)*low.x),
				Vector3(cos(b)*low.x,low.y,sin(b)*low.x),Vector3(cos(b)*high.x,high.y,sin(b)*high.x),
				Vector3(cos(a)*high.x,high.y,sin(a)*high.x))
	st.index()
	st.generate_normals()
	_mesh(parent, Vector3.ZERO,st.commit(),mat)

func _tube(parent: Node3D, points: PackedVector3Array, radius: float, mat: Material, taper := 1.0) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var rings: Array[PackedVector3Array] = []
	for i in points.size():
		var tangent := (points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]).normalized()
		var u := tangent.cross(Vector3.UP if absf(tangent.y) < 0.92 else Vector3.FORWARD).normalized()
		if not rings.is_empty():
			var old: Vector3 = (rings.back()[0]-points[i-1]).normalized()
			var projection: Vector3 = old-tangent*old.dot(tangent)
			if projection.length_squared() > 0.0001:
				u = projection.normalized()
		var v := tangent.cross(u)
		var ring := PackedVector3Array()
		var r := radius*lerpf(1.0,taper,float(i)/float(points.size()-1))
		for j in 10:
			var a := TAU * float(j)/10.0
			ring.append(points[i]+r*(u*cos(a)+v*sin(a)))
		rings.append(ring)
	for i in range(rings.size()-1):
		for j in 10:
			var k := (j+1)%10
			_quad(st,rings[i][j],rings[i+1][j],rings[i+1][k],rings[i][k])
	st.index()
	st.generate_normals()
	_mesh(parent,Vector3.ZERO,st.commit(),mat)

func _quad(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3) -> void:
	for v in [a,b,c,a,c,d]:
		st.add_vertex(v)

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

func _cyl(parent: Node3D,at: Vector3,a: float,b: float,h: float,material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = a
	mesh.bottom_radius = b
	mesh.height = h
	mesh.radial_segments = 24
	mesh.rings = 0
	return _mesh(parent,at,mesh,material)

func _beam(parent: Node3D,a: Vector3,b: Vector3,w: float,material: Material) -> void:
	var d := b-a
	if d.length_squared() > 0.000001:
		_box(parent,a.lerp(b,0.5),Vector3(w,d.length(),w),material).quaternion = Quaternion(Vector3.UP,d.normalized())
