extends Node3D
## Cosmetic workstation props attached to TradeIsland; interaction stays on Session.
const Balance = preload("res://economy/balance.gd")

const Harbour19 = preload("res://gameplay/harbour19_art.gd")
var _workbench19: Node3D
func has_station19() -> bool:
	return is_instance_valid(_workbench19)

var _bench_lens: StandardMaterial3D
var _bench_motion: Tween
var _bench_open := false

func _ready() -> void:
	var frame := Balance.TradeBase.WORKSHOP_FRAME
	position = Vector3(frame.x, preload("res://gameplay/open_map.gd").ground_y(frame), frame.y)
	_workbench19 = Harbour19.model("RepairWorkshop.gltf",["Shipyard","BenchLens"],{
		"SOCKET_BenchTop":Vector3(0,.818,.012),"SOCKET_FrontApproach":Vector3(0,0,-.75),
		"SOCKET_Lantern":Vector3(.464,.892,-.164)})
	if _workbench19:
		var lens := _workbench19.find_child("BenchLens",true,false) as MeshInstance3D
		var glass := lens.mesh.surface_get_material(0) as StandardMaterial3D
		if glass != null:
			_bench_lens = glass.duplicate() as StandardMaterial3D
			_bench_lens.emission_enabled=true
			_bench_lens.emission=Color("#ffbb68")
			_bench_lens.emission_energy_multiplier=.38
			lens.set_surface_override_material(0,_bench_lens)
			_workbench19.name="ShipwrightBench"
			add_child(_workbench19)
			_apron()
			return
		_workbench19.free()
		_workbench19=null
	var ink := _mat("#253e49")
	var teal := _mat("#356c70")
	var amber := _mat("#da9b3b", 0.54)
	var ivory := _mat("#f7d999", 0.59)
	var timber := _mat("#805735")
	var peg := _mat("#ad7d55")
	var steel := _mat("#a8b8b2", 0.38, 0.27)
	var red := _mat("#b8613d")
	var sepia := _mat("#543d32")
	_service_shed(ink, amber, timber, steel, teal, ivory)
	_apron()
	# Mounted on the back of the worktop, not across the approach to it.
	_box(Vector3(0.86, 0.53, 0.054), Vector3(-0.104, 1.128, 0.296), timber)
	_box(Vector3(0.81, 0.47, 0.021), Vector3(-0.104, 1.128, 0.260), peg)
	_peg_holes(sepia)
	# Wrench, hammer and screwdriver grouped with asymmetric spacing.
	_bar(Vector3(-0.39, 0.965, 0.222), Vector3(-0.32, 1.25, 0.222), 0.043, 0.036, steel)
	_bar(Vector3(-0.32, 1.24, 0.222), Vector3(-0.36, 1.295, 0.222), 0.034, 0.036, steel)
	_bar(Vector3(-0.31, 1.24, 0.222), Vector3(-0.257, 1.277, 0.222), 0.034, 0.036, steel)
	_bar(Vector3(-0.129, 0.947, 0.206), Vector3(-0.103, 1.235, 0.206), 0.042, 0.037, timber)
	_bar(Vector3(-0.19, 1.23, 0.208), Vector3(-0.020, 1.22, 0.208), 0.069, 0.053, steel)
	_bar(Vector3(0.107, 1.025, 0.215), Vector3(0.132, 1.272, 0.215), 0.021, 0.019, steel)
	_bar(Vector3(0.106, 0.96, 0.215), Vector3(0.115, 1.074, 0.215), 0.047, 0.039, red)
	_box(Vector3(0.88, 0.041, 0.16), Vector3(-0.10, 0.886, 0.225), timber)
	# A compact warm lantern silhouette rather than an extra world light.
	var glow := _mat("#ffe09a", 0.43)
	glow.emission_enabled = true
	glow.emission = Color("#ffb85f")
	glow.emission_energy_multiplier = 0.38
	_bench_lens = glow
	_box(Vector3(0.132, 0.017, 0.14), Vector3(0.464, 0.831, -0.164), ink)
	_box(Vector3(0.074, 0.105, 0.075), Vector3(0.464, 0.892, -0.164), glow)
	for x in [0.417, 0.511]:
		for z in [-0.209, -0.119]:
			_bar(Vector3(x, 0.84, z), Vector3(x, 0.95, z), 0.011, 0.011, ink)
	_box(Vector3(0.108, 0.022, 0.108), Vector3(0.464, 0.953, -0.164), ink)
	_box(Vector3(0.043, 0.018, 0.035), Vector3(0.464, 0.977, -0.164), amber)

