extends Node3D
## Static mainland rest stop. The structure, slats, paving, planter and lights
## are one mesh/surface. Two physical printed faces and a low-cost flag are
## separate; no light node, navigation process or per-frame CPU rebuilding.
const Layout = preload("res://gameplay/village_stop_layout.gd")
const Joinery = preload("res://gameplay/harbor_joinery.gd")
const Printed = preload("res://gameplay/boardwalk_print/printed_sign.gd")
const TITLE_TEXTURE = preload("res://gameplay/boardwalk_print/village_stop_title.png")
const NOTICE_TEXTURE = preload("res://gameplay/boardwalk_print/village_stop_board.png")
const ROOT_NAME := &"VillageShadedStop"
const TEAK := Color("#966c48")
const TEAK_DARK := Color("#684c3d")
const SAGE := Color("#487674")
const CREAM := Color("#f0d7a2")
const METAL := Color("#4b5960")
const LIGHT := Color("#ffe4a0")
const RUST := Color("#bf664d")
var _height: Callable
var _surface: SurfaceTool

static func populate(parent: Node3D, ground: Callable) -> Node3D:
	var same := parent.get_node_or_null(NodePath(ROOT_NAME)) as Node3D
	if same:
		return same
	var stop: Node3D = load("res://gameplay/village_stop.gd").new()
	stop.name = ROOT_NAME
	stop._height = ground
	stop.position = Vector3(Layout.AT.x, float(ground.call(Layout.AT)), Layout.AT.y)
	stop.rotation.y = Layout.YAW
	parent.add_child(stop)
	return stop

func _ready() -> void:
	_surface = SurfaceTool.new()
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.roughness = 0.85
	_surface.set_material(finish)
	_paving()
	_structure()
	_bench()
	_board_and_names()
	_lantern()
	_planter()
	_flag()
	_surface.index()
	var art := MeshInstance3D.new()
	art.name = "StopBatchedGeometry"
	art.mesh = _surface.commit()
	add_child(art)
	_surface = null

func _ground(offset: Vector2) -> float:
	return float(_height.call(Layout.to_island(offset))) - position.y

func _paving() -> void:
	for row in 4:
		for col in 8:
			var x := -1.30 + float(col)*0.37 + .06*float(row%2)
			var z := -.69 + .40 * float(row)
			var tone := Color("#b09b7d").lerp(Color("#d1bea0"), .50+.37*sin(col*3.1+row*2.7))
			var origin := Vector3(x,_ground(Vector2(x,z))+.012,z)
			_paver(origin,Vector3(.34,.067,.37),tone)
	# A short tread touches the shoulder without repainting the public street.
	for i in 4:
		var z := 0.94 + i*.27
		var x := 0.043*sin(i*1.9)
		var origin := Vector3(x,_ground(Vector2(x,z))+.006,z)
		_paver(origin,Vector3(.54 - i*.037,.045,.244),Color("#c4af8d").darkened(i*.032))

func _paver(origin: Vector3,size: Vector3,tone: Color) -> void:
	# Single bevel ring, no triangles under the dirt. Cheaper than forty
	# individual closed boxes, and the corner wear still reads from eye height.
	var h := size * .5
	var corners := [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]
	var lower: Array[Vector3] = []
	var rim: Array[Vector3] = []
	var top: Array[Vector3] = []
	for v: Vector2 in corners:
		lower.append(origin+Vector3(v.x*h.x,-h.y,v.y*h.z))
		rim.append(origin+Vector3(v.x*h.x,h.y-.015,v.y*h.z))
		top.append(origin+Vector3(v.x*(h.x-.018),h.y,v.y*(h.z-.018)))
	for i in 4:
		var j := (i+1)%4
		var axis := corners[j]-corners[i] as Vector2
		var normal := Vector3(axis.y,0,-axis.x).normalized()
		_quad(lower[i],lower[j],rim[j],rim[i],normal,tone.darkened(.13))
		_quad(rim[i],rim[j],top[j],top[i],normal+Vector3.UP,tone.darkened(.035))
	_quad(top[0],top[1],top[2],top[3],Vector3.UP,tone)

