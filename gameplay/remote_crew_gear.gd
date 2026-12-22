extends Node3D
## Low-poly partner view. Immutable cached meshes; no viewmodel, collider, or inventory.
const Joints = preload("res://gameplay/harbor_joinery.gd")
const CompassProp=preload("res://gameplay/pocket_compass_prop.gd")
const COMPASS_KEY := 100
var _compass_prop:Node3D
const DARK := Color("#40535a")
const WOOD := Color("#8d5433")
const IVORY := Color("#f4dbae")
const STEEL := Color("#a7c0bf")
const TEAL := Color("#4b8789")
const SUN := Color("#eca450")
const WATER := Color("#5dc5c3")
static var _cache: Dictionary = {}
var _body := MeshInstance3D.new()
var _fill := MeshInstance3D.new()
var _key := -1
var _tier := 0
var _kit := 0
var _grip := Vector3.ZERO
var _support := Vector3.ZERO

func _ready() -> void:
	add_child(_body)
	add_child(_fill)
	_body.name = "ToolMesh"
	_fill.name = "WaterMark"
	_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func grip() -> Vector3:
	return _grip

func support() -> Vector3:
	return _support

func two_hands() -> bool:
	return _key != COMPASS_KEY and _kit in [0,2,3] and (_tier != 1 or _kit != 0)

func is_compass() -> bool:
	return _key == COMPASS_KEY

func select_compass() -> bool:
	if is_compass(): return false
	_key=COMPASS_KEY
	_grip=Vector3(-.052,-.014,.028)
	_support=Vector3.ZERO
	if not is_instance_valid(_compass_prop):
		_compass_prop=CompassProp.new()
		_compass_prop.name="RemotePocketCompass"
		add_child(_compass_prop)
	_compass_prop.show()
	_body.hide()
	_fill.hide()
	return true

func select(tier: int, kit: int, amount: int, capacity: int) -> bool:
	if is_instance_valid(_compass_prop): _compass_prop.hide()
	_body.show()
	_tier = clampi(tier,0,9)
	_kit = clampi(kit,0,3)
	var key := _tier if _kit == 0 else 10 + _kit
	var ratio := clampf(float(amount)/maxf(1.0,capacity),0.0,1.0)
	var changed := key != _key
	if changed:
		_key = key
		if not _cache.has(key):
			_cache[key] = _make(key)
		var data: Dictionary = _cache[key]
		_grip = data.grip
		_support = data.support
		_body.mesh = data.body
		_fill.mesh = data.fill
	var data: Dictionary = _cache[key]
	_fill.visible = amount > 0
	if amount > 0:
		var floor: Vector3 = data.floor
		var rise: Vector3 = data.rise
		_fill.position = floor
		_fill.scale = Vector3.ONE
		if key in [0,1,11]:
			_fill.position.y += rise.y * ratio
		else:
			_fill.scale.y = maxf(.012,ratio)
			_fill.position.y += rise.y * ratio*.5
	return changed

static func _tint() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = .70
	return m

static func _start() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(_tint())
	return st

