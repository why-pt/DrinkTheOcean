extends Node3D
## A small, real-time island. All transforms belong to the launcher, never to a save.
const OCEAN = preload("res://ocean.gdshader")
const TOURIST = preload("res://assets/01_Tourist.glb")
const FISHER = preload("res://assets/02_Fisher.glb")
const SIGN = preload("res://assets/cashier_canvas.png")
var water_material := ShaderMaterial.new()
var cam := Camera3D.new()
var ferry := Node3D.new()
var palms: Array[Node3D] = []
var buoys: Array[Node3D] = []
var sky_birds: Array[Node3D] = []
var cache := {}
var phase := 4.0
var reduced := false
var frame_left := .365

func _ready() -> void:
	var ambience := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var skymat := ProceduralSkyMaterial.new()
	skymat.sky_top_color=Color("#73b6c6"); skymat.sky_horizon_color=Color("#f8e6bd")
	skymat.ground_horizon_color=Color("#e4d7b6"); skymat.ground_bottom_color=Color("#8da89c")
	skymat.sun_angle_max=8.0
	sky.sky_material=skymat
	env.background_mode=Environment.BG_SKY
	env.sky=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#e2f1e7")
	env.ambient_light_energy=.75
	env.fog_enabled=true; env.fog_light_color=Color("#a8d1c9"); env.fog_density=.0095
	ambience.environment=env
	add_child(ambience)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-50,-37,0)
	sun.light_color=Color("#fff0d4"); sun.light_energy=1.04
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=36
	sun.shadow_bias=.06
	add_child(sun)
	# Tilted, warm key light and a cool back fill keep silhouettes readable.
	var fill:=DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-29,133,0)
	fill.light_color=Color("#b6e2eb"); fill.light_energy=.24
	add_child(fill)
	var sheet := PlaneMesh.new()
	sheet.size=Vector2(185,185); sheet.subdivide_width=50; sheet.subdivide_depth=50
	var sea:=MeshInstance3D.new()
	sea.name="MovingWater"
	sea.mesh=sheet; water_material.shader=OCEAN; sea.material_override=water_material
	sea.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	_sand(); _dock(); _stall(); _boat(); _landscape()
	_palm(Vector3(-2.10,.62,-.80),2.86,1.0,1.33)
	_palm(Vector3(-2.78,.47,-.02),2.20,-.77,2.50)
	_palm(Vector3(1.47,.60,-1.62),2.73,.65,4.22)
	_palm(Vector3(.85,.62,-2.14),2.18,-.71,2.61)
	var tourist:Node3D=TOURIST.instantiate()
	tourist.name="ОригинальныйТурист"; tourist.position=Vector3(.34,.65,.90); tourist.scale=Vector3.ONE*.52; tourist.rotation.y=-.67; add_child(tourist)
	var fisher:Node3D=FISHER.instantiate()
	fisher.name="ОригинальныйРыбак"; fisher.position=Vector3(1.97,.70,2.28); fisher.scale=Vector3.ONE*.49; fisher.rotation.y=.88; add_child(fisher)
	cam.name="HarborCamera"; cam.projection=Camera3D.PROJECTION_ORTHOGONAL; cam.size=8.5; cam.current=true
	cam.far=180; add_child(cam); get_viewport().size_changed.connect(_compose); _animate()

func _material(code: String) -> Material:
	if cache.has(code): return cache[code]
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color(code); m.roughness=.88
	cache[code]=m
	return m

func _object(parent: Node3D, at: Vector3, mesh: Mesh, m: Material) -> MeshInstance3D:
	var o:=MeshInstance3D.new()
	o.mesh=mesh; o.position=at; o.material_override=m; parent.add_child(o)
	return o

func _box(p:Node3D,at:Vector3,s:Vector3,c:String) -> MeshInstance3D:
	var m:=BoxMesh.new(); m.size=s
	return _object(p,at,m,_material(c))

func _round(p:Node3D,at:Vector3,r1:float,r2:float,h:float,c:String,segments:int=12) -> MeshInstance3D:
	var m:=CylinderMesh.new()
	m.bottom_radius=r1; m.top_radius=r2; m.height=h; m.radial_segments=segments; m.rings=1
	return _object(p,at,m,_material(c))

func _beam(p:Node3D,a:Vector3,b:Vector3,r1:float,r2:float,c:String) -> MeshInstance3D:
	var dir:=b-a
	var o:=_round(p,(a+b)*.5,r1,r2,dir.length(),c)
	o.quaternion=Quaternion(Vector3.UP,dir.normalized())
	return o