func _structure() -> void:
	for i in Layout.POSTS.size():
		var p := Layout.POSTS[i]
		var y0 := _ground(p)
		var cap := 2.27 if p.y < 0 else 2.095
		_box(Vector3(p.x,(cap+y0)*.5,p.y),Vector3(.124,cap-y0,.123),TEAK,0.015)
		_box(Vector3(p.x,y0+.084,p.y),Vector3(.155,.168,.153),TEAK_DARK,0.014)
		for height in [y0+.08,cap-.12]:
			_box(Vector3(p.x,height,p.y),Vector3(.163,.035,.157),METAL,0.009)
		var side := signf(p.x)
		_beam(Vector3(p.x,cap-.36,p.y),Vector3(p.x-side*.33,cap-.015,p.y),.071,TEAK_DARK)
	for path: float in [-.67,.70]:
		var y := 2.28 if path < 0 else 2.10
		_box(Vector3(0,y,path),Vector3(2.77,.112,.13),TEAK,0.015)
	for x in [-1.23,-.81,-.40,0,.40,.81,1.23]:
		_beam(Vector3(x,2.29,-.83),Vector3(x,2.104,.89),.061,TEAK_DARK)
	# Painted roof is opaque and two-sided through its thickness: real sun shade.
	for i in 12:
		var x := -1.42 + i*.257
		var col := SAGE.lightened(.025*sin(i*1.76)) if i % 4 != 0 else CREAM.darkened(.05)
		var a := Vector3(x-.129,2.324,-.888)
		var b := Vector3(x+.129,2.324,-.888)
		var c := Vector3(x+.129,2.131,.912)
		var d := Vector3(x-.129,2.131,.912)
		_quad(a,b,c,d,Vector3.UP,col)
		var t := Vector3.DOWN*.026
		_quad(a+t,d+t,c+t,b+t,Vector3.DOWN,col.darkened(.24))
		_quad(d,c,c+t,d+t,Vector3.BACK,col.darkened(.13))
		_quad(a,a+t,b+t,b,Vector3.FORWARD,col.darkened(.13))
		if i<11:
			_beam(b,d+(b-a),.020,col.darkened(.22))
	_box(Vector3(0,2.111,.927),Vector3(3.12,.069,.061),TEAK_DARK,0.009)
	# Low screen breaks the wind; daylight still reads through the slats.
	for j in 5:
		var y := .70 + .235 * j
		_box(Vector3(0,y,-.663),Vector3(2.26,.144,.049),TEAK.darkened(.077*j/4.0),0.009)

func _bench() -> void:
	var p := Layout.BENCH
	for sx: float in [-.69, .69]:
		var z := p.y+.12
		var y := _ground(Vector2(sx,z))
		_box(Vector3(sx,y+.217,z),Vector3(.092,.42,.367),TEAK_DARK,0.014)
		_box(Vector3(sx,y+.67,z-.173),Vector3(.069,.52,.064),METAL,0.008)
	for i in 4:
		_box(Vector3(0,.485 + .003*cos(i*1.7),p.y-.138+.134*i),Vector3(1.78,.057,.128),
			TEAK.lightened(.056*i),.011)
	for i in 2:
		_box(Vector3(0,.643+.122*i,p.y-.162),Vector3(1.77,.096,.073),TEAK.lightened(.04),.011)
	for x: float in [-.86,.86]:
		_box(Vector3(x,.66,p.y+.043),Vector3(.046,.060,.371),METAL,0.009)

func _board_and_names() -> void:
	var p := Layout.BOARD
	for x: float in [-.295,.295]:
		_box(Vector3(p.x+x,.86,p.y),Vector3(.058,1.64,.073),TEAK_DARK,0.008)
	_box(Vector3(p.x,1.35,p.y),Vector3(.81,.645,.077),TEAK,0.019)
	_paint("FerryNotice", "РАСПИСАНИЕ ПАРОМА\nК причалу • по тропе\nВремя уточняйте в порту",
		Vector3(p.x,1.35,p.y+.043),Vector2(.75,.575),NOTICE_TEXTURE)
	_box(Vector3(-.14,1.969,.789),Vector3(1.55,.265,.083),TEAK_DARK,0.022)
	_paint("VillageName","ЖИЛОЙ КВАРТАЛ",
		Vector3(-.14,1.969,.834),Vector2(1.43,.206),TITLE_TEXTURE)
	for x in [-.72,.44]:
		for y in [1.866,2.077]:
			_cyl(Vector3(x,y,.828),.016,.016,.014,METAL,Vector3.BACK)

func _paint(id: String, words: String, at: Vector3, size: Vector2, artwork: Texture2D) -> void:
	var ink := Printed.new()
	ink.name = id
	ink.text = words
	ink.position = at
	ink.modulate = Color("#fff1cd")
	ink.painted_face_art = artwork
	ink.painted_face_size = size
	ink.visibility_range_end = 48.0
	add_child(ink)
	# A fixed face does not need the shared ticker that refreshes market quotes.
	ink.set_process(false)

func _lantern() -> void:
	var p := Layout.LAMP
	var base := _ground(p)
	_cyl(Vector3(p.x,base+.051,p.y),.084,.109,.102,TEAK_DARK)
	_cyl(Vector3(p.x,base+1.255,p.y),.034,.061,2.51,METAL)
	_cyl(Vector3(p.x,base+.21,p.y),.066,.066,.24,TEAK_DARK)
	_beam(Vector3(p.x,2.46,p.y),Vector3(p.x-.061,2.54,p.y+.37),.061,METAL)
	var q := Vector3(p.x-.061,2.40,p.y+.37)
	_cyl(q,.055,.088,.128,LIGHT)
	_cyl(q+Vector3.UP*.103,.039,.125,.095,METAL)
	_cyl(q-Vector3.UP*.071,.084,.071,.024,TEAK_DARK)
	for i in 4:
		var a := TAU*float(i)/4 + PI*.25
		var v := Vector3(cos(a),0,sin(a))
		_beam(q+v*.083-Vector3.UP*.063, q+v*.059+Vector3.UP*.059, .012,METAL)