# Rear cantilever stands and an asymmetric folded-metal roof distinguish this
# space from the cashier's fabric kiosk. Everything below head height stays
# inside the existing counter footprint; never add a collision or input target.
func _service_shed(iron:Material,ochre:Material,wood:Material,steel:Material,teal:Material,ivory:Material) -> void:
	var joinery := preload("res://gameplay/harbor_joinery.gd")
	var fascia := _mat("#d39e42",.62,.12)
	var zinc := _mat("#52777a",.64,.20)
	var shadow := _mat("#3a545b")
	for x:float in [-.63,.63]:
		_mesh(joinery.make(Vector3(.083,2.18,.098),.007),Vector3(x,1.09,.328),iron)
		_mesh(joinery.make(Vector3(.12,.12,.14),.008),Vector3(x,.064,.328),steel)
		_box(Vector3(.075,.73,.081),Vector3(x,.365,-.291),iron)
		var gusset:=_box(Vector3(.045,.037,.66),Vector3(x,1.965,.035),ochre)
		gusset.rotation.x=.40
	# Bench matches the mounting plane of the original tools and interaction.
	_mesh(joinery.make(Vector3(1.48,.10,.755),.014),Vector3(0,.768,.012),wood).name=&"ServiceBench"
	_box(Vector3(1.40,.078,.044),Vector3(0,.709,-.328),iron)
	_mesh(joinery.make(Vector3(1.30,.041,.59),.005),Vector3(0,.194,.015),wood)
	# Pipe stock lives inside the lower rack, front openings facing the player.
	for j in 4:
		var r := .058 if j < 2 else .077
		var m:=TorusMesh.new();m.inner_radius=r-.010;m.outer_radius=r;m.rings=18;m.ring_segments=6
		var pos:=Vector3(-.44+.166*j,.215+r,-.272)
		var lip:=_mesh(m,pos,ochre if j<2 else steel);lip.rotation.x=PI*.5
		var shell:=CylinderMesh.new()
		shell.top_radius=r-.004;shell.bottom_radius=r-.004;shell.height=.49;shell.radial_segments=18
		shell.cap_top=false;shell.cap_bottom=false
		var pipe:=_mesh(shell,pos+Vector3(0,0,.248),zinc);pipe.rotation.x=PI*.5
	_box(Vector3(.046,.13,.43),Vector3(-.535,.256,-.006),iron)
	_box(Vector3(.046,.13,.43),Vector3(.158,.256,-.006),iron)
	# A twin-jaw vise occupies the far port end, separate from the hands-on tools.
	_mesh(joinery.make(Vector3(.205,.049,.177),.012),Vector3(-.505,.842,-.139),teal).name=&"FixedVise"
	_box(Vector3(.122,.091,.111),Vector3(-.51,.91,-.139),teal)
	for z in [-.207,-.099]:
		_mesh(joinery.make(Vector3(.133,.063,.034),.006),Vector3(-.51,.974,z),steel)
	var spindle:=_box(Vector3(.035,.035,.15),Vector3(-.51,.916,-.247),steel)
	var lever:=_box(Vector3(.15,.021,.022),spindle.position+Vector3(0,0,-.076),ivory)
	lever.rotation.z=.43
	# One continuous folded skin, not coplanar sheets stacked on each other.
	var roof:=SurfaceTool.new();roof.begin(Mesh.PRIMITIVE_TRIANGLES)
	for rib in 16:
		var x0:=-.91+rib*(1.82/16.0)
		var section:=[Vector2(x0,0),Vector2(x0+.028,0),Vector2(x0+.044,.026),
			Vector2(x0+.073,.026),Vector2(x0+.089,0),Vector2(x0+1.82/16.0,0)]
		for n in range(5):
			var a:Vector2=section[n];var b:Vector2=section[n+1]
			var af:=Vector3(a.x,2.109+a.y,-.615);var ab:=Vector3(a.x,2.28+a.y,.475)
			var bf:=Vector3(b.x,2.109+b.y,-.615);var bb:=Vector3(b.x,2.28+b.y,.475)
			for vertex:Vector3 in [af,bf,bb,af,bb,ab]:
				roof.add_vertex(vertex)
	roof.generate_normals()
	var roof_mat:=zinc.duplicate() as StandardMaterial3D;roof_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	_mesh(roof.commit(),Vector3.ZERO,roof_mat).name=&"FoldedMetalRoof"
	_box(Vector3(1.83,.049,.034),Vector3(0,2.094,-.627),fascia)
	_box(Vector3(1.82,.044,.032),Vector3(0,2.264,.490),iron)
	# Cant the fascia towards the shoreline road but keep it under the roof.
	var header_yaw:=-.28
	var header_at:=Vector3(0,1.947,-.386)
	for x:float in [-.64,.64]:
		_box(Vector3(.053,.21,.057),header_at+Vector3(x,.064,.016).rotated(Vector3.UP,header_yaw),iron)
	var panel:=_mesh(joinery.make(Vector3(1.66,.31,.069),.012),header_at,fascia)
	panel.name=&"WorkshopHeader";panel.rotation.y=header_yaw
	var tag:=preload("res://gameplay/boardwalk_print/printed_sign.gd").new()
	tag.name=&"WorkshopLettering"
	tag.text="МАСТЕРСКАЯ"
	tag.modulate=Color("#ffe6a9");tag.painted_face_color=Color("#394d4d")
	tag.painted_face_size=Vector2(1.58,.247)
	tag.position=header_at+Vector3(0,0,-.039).rotated(Vector3.UP,header_yaw);tag.rotation.y=PI+header_yaw
	add_child(tag)

	# A second physical enamel on the eastern end faces the tank/market route;
	# the player approaches the bench from -Z, not through this side.
	var endboard:=_mesh(joinery.make(Vector3(.037,.231,.80),.008),Vector3(.687,1.71,-.005),ochre)
	endboard.name=&"ServiceEndboard"
	var side:=preload("res://gameplay/boardwalk_print/printed_sign.gd").new()
	side.name=&"RepairBadge";side.text="РЕМОНТ"
	side.position=Vector3(.710,1.71,-.005);side.rotation.y=PI*.5
	side.modulate=Color("#ffe6a9");side.painted_face_color=Color("#394d4d")
	side.painted_face_size=Vector2(.757,.182)
	add_child(side)