func _pebble(p:Node3D,at:Vector3,s:Vector3,c:String) -> MeshInstance3D:
	var m:=SphereMesh.new()
	m.radius=1.; m.height=2.; m.radial_segments=12; m.rings=5
	var o:=_object(p,at,m,_material(c)); o.scale=s
	return o

func _tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,paint:Color) -> void:
	var normal:Vector3=(c-a).cross(b-a).normalized()
	for pos:Vector3 in [a,b,c]:
		st.set_color(paint); st.set_normal(normal); st.add_vertex(pos)

func _colored(p:Node3D,st:SurfaceTool,title:String) -> MeshInstance3D:
	var m:=StandardMaterial3D.new()
	m.vertex_color_use_as_albedo=true; m.vertex_color_is_srgb=true; m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.roughness=.92
	var o:=_object(p,Vector3.ZERO,st.commit(),m); o.name=title
	return o

func _sand_point(a:float,r:float,h:float) -> Vector3:
	var curve:=1.+.055*sin(3.*a+.3)+.038*sin(5.*a-.9)+.023*sin(8.*a)
	return Vector3(4.65*r*curve*cos(a),h,3.55*r*curve*sin(a))

func _sand() -> void:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings:=[Vector2(0,.64),Vector2(.44,.64),Vector2(.60,.59),Vector2(.74,.44),Vector2(.91,.18),Vector2(1.01,-.02),Vector2(1.04,-.20)]
	var fills:=["#efca89","#edc485","#edbf7f","#f3d09a","#e8c89f","#b8b2a1"]
	for i in rings.size()-1:
		for j in 83:
			var a:=TAU*j/83.;var b:=TAU*(j+1)/83.
			var lo:Vector2=rings[i]; var hi:Vector2=rings[i+1]
			var p:=_sand_point(a,lo.x,lo.y); var q:=_sand_point(b,lo.x,lo.y)
			var r:=_sand_point(a,hi.x,hi.y); var t:=_sand_point(b,hi.x,hi.y)
			var tint:=Color(fills[i]).lerp(Color("#ffedc5"),.037*(1.+sin(j*.8+i*2.7)))
			_tri(st,p,r,t,tint)
			if i>0:_tri(st,p,t,q,tint)
	_colored(self,st,"Sandbank")

func _dock() -> void:
	var p:=Node3D.new(); p.name="Quayside"; add_child(p); p.position=Vector3(1.84,0,.95)
	for i in 16:
		_box(p,Vector3(0,.64,i*.215),Vector3(1.10,.102,.204),["#ad7953","#bc8d61","#ad805b"][i%3])
	for k in 4:
		for d:float in [-.53,.53]:
			var z:=.16+k*.93
			_round(p,Vector3(d,.37,z),.075,.061,1.10,"#805b43",10)
			_round(p,Vector3(d,.875,z),.065,.064,.056,"#e8c98d",10)
			if k<3 and d>0:
				_beam(p,Vector3(d,.84,z),Vector3(d,.73,z+.465),.017,.017,"#d7b586")
				_beam(p,Vector3(d,.73,z+.465),Vector3(d,.84,z+.93),.017,.017,"#d7b586")
	for side:float in [-.43,.43]:
		_box(p,Vector3(side,.51,1.62),Vector3(.11,.15,3.50),"#785744")

func _stall() -> void:
	var p:=Node3D.new();p.name="CashierCabana";p.position=Vector3(-.69,.64,-.16);add_child(p);p.rotation.y=.12
	var timber:="#996b4d";var cream:="#f9dda7";var teal:="#388681"
	_box(p,Vector3(0,.051,0),Vector3(2.04,.102,1.18),"#af7a51")
	_box(p,Vector3(0,.49,0),Vector3(1.82,.81,.94),teal)
	for i in 9:
		_box(p,Vector3(-.82+i*.205,.49,.48),Vector3(.188,.74,.050),["#408d84","#519a8b"][i%2])
	for x:float in [-.92,.92]:
		for z:float in [-.43,.43]:
			_box(p,Vector3(x,.96,z),Vector3(.085,1.88,.085),timber)
	_box(p,Vector3(0,.92,.06),Vector3(2.04,.10,1.12),"#ecc795")
	for i in 9:
		var col:=cream if i%2==0 else "#d87050"
		var x:float=(i-4)*.242
		var b:=_box(p,Vector3(x,1.87,.01),Vector3(.242,.07,1.48),col);b.rotation.x=.12
		var fr:=_box(p,Vector3(x,1.70,.734),Vector3(.242,.14,.05),col); fr.rotation.x=.07
	var mat:=StandardMaterial3D.new()
	mat.albedo_texture=SIGN;mat.roughness=.94;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var plate:=QuadMesh.new();plate.size=Vector2(1.53,.39)
	_box(p,Vector3(0,1.5,.454),Vector3(1.60,.45,.055),"#9c724d")
	_object(p,Vector3(0,1.50,.485),plate,mat)
	for i in 3:
		_round(p,Vector3(-.64+.13*i,1.035,.25),.049,.057,.12,cream)
	_round(p,Vector3(.59,1.055,-.01),.124,.124,.18,"#b7d5c7")
	_round(p,Vector3(.59,1.152,-.01),.127,.106,.019,"#d3b98e")
	_box(p,Vector3(-1.22,.16,.36),Vector3(.40,.32,.42),"#b48a5d")

