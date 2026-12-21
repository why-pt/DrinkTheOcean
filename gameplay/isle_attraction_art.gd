extends Node3D
## Cosmetic landmark models only. Purchases, progression and terrain live elsewhere.
const Map = preload("res://gameplay/open_map.gd")
const Rules = preload("res://economy/isle_attractions.gd")
const ROOT_NAME := &"IsleAttractionArt"
const STATUE_AT := Rules.STATUE_AT
const TOWER_AT := Rules.TOWER_AT
const FOUNTAIN_AT := Rules.FOUNTAIN_AT

var _height_at: Callable
var _ranks := Vector3i(-1,-1,-1)
var _statue: Node3D
var _tower: Node3D
var _fountain: Node3D
var _drops: MultiMeshInstance3D
var _time := 0.0
var _jets := 0
var _water_span := 0.0
var _water_y := 0.0
var _cache: Dictionary = {}

static func populate(parent: Node3D, ground: Callable) -> Node3D:
	var reused := parent.get_node_or_null(NodePath(ROOT_NAME)) as Node3D
	if reused:
		return reused
	var art := (load("res://gameplay/isle_attraction_art.gd") as GDScript).new() as Node3D
	art.name = ROOT_NAME
	art._height_at = ground
	parent.add_child(art)
	art.set_levels({})
	return art

func set_levels(state: Dictionary) -> void:
	var clean := Rules.normalize(state)
	var next := Vector3i(clean.statue,clean.tower,clean.fountain)
	var old := _ranks
	_ranks = next
	if next.x != old.x:
		_statue = _site(_statue,"BottleHeroStatue",STATUE_AT,Vector2(0.61,-0.83),next.x)
		if _statue:
			_build_statue(next.x)
	if next.y != old.y:
		_tower = _site(_tower,"SmallEiffelTower",TOWER_AT,Vector2(0.0,-1.0),next.y)
		if _tower:
			_build_tower(next.y)
	if next.z != old.z:
		_drops = null
		_fountain = _site(_fountain,"FountainCourt",FOUNTAIN_AT,Vector2(-1.0,0.42),next.z)
		if _fountain:
			_build_fountain(next.z)
		set_process(is_instance_valid(_drops))

func _site(old: Node3D,title: String,at: Vector2,facing: Vector2,rank: int) -> Node3D:
	if is_instance_valid(old):
		remove_child(old)
		old.queue_free()
	if rank == 0:
		return null
	var visual := Node3D.new()
	visual.name = title
	visual.position = _ground(at)
	visual.rotation.y = atan2(facing.x,facing.y)
	add_child(visual)
	return visual

func _ground(at: Vector2) -> Vector3:
	var h := float(_height_at.call(at)) if _height_at.is_valid() else Map.ground_y(at)
	return Vector3(at.x,h,at.y)