static func _make(key: int) -> Dictionary:
	var a := _start()
	var w := _start()
	var grip_point := Vector3.ZERO
	var support_point := Vector3.ZERO
	var floor := Vector3.ZERO
	var rise := Vector3.ZERO
	if key == 0:
		_open(a,[[.008,-.064],[.045,-.061],[.078,-.044],[.101,-.010],[.102,.028],[.087,.058]],WOOD)
		_open(a,[[.087,.058],[.080,.067],[.061,.066]],IVORY)
		_open(a,[[.061,.066],[.053,.040],[.007,.016]],Color("#b28f67"))
		_open(w,[[.055,0],[0,0]],WATER)
		grip_point=Vector3(.069,-.043,.010)
		support_point=Vector3(-.065,-.047,.015)
		floor=Vector3(0,.028,0)
		rise.y=.028
	elif key == 1:
		_open(a,[[0,-.091],[.088,-.091],[.123,.091]],STEEL)
		_open(a,[[.123,.091],[.123,.098],[.112,.101],[.108,.091]],IVORY.darkened(.11))
		_open(a,[[.108,.091],[.085,-.073],[0,-.075]],DARK)
		var prev := Vector3(.122,.080,0)
		for i in range(1,13):
			var t := PI*i/12.0
			var p := Vector3(cos(t)*.122,.080+sin(t)*.112,-.040*sin(t))
			_rod(a,prev,p,.005,DARK)
			prev=p
		_rod(a,Vector3(-.043,.188,-.040),Vector3(.043,.188,-.040),.013,WOOD)
		_open(w,[[.084,0],[0,0]],WATER)
		grip_point=Vector3(0,.188,-.040)
		floor=Vector3(0,-.053,0)
		rise.y=.137
	elif key == 11:
		_open(a,[[0,-.045],[.07,-.044],[.088,.020],[.089,.042]],STEEL)
		_open(a,[[.089,.042],[.083,.044],[.080,.035],[.04,-.029],[0,-.032]],DARK)
		_rod(a,Vector3(.067,.029,0),Vector3(.201,.072,.020),.014,STEEL)
		_rod(a,Vector3(.171,.060,.019),Vector3(.252,.083,.024),.023,DARK)
		_open(w,[[.071,0],[0,0]],WATER)
		grip_point=Vector3(.215,.073,.023)
		floor=Vector3(0,-.012,0)
		rise.y=.045
	elif key == 12:
		_box(a,Vector3(.043,-.021,.001),Vector3(.193,.143,.151),TEAL)
		_box(a,Vector3(.058,.093,0),Vector3(.11,.026,.057),DARK)
		_rod(a,Vector3(.010,.057,0),Vector3(.010,.092,0),.010,DARK)
		_rod(a,Vector3(.107,.057,0),Vector3(.107,.092,0),.010,DARK)
		var start := Vector3(-.062,.037,-.080)
		for i in 28:
			var t := TAU*1.61*float(i+1)/28.0
			var z := .082-t*.001
			var r := .066-.037*float(i)/28.0
			var p := Vector3(-.067+cos(t)*r,.014+sin(t)*r,-z)
			_rod(a,start,p,.010,SUN)
			start=p
		grip_point=Vector3(.065,.092,.008)
		support_point=Vector3(-.052,-.014,.028)
		_box(a,Vector3(.113,-.009,-.075),Vector3(.020,.091,.014),DARK)
		_box(w,Vector3.ZERO,Vector3(.012,.083,.004),WATER)
		floor=Vector3(.113,-.048,-.084)
		rise.y=.083
	else:
		var bladder := key == 13
		var width := .224 if key==2 else (.255 if key==3 or bladder else .25+.009*(key-4))
		var tall := .241 if key==2 else (.272 if key==3 or bladder else .25+.009*(key-4))
		var deep := .153 if key==2 else .175
		var tint := TEAL if key in [2,3,13] else TEAL.lerp(SUN,float(key-4)*.13)
		var front := -deep*.5
		_box(a,Vector3(0,0,0),Vector3(width,tall,deep),tint)
		_box(a,Vector3(0,-tall*.38,0),Vector3(width*.98,.025,deep*1.04),DARK)
		_box(a,Vector3(0,tall*.50,0),Vector3(width*.61,.025,.060),DARK)
		_rod(a,Vector3(-width*.22,tall*.45,0),Vector3(-width*.22,tall*.67,0),.012,DARK)
		_rod(a,Vector3(width*.22,tall*.45,0),Vector3(width*.22,tall*.67,0),.012,DARK)
		_rod(a,Vector3(-width*.22,tall*.67,0),Vector3(width*.22,tall*.67,0),.013, DARK)
		_rod(a,Vector3(width*.39,tall*.45,0),Vector3(width*.39,tall*.55,0),.026,STEEL)
		grip_point=Vector3(width*.06,tall*.67,0)
		support_point=Vector3(-width*.48,tall*.14,.021)
		_box(a,Vector3(width*.28,.004,front-.005),Vector3(.029,tall*.68,.013),DARK)
		_box(w,Vector3.ZERO,Vector3(.019,tall*.60,.005),WATER)
		floor=Vector3(width*.28,-tall*.30,front-.015)
		rise.y=tall*.6
	a.index()
	w.index()
	return {"body":a.commit(),"fill":w.commit(),"grip":grip_point,"support":support_point,"floor":floor,"rise":rise}

static func _append(out: SurfaceTool,m: Mesh,origin: Vector3,basis: Basis,c: Color) -> void:
	var a := m.surface_get_arrays(0)
	var xyz: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normal: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var indices = a[Mesh.ARRAY_INDEX]
	for i in (indices if indices != null and not indices.is_empty() else range(xyz.size())):
		out.set_color(c)
		out.set_normal((basis*normal[i]).normalized())
		out.add_vertex(origin+basis*xyz[i])

static func _box(out: SurfaceTool, at: Vector3,size: Vector3,c: Color) -> void:
	_append(out,Joints.make(size,.014),at,Basis.IDENTITY,c)

static func _rod(out: SurfaceTool,a: Vector3,b: Vector3,r: float,c: Color) -> void:
	var m := CylinderMesh.new()
	m.height=a.distance_to(b)
	m.top_radius=r
	m.bottom_radius=r
	m.radial_segments=7
	m.rings=0
	_append(out,m,a.lerp(b,.5),Basis(Quaternion(Vector3.UP,(b-a).normalized())),c)

static func _triangle(out: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,tone: Color) -> void:
	var n := (c-a).cross(b-a).normalized()
	if n.is_zero_approx():
		return
	for p: Vector3 in [a,b,c]:
		out.set_normal(n)
		out.set_color(tone)
		out.add_vertex(p)

static func _open(out: SurfaceTool, rows: Array,tone: Color) -> void:
	for i in rows.size()-1:
		for j in 18:
			var phi := TAU*j/18.0
			var ph2 := TAU*(j+1)/18.0
			var a := Vector3(cos(phi)*rows[i][0],rows[i][1],sin(phi)*rows[i][0])
			var b := Vector3(cos(ph2)*rows[i][0],rows[i][1],sin(ph2)*rows[i][0])
			var c := Vector3(cos(ph2)*rows[i+1][0],rows[i+1][1],sin(ph2)*rows[i+1][0])
			var d := Vector3(cos(phi)*rows[i+1][0],rows[i+1][1],sin(phi)*rows[i+1][0])
			_triangle(out,a,b,c,tone)
			_triangle(out,a,c,d,tone)