func _boat() -> void:
	ferry.name="WaterTaxi"; add_child(ferry)
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ends:=[Vector2(-1.17,.10),Vector2(-.92,.34),Vector2(.52,.38),Vector2(.94,.27),Vector2(1.22,.025)]
	for i in ends.size()-1:
		var a:Vector2=ends[i];var b:Vector2=ends[i+1]
		for side:float in [-1,1]:
			var lo1:=Vector3(a.x,.015,a.y*.69*side);var lo2:=Vector3(b.x,.015,b.y*.69*side)
			var hi1:=Vector3(a.x,.31,a.y*side);var hi2:=Vector3(b.x,.31,b.y*side)
			var mid1:=lo1.lerp(hi1,.7);var mid2:=lo2.lerp(hi2,.7)
			_tri(st,lo1,mid2,lo2,Color("#326e73"));_tri(st,lo1,mid1,mid2,Color("#326e73"))
			_tri(st,mid1,hi2,mid2,Color("#f6d5a5"));_tri(st,mid1,hi1,hi2,Color("#f6d5a5"))
		var p:=Vector3(a.x,.31,-a.y);var q:=Vector3(a.x,.31,a.y)
		var r:=Vector3(b.x,.31,-b.y);var t:=Vector3(b.x,.31,b.y)
		_tri(st,p,r,t,Color("#bf9264"));_tri(st,p,t,q,Color("#bf9264"))
	for k in [0,ends.size()-1]:
		var e:Vector2=ends[k]
		var aa:=Vector3(e.x,.015,-.69*e.y);var bb:=Vector3(e.x,.015,.69*e.y)
		var cc:=Vector3(e.x,.31,e.y);var dd:=Vector3(e.x,.31,-e.y)
		_tri(st,aa,bb,cc,Color("#326e73"));_tri(st,aa,cc,dd,Color("#326e73"))
	_colored(ferry,st,"PaintedHull")
	_box(ferry,Vector3(-.27,.49,0),Vector3(.80,.34,.61),"#f6dfb9")
	_box(ferry,Vector3(-.27,.73,0),Vector3(.72,.19,.53),"#426976")
	for z:float in [-.278,.278]:
		for x:float in [-.56,-.27,.04]:
			_box(ferry,Vector3(x,.73,z),Vector3(.033,.20,.034),"#f2d5a8")
	_box(ferry,Vector3(-.27,.85,0),Vector3(.96,.075,.68),"#cb7053")
	_beam(ferry,Vector3(.49,.31,0),Vector3(.49,1.08,0),.021,.015,"#865c40")
	_box(ferry,Vector3(.36,1.015,0),Vector3(.27,.12,.019),"#dc6c4a")