func _build_statue(rank: int) -> void:
	var stone := _mat("#aa9d87",0.86)
	var chalk := _mat("#d1bc98",0.79)
	var bronze := _mat("#9f754c",0.58,0.31)
	var patina := _mat("#795b47",0.55,0.30)
	var seam := _mat("#b78b59",0.47,0.34)
	var bottle := _mat("#4e9a98",0.55,0.14)
	var w := .679+rank*.026
	var base_y := .22 + rank*.012
	# Individually bottom-fitted plinth legs let the pedestal sit level across the hillside.
	for x in [-1,1]:
		for z in [-1,1]:
			var q := Vector3(x*w*.35,0,z*w*.35)
			var global_at := _statue.position+_statue.basis*q
			var grade := _ground(Vector2(global_at.x,global_at.z)).y-_statue.position.y
			var bottom := grade-.075
			var top := base_y+.083
			_box(_statue,Vector3(q.x,(bottom+top)*.50,q.z),Vector3(w*.39,maxf(.080,top-bottom),w*.39),stone)
	_frustum(_statue,Vector3(0,base_y*.53,0),w*.49,w*.54,base_y+.172,chalk,8)
	_frustum(_statue,Vector3(0,base_y+.075,0),w*.57,w*.61,.092,stone,8)
	var hero := Node3D.new()
	_statue.add_child(hero)
	hero.position.y = base_y+.113
	hero.scale *= .76+rank*.035
	for side in [-1,1]:
		var x := float(side)*.133
		var knee := Vector3(x*1.04,.265,.022 if side<0 else -.029)
		var shoe := Vector3(x*1.19,.069,.077 if side<0 else .015)
		_limb(hero,Vector3(x*.66,.504,.0),knee,.081,.090,bronze)
		_limb(hero,knee,shoe,.077,.081,patina)
		_ellipsoid(hero,shoe-Vector3.UP*.021,Vector3(.228,.107,.260),bronze)
	_ellipsoid(hero,Vector3(0,.622,-.006),Vector3(.363,.426,.249),bronze)
	_ellipsoid(hero,Vector3(0,.797,-.025),Vector3(.414,.230,.264),bronze)
	_frustum(hero,Vector3(0,.894,0),.074,.095,.123,patina)
	_ellipsoid(hero,Vector3(0,.985,.025),Vector3(.205,.256,.212),bronze)
	_ellipsoid(hero,Vector3(0,1.108,.006),Vector3(.259,.083,.234),patina)
	_ellipsoid(hero,Vector3(0,1.02,.131),Vector3(.070,.072,.054),seam)
	for x in [-0.047,0.047]:
		_ellipsoid(hero,Vector3(x,1.043,.118),Vector3(.026,.023,.011),patina)
	_limb(hero,Vector3(-.175,.829,.004),Vector3(-.280,.641,.034),.062,.084,bronze)
	_limb(hero,Vector3(-.280,.641,.034),Vector3(-.203,.557,.122),.066,.061,bronze)
	_ellipsoid(hero,Vector3(-.204,.556,.128),Vector3(.116,.113,.108),seam)
	_limb(hero,Vector3(.174,.835,-.026),Vector3(.284,1.022,.0),.064,.082,bronze)
	_limb(hero,Vector3(.284,1.022,.0),Vector3(.348,1.204,.028),.064,.062,bronze)
	_ellipsoid(hero,Vector3(.351,1.209,.035),Vector3(.135,.119,.113),seam)
	var raised := Node3D.new()
	hero.add_child(raised)
	raised.position = Vector3(.377,1.183,.043)
	raised.rotation.z = -.37
	_profile(raised,PackedVector2Array([Vector2(.001,-.059),Vector2(.087,-.059),Vector2(.104,-.010),Vector2(.093,.217),
		Vector2(.068,.255),Vector2(.045,.274),Vector2(.045,.348)]),bottle)
	_frustum(raised,Vector3.UP*.353,.057,.058,.056,seam)
	if rank >= 3:
		_frustum(raised,Vector3.UP*.120,.096,.101,.072,chalk)
	if rank >= 5:
		for x in [-.116,.116]:
			_beam(hero,Vector3(x,.506,.102),Vector3(x*.75,.867,.127),.041,patina)
		_box(hero,Vector3(0,.557,.130),Vector3(.383,.067,.028),seam)
	if rank >= 7:
		var medal := _frustum(hero,Vector3(0,.748,.149),.062,.060,.019,seam)
		medal.rotation.x = PI * .5
	if rank >= 9:
		for x in [-1,1]:
			var q := Vector3(float(x)*.40,base_y+.143,.285)
			_frustum(_statue,q,.078,.099,.082,bronze)
			_ellipsoid(_statue,q+Vector3.UP*.050,Vector3(.105,.092,.103),bottle)
	if rank >= 10:
		var ribbon := _box(hero,Vector3(-.15,.751,-.114),Vector3(.327,.250,.034),patina)
		ribbon.rotation.z = -.51
	_plaque(_statue,Vector3(0,base_y+.030,w*.581),"ПЕРВЫЙ ГЛОТОК",rank,w*.94)