func _planter() -> void:
	var p := Layout.PLANT
	var base := _ground(p)
	var stem := Vector3(p.x,base+.285,p.y)
	_cyl(stem-Vector3.UP*.141,.163,.117,.282,RUST)
	_cyl(stem-Vector3.UP*.022,.173,.173,.065,RUST.lightened(.10))
	_cyl(stem,.152,.152,.013,TEAK_DARK)
	for i in 9:
		var angle := TAU * float(i)/9 + .20
		var d := Vector3(cos(angle),0,sin(angle))
		var v := Vector3(-d.z,0,d.x)
		var tip := stem + d * (.17 + .031*(i%3)) + Vector3.UP*(.33 + .051*cos(i*2.42))
		_beam(stem,tip-Vector3.UP*.035,.010,Color("#61744d"))
		var left := stem.lerp(tip,.64) - v*.048
		var right := stem.lerp(tip,.64) + v*.048
		var mid := stem.lerp(tip,.58) + d*.045
		var green := Color("#5e8864").lerp(Color("#afad64"),float(i%3)*.33)
		_triangle(stem+Vector3.UP*.064,left,mid,d,green.darkened(.13),true)
		_triangle(stem+Vector3.UP*.064,mid,right,d,green,true)
		_triangle(mid,left,tip,d,green,true)
		_triangle(mid,tip,right,d,green.lightened(.11),true)
		if i%3==0:
			_cyl(tip,.025,.018,.024,CREAM)

func _flag() -> void:
	var start := Vector3(-1.36,1.88,.838)
	_beam(start-Vector3.UP*.07,start+Vector3.UP*.135,.031,TEAK_DARK)
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:
		for corner: Vector2 in [Vector2(0,0),Vector2(1,1),Vector2(1,0),Vector2(0,0),Vector2(0,1),Vector2(1,1)]:
			var u := (float(i)+corner.x)/10.0
			cloth.set_uv(Vector2(u,corner.y))
			cloth.set_normal(Vector3.BACK)
			cloth.add_vertex(start+Vector3(-.41*u,-corner.y*(.18-u*.11)-.062*u,0))
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode cull_disabled;
void vertex() { VERTEX.z += UV.x * 0.034 * sin(TIME * 2.0 + UV.x * 6.0); }
void fragment() {
	vec3 base = vec3(.54,.18,.12);
	vec3 stripe = vec3(.93,.68,.39);
	ALBEDO = mix(base,stripe,smoothstep(.15,.16,UV.y)*(1.0-smoothstep(.27,.29,UV.y)));
	ROUGHNESS = .92;
}"""
	var material := ShaderMaterial.new()
	material.shader = shader
	var art := MeshInstance3D.new()
	art.name = "WindPennant"
	art.mesh = cloth.commit()
	art.material_override = material
	art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(art)

func _box(p: Vector3,size: Vector3,color: Color,bevel := .008,basis := Basis.IDENTITY) -> void:
	_append(Joinery.make(size,bevel),p,basis,color)

func _beam(a: Vector3,b: Vector3,width: float,color: Color) -> void:
	var diff := b-a
	if diff.length_squared() > .0000001:
		_box(a.lerp(b,.5),Vector3(width,diff.length(),width),color,.005,Basis(Quaternion(Vector3.UP,diff.normalized())))

func _cyl(at: Vector3,top: float,bottom: float,height: float,color: Color,axis := Vector3.UP) -> void:
	var form := CylinderMesh.new()
	form.top_radius = top
	form.bottom_radius = bottom
	form.height = height
	form.radial_segments = 8
	form.rings = 0
	_append(form,at,Basis(Quaternion(Vector3.UP,axis)),color)

func _append(mesh: Mesh,p: Vector3,basis: Basis,color: Color) -> void:
	var surface := mesh.surface_get_arrays(0)
	var xyz: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = surface[Mesh.ARRAY_NORMAL]
	var indices = surface[Mesh.ARRAY_INDEX]
	for vertex in (indices if indices != null and not indices.is_empty() else range(xyz.size())):
		_surface.set_normal((basis * normals[vertex]).normalized())
		_surface.set_color(color)
		_surface.add_vertex(p+basis*xyz[vertex])

func _triangle(a: Vector3,b: Vector3,c: Vector3,ref_normal: Vector3,tone: Color,two_sides := false) -> void:
	var n := (c-a).cross(b-a).normalized()
	var flip := n.dot(ref_normal) < 0
	n = -n if flip else n
	for p: Vector3 in [a,c,b] if flip else [a,b,c]:
		_surface.set_color(tone)
		_surface.set_normal(n)
		_surface.add_vertex(p)
	if two_sides:
		_triangle(a,c,b,-ref_normal,tone.darkened(.11))

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,n: Vector3,tone: Color) -> void:
	_triangle(a,b,c,n,tone)
	_triangle(a,c,d,n,tone)