func _palm(at:Vector3,h:float,sign_:float,seed_:float) -> void:
	var root:=Node3D.new();root.name="FanPalm";root.position=at;add_child(root)
	var last:=Vector3.ZERO
	for i in 7:
		var f:float=(i+1)/7.0
		var tip:=Vector3(.26*sign_*f*f,h*f,.11*sin(f*PI)*sign_)
		_beam(root,last,tip,lerpf(.126,.071,(i)/7.0),lerpf(.123,.067,f),["#b38557","#a87951","#b78c5d"][i%3])
		last=tip
	var crown:=Node3D.new();crown.position=last;root.add_child(crown);palms.append(crown)
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 10:
		var ang:=j*TAU/10.+seed_;var dir:=Vector3(cos(ang),0,sin(ang));var cross:=Vector3(-dir.z,0,dir.x)
		var length_:=h*(.41+.082*sin(j*3.1+seed_));var width:=.22+.042*sin(j*2.1)
		var left:Vector3;var center:Vector3;var right:Vector3
		var c:=Color("#4f925f").lerp(Color("#9fb461"),.28+.26*sin(float(j)*1.8))
		for k in 9:
			var t:=k/8.0;var span:=sin(t*PI)*width*(.83 if k%2 else 1.)
			var m:=dir*length_*t+Vector3.UP*(.40*sin(PI*t)-.30*t*t+.06*t)
			var a:=m+cross*span-Vector3.UP*span*.32;var b:=m-cross*span-Vector3.UP*span*.4
			if k>0:
				_tri(st,left,a,m,c);_tri(st,left,m,center,c)
				_tri(st,center,m,b,c.darkened(.13));_tri(st,center,b,right,c.darkened(.13))
			left=a;center=m;right=b
	_colored(crown,st,"PalmFronds")
	for j in 3:_pebble(root,last+Vector3(.1*cos(j*2.),-.11,.1*sin(j*2.)),Vector3(.115,.145,.12),"#806b43")

func _landscape() -> void:
	for i in 12:
		var a:=2.7+i*.22;var rad:=.76+.05*sin(i*1.77)
		var spot:=_sand_point(a,rad,.29)
		var k:=.26+.10*sin(i*.88)
		_pebble(self,spot,Vector3(k*1.4,k*.70,k),["#9a967d","#a7a38c","#a5977e"][i%3]).rotation.y=i*.91
	var canopy:=_round(self,Vector3(-1.91,1.53,1.22),.64,.065,.30,"#e18a65",10)
	_beam(self,Vector3(-1.91,.54,1.22),Vector3(-1.91,1.55,1.22),.034,.029,"#9f7857")
	canopy.rotation.y=.36
	for p:Vector2 in [Vector2(-.38,1.90),Vector2(-2.71,1.15),Vector2(-2.31,1.72)]:
		var l:=_box(self,Vector3(p.x,.60,p.y),Vector3(.24,.067,.65),"#e8c99a");l.rotation.y=-.25
	for i in 3:
		var b:=Node3D.new();b.position=Vector3(3.9+i*.72,.0,1.75+i*.22);add_child(b);buoys.append(b)
		_round(b,Vector3(0,.14,0),.07,.046,.30,"#cb7153")
		_round(b,Vector3(0,.11,0),.066,.060,.045,"#f7e0b1")
	for i in 3:
		var bird:=Node3D.new();add_child(bird);sky_birds.append(bird)
		for s:float in [-1,1]:
			_beam(bird,Vector3.ZERO,Vector3(.16*s,.055,0),.030,.018,"#f6e5c4")
			_beam(bird,Vector3(.16*s,.055,0),Vector3(.31*s,.022,.035),.02,.002,"#f6e5c4")

func _compose() -> void:
	if not cam.is_inside_tree():return
	var size_:=get_viewport().get_visible_rect().size
	if size_.y<1:return
	var ratio:=size_.x/size_.y
	cam.size=clampf(8.7*1.63/ratio,8.2,12.0)
	var dir:=Vector3(.47+sin(phase*.075)*.034,.61,.90).normalized()
	var right:=Vector3(dir.z,0,-dir.x).normalized()
	var focus:=Vector3(.14,.86,.27)-right*(cam.size*ratio*frame_left*.5)
	cam.position=focus+dir*16.
	cam.look_at(focus)

func _animate() -> void:
	water_material.set_shader_parameter("phase",phase)
	# Elliptical run outside the sandbar, with the bow tangent to the route.
	var a:=phase*.107+.62
	ferry.position=Vector3(5.88*cos(a),.011+.027*sin(phase*1.22),5.65*sin(a))
	ferry.rotation=Vector3(.023*sin(phase),atan2(-5.65*cos(a),-5.88*sin(a)),.019*cos(phase*1.14))
	for i in palms.size(): palms[i].rotation.z=.024*sin(phase*1.16+i*.9)
	for i in buoys.size():
		buoys[i].position.y=.033*sin(phase*1.32+i)
		buoys[i].rotation.z=.047*sin(phase*.77+i)
	for i in sky_birds.size():
		var b:=phase*.16+i*.48
		sky_birds[i].position=Vector3(-2.8+1.35*cos(b),3.7+.23*i+.09*sin(b*3.),-2.0+.72*sin(b)+.34*i)
		sky_birds[i].rotation.y=-b+.32
	_compose()

func _process(delta:float) -> void:
	if reduced:return
	phase+=minf(delta,.1)
	_animate()