func _build_tower(rank: int) -> void:
	var stone := _mat("#a5a292",0.86)
	var steel := _mat("#4d666b",0.56,0.31)
	var brass := _mat("#a17b51",0.58,0.20)
	var seam := _mat("#71847f",0.66,0.22)
	var total := 3.04 + rank*.164
	var radii := PackedFloat32Array([1.025,.825,.535,.351,.231,.106])
	var elevations := PackedFloat32Array([0.0,.186,.384,.591,.819,1.0])
	var corners := [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]
	var lattice: Array[PackedVector3Array] = []
	for row in radii.size():
		var ring := PackedVector3Array()
		for q: Vector2 in corners:
			var r := radii[row]
			var p := Vector3(q.x*r,total*elevations[row]+.133,q.y*r)
			if row == 0:
				var pos := _tower.position + _tower.basis*p
				var delta := _ground(Vector2(pos.x,pos.z)).y-_tower.position.y
				p.y += delta
				_box(_tower,p-Vector3.UP*.066,Vector3(.357,.212,.357),stone)
				_box(_tower,p+Vector3.UP*.033,Vector3(.307,.065,.307),brass)
			ring.append(p)
		lattice.append(ring)
	var trunks: Array[Transform3D] = []
	var braces: Array[Transform3D] = []
	for row in range(lattice.size()-1):
		for i in 4:
			var j := (i+1)%4
			var lower := lattice[row]
			var upper := lattice[row+1]
			var width := lerpf(.112,.051,float(row)/4.0)
			trunks.append(_rod_xform(lower[i],upper[i],width))
			# The bottom remains visibly arched/open; lattice becomes denser upwards.
			if row > 0:
				braces.append(_rod_xform(lower[i],upper[j],width*.52))
				if rank >= 3 or row > 2:
					braces.append(_rod_xform(lower[j],upper[i],width*.52))
				if rank >= 6:
					braces.append(_rod_xform(lower[i].lerp(upper[i],.5),lower[j].lerp(upper[j],.5),width*.54))
			else:
				var arch := (lower[i]+lower[j]+upper[i]+upper[j])*.25
				arch.y = total*.168+.125
				braces.append(_rod_xform(lower[i]+Vector3.UP*.26,arch,.061))
				braces.append(_rod_xform(arch,lower[j]+Vector3.UP*.26,.061))
			braces.append(_rod_xform(upper[i],upper[j],width*.69))
		if row == 1 or (row == 2 and rank >= 4) or (row == 4 and rank >= 7):
			var span := radii[row+1]*2+.23
			var y := elevations[row+1]*total+.143
			_box(_tower,Vector3(0,y,0),Vector3(span,.086,span),steel)
			_box(_tower,Vector3(0,y+.045,0),Vector3(span+.042,.048,span+.042),brass)
			if rank >= 5:
				for x in [-1,1]:
					for z in [-1,1]:
						var p := Vector3(float(x)*span*.458,y+.06,float(z)*span*.458)
						braces.append(_rod_xform(p,p+Vector3.UP*.128,.029))
	_batch(_tower,trunks,steel)
	_batch(_tower,braces,seam)
	_frustum(_tower,Vector3.UP*(total+.196),.067,.083,.167,steel)
	if rank >= 8:
		_frustum(_tower,Vector3.UP*(total+.382),.019,.026,.267,brass)
	if rank >= 10:
		_ellipsoid(_tower,Vector3.UP*(total+.459),Vector3(.109,.106,.106),_mat("#85cbbe",.39,.12))
	_plaque(_tower,Vector3(.56,.467,.99),"МИНИ-ЭЙФЕЛЬ",rank,.718)