# Two salt-worn paver strips mark out a proper repair apron. Thin sunk tiles,
# not a raised platform; follow the actual terrain and leave the centre slats free.
func _apron() -> void:
	var map:=preload("res://gameplay/open_map.gd")
	var frame:Vector2=Balance.TradeBase.WORKSHOP_FRAME
	var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side:int in [-1,1]:
		for row in 5:
			var center:=Vector2(side*.865,-.63-row*.232)
			for column in 2:
				var p:=center+Vector2((column-.5)*.212,0)
				var tint:=Color("#ae8263").lerp(Color("#cda780"),float((row*3+column*5+(1 if side<0 else 0))%8)/7.)
				for uv:Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,-1),Vector2(1,1),Vector2(-1,1)]:
					var v:=p+uv*Vector2(.095,.106)
					surface.set_color(tint)
					surface.set_normal(Vector3.UP)
					surface.add_vertex(Vector3(v.x,map.ground_y(frame+v)-position.y+.017,v.y))
	var material:=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true;material.vertex_color_is_srgb=true;material.roughness=.93
	var apron:=_mesh(surface.commit(),Vector3.ZERO,material)
	apron.name=&"PaverApron";apron.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func set_interaction_active(active: bool) -> void:
	if not is_instance_valid(_bench_lens) or active == _bench_open:
		return
	_bench_open = active
	if _bench_motion:
		_bench_motion.kill()
	_bench_motion = create_tween().set_trans(Tween.TRANS_SINE)
	_bench_motion.tween_property(_bench_lens, "emission_energy_multiplier", 1.1 if active else 0.38, 0.19)

func _peg_holes(material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.012, 0.011, 0.005)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = 60
	for i in 10:
		for j in 6:
			var p := Vector3(-0.459 + i * 0.079, 0.938 + j * 0.073, 0.247)
			multimesh.set_instance_transform(6 * i + j, Transform3D(Basis.IDENTITY, p))
	var holes := MultiMeshInstance3D.new()
	holes.multimesh = multimesh
	holes.material_override = material
	holes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(holes)

func _bar(a: Vector3, b: Vector3, w: float, d: float, mat: Material) -> void:
	var node := _box(Vector3(w, a.distance_to(b), d), (a + b) * 0.5, mat)
	node.rotation.z = -(b - a).normalized().angle_to(Vector3.UP) * signf(b.x - a.x)

func _box(size: Vector3, p: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(mesh, p, mat)

func _disc(p: Vector3, radius: float, height: float, mat: Material, front: bool) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	var instance := _mesh(mesh, p, mat)
	if front:
		instance.rotation.x = PI * 0.5

func _mesh(mesh: Mesh, p: Vector3, mat: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = p
	add_child(instance)
	return instance

func _mat(hex: String, roughness := 0.83, metal := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(hex)
	mat.roughness = roughness
	mat.metallic = metal
	return mat