func _build_fountain(rank: int) -> void:
	var stone := _mat("#afa69b",0.86)
	var lime := _mat("#d9c6a9",0.74)
	var jade := _mat("#488c8b",0.52,0.13)
	var deep := _mat("#397a83",0.37,0.10)
	var brass := _mat("#b8955d",0.49,0.30)
	var r := .629 + rank*.031
	_profile(_fountain,PackedVector2Array([Vector2(.001,.013),Vector2(r*.81,.013),Vector2(r*.86,.067),
		Vector2(r*.92,.129),Vector2(r,.319),Vector2(r*.991,.360),Vector2(r*.911,.367),
		Vector2(r*.899,.321),Vector2(r*.816,.192),Vector2(.001,.192)]),stone)
	_profile(_fountain,PackedVector2Array([Vector2(r*.975,.312),Vector2(r*1.022,.348),Vector2(r*1.018,.392),
		Vector2(r*.975,.412),Vector2(r*.908,.395),Vector2(r*.897,.360)]),lime)
	_frustum(_fountain,Vector3.UP*.295,r*.882,r*.882,.033,deep,48)
	_frustum(_fountain,Vector3.UP*.377,.177,.239,.181,lime)
	var stem_y := .493+rank*.011
	_frustum(_fountain,Vector3.UP*stem_y,.081,.099,.272,jade)
	var nozzle_y := stem_y+.142
	if rank >= 4:
		_profile(_fountain,PackedVector2Array([Vector2(.001,nozzle_y-.091),Vector2(.139,nozzle_y-.091),
			Vector2(.236,nozzle_y-.022),Vector2(.250,nozzle_y+.039),Vector2(.230,nozzle_y+.050),
			Vector2(.199,nozzle_y+.013),Vector2(.001,nozzle_y+.013)]),lime)
		_frustum(_fountain,Vector3.UP*(nozzle_y+.024),.204,.204,.014,deep,32)
		nozzle_y += .099
	if rank >= 8:
		_frustum(_fountain,Vector3.UP*(nozzle_y+.031),.067,.112,.060,brass)
		nozzle_y += .091
	var glint := _mat("#9fdbcd",.30,.06)
	_frustum(_fountain,Vector3.UP*nozzle_y,.043,.061,.071,jade)
	for ring: float in [0.46,0.63,0.78]:
		var line := TorusMesh.new()
		line.inner_radius = r*ring-.009
		line.outer_radius = r*ring+.008
		line.rings = 32
		line.ring_segments = 5
		_mesh(_fountain,Vector3.UP*.316,line,glint)
	if rank >= 6:
		for i in 8:
			var a := TAU*float(i)/8.
			var at := Vector3(cos(a)*r*.951,.181,sin(a)*r*.951)
			_frustum(_fountain,at,.042,.063,.029,jade,10)
	_jets = 3+ceili(float(rank)*.72)
	_water_span = r*.765
	_water_y = nozzle_y
	var multi := MultiMesh.new()
	var shape := SphereMesh.new()
	shape.radius = .017
	shape.height = .044
	shape.radial_segments = 7
	shape.rings = 4
	multi.mesh = shape
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.instance_count = _jets*6
	_drops = MultiMeshInstance3D.new()
	_drops.multimesh = multi
	_drops.material_override = glint
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fountain.add_child(_drops)
	_animate_water()
	_plaque(_fountain,Vector3(0,.241,r*.964),"ФОНТАН",rank,.681)

func _process(delta: float) -> void:
	_time += delta
	if is_instance_valid(_drops):
		_animate_water()

func _animate_water() -> void:
	var multimesh := _drops.multimesh
	for i in _jets:
		var theta := TAU*float(i)/_jets
		var dr := Vector3(cos(theta),0,sin(theta))
		for j in 6:
			var t := fposmod(_time*.79+float(j)/6.0+float(i)*.146,1.0)
			var radius := .032 + _water_span*t
			var y := lerpf(_water_y,.323,t)+(.265 + float(_ranks.z)*.012)*4.*t*(1.-t)
			var xyz := dr*radius + Vector3.UP*y
			var scale_at := .73 + sin(t*PI)*.33
			multimesh.set_instance_transform(i*6+j,Transform3D(Basis.IDENTITY.scaled(Vector3(scale_at,1.23,scale_at)),xyz))

func _mat(c: String,r: float,m := 0.0) -> StandardMaterial3D:
	var key := "%s,%.2f,%.2f" % [c,r,m]
	if not _cache.has(key):
		var finish := StandardMaterial3D.new()
		finish.albedo_color = Color(c)
		finish.roughness = r
		finish.metallic = m
		_cache[key] = finish
	return _cache[key] as StandardMaterial3D

func _plaque(parent: Node3D,at: Vector3,title: String,rank: int,w: float) -> void:
	_box(parent,at,Vector3(w,.170,.043),_mat("#967749",.68,.22))
	_box(parent,at+Vector3(0,0,.026),Vector3(w-.034,.139,.014),_mat("#3a5b64",.67,.08))
	var label := preload("res://gameplay/boardwalk_print/printed_sign.gd").new()
	label.text = "%s • %02d" % [title,rank]
	label.font_size = 43
	var text_width := ThemeDB.fallback_font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size).x
	label.pixel_size = minf(.00122,(w-.072)/maxf(1.0,text_width))
	label.outline_size = 0
	label.modulate = Color("#fff1d2")
	label.position = at+Vector3(0,0,.036)
	parent.add_child(label)

func _profile(parent: Node3D, section: PackedVector2Array, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for j in range(section.size()-1):
		for i in 40:
			var a := TAU*float(i)/40.0
			var b := TAU*float((i+1)%40)/40.0
			var l := section[j]
			var h := section[j+1]
			var p := Vector3(cos(a)*l.x,l.y,sin(a)*l.x)
			var q := Vector3(cos(b)*l.x,l.y,sin(b)*l.x)
			var r := Vector3(cos(b)*h.x,h.y,sin(b)*h.x)
			var t := Vector3(cos(a)*h.x,h.y,sin(a)*h.x)
			for v in [p,q,r,p,r,t]:
				st.add_vertex(v)
	st.index()
	st.generate_normals()
	_mesh(parent,Vector3.ZERO,st.commit(),mat)

func _mesh(parent: Node3D,at: Vector3,mesh: Mesh,material: Material) -> MeshInstance3D:
	var ins := MeshInstance3D.new()
	ins.mesh = mesh
	ins.material_override = material
	ins.position = at
	parent.add_child(ins)
	return ins

func _box(parent: Node3D,at: Vector3,size: Vector3,material: Material) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _mesh(parent,at,m,material)

func _ellipsoid(parent: Node3D,at: Vector3,size: Vector3,mat: Material) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radius = .5
	shape.height = 1.0
	shape.radial_segments = 20
	shape.rings = 12
	var obj := _mesh(parent,at,shape,mat)
	obj.scale = size
	return obj

func _frustum(parent: Node3D,at: Vector3,a: float,b: float,h: float,mat: Material,sides := 24) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = a
	shape.bottom_radius = b
	shape.height = h
	shape.radial_segments = sides
	shape.rings = 0
	return _mesh(parent,at,shape,mat)

func _limb(parent: Node3D,a: Vector3,b: Vector3,end: float,start: float,mat: Material) -> void:
	var d := b-a
	if d.length_squared() > .000001:
		_frustum(parent,a.lerp(b,.5),end,start,d.length()+.017,mat,16).quaternion = Quaternion(Vector3.UP,d.normalized())

func _beam(parent: Node3D,a: Vector3,b: Vector3,w: float,material: Material) -> void:
	var d := b-a
	if d.length_squared() > .000001:
		_box(parent,a.lerp(b,.5),Vector3(w,d.length(),w),material).quaternion = Quaternion(Vector3.UP,d.normalized())

func _rod_xform(a: Vector3,b: Vector3,w: float) -> Transform3D:
	var d := b-a
	var pose := Basis(Quaternion(Vector3.UP,d.normalized())) * Basis.from_scale(Vector3(w,d.length(),w))
	return Transform3D(pose,a.lerp(b,.50))

func _batch(parent: Node3D, xforms: Array[Transform3D],mat: Material) -> void:
	var multi := MultiMesh.new()
	multi.mesh = BoxMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.instance_count = xforms.size()
	for i in xforms.size():
		multi.set_instance_transform(i,xforms[i])
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = multi
	batch.material_override = mat
	parent.add_child(batch)
