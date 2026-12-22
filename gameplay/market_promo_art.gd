extends Node3D
## Visible workshop-side advertising dressing; no collider, audio or gameplay.
const ROOT_NAME := &"MarketPromoArt"
const SOURCE := "res://gameplay/market_promo_art.gd"
const Map = preload("res://gameplay/open_map.gd")
const Growth = preload("res://economy/market_growth.gd")
const SITE := preload("res://gameplay/trade_base_layout.gd").PROMO_BOARD
const TITLES := ["ВЫВЕСКА", "ЛИСТОВКИ", "ФЛАГИ", "КУРЬЕР", "МАЯК",
	"ЗАЗЫВАЛА", "РАДИО", "ЯРМАРКА", "АРХИПЕЛАГ", "ОКЕАНСКАЯ КАМПАНИЯ"]
const TINTS := ["#397b7e", "#b57355", "#497b66", "#766184", "#356c86",
	"#af7549", "#5d7d95", "#a65459", "#487a81", "#294f66"]
var _height_at := Callable()
var _level := 0
var _art: Node3D
var _mats := {}

static func populate(parent: Node3D, height_at: Callable) -> Node3D:
	var old := parent.get_node_or_null(NodePath(ROOT_NAME)) as Node3D
	if is_instance_valid(old):
		return old
	var source := load(SOURCE) as GDScript
	var node := source.new() as Node3D
	node.name = ROOT_NAME
	node.set("_height_at", height_at)
	parent.add_child(node)
	return node

func _ready() -> void:
	var floor_y := float(_height_at.call(SITE)) if _height_at.is_valid() else Map.ground_y(SITE)
	position = Vector3(SITE.x, floor_y, SITE.y)
	_refresh()

func set_level(level: int) -> void:
	var next := clampi(level, 0, Growth.MAX_AD_LEVEL)
	if next == _level:
		return
	_level = next
	if is_node_ready():
		_refresh()

func _refresh() -> void:
	if is_instance_valid(_art):
		remove_child(_art)
		_art.queue_free()
		_art = null
	if _level == 0:
		return
	_art = Node3D.new()
	_art.name = "AdvertisingLevel%02d" % _level
	add_child(_art)
	var timber := _mat("#77563d")
	var trim := _mat("#bd9d65")
	var warm := _mat("#f0dfb8")
	var iron := _mat("#425b61")
	var hue: String = TINTS[_level - 1]
	var ink := _mat(hue)
	var panel_height := 1.10 if _level <= 4 else 1.23
	var feet: Array = [0.0] if _level <= 3 else [-0.202,0.202]
	for x: float in feet:
		_box(Vector3(0.071,panel_height,0.075), Vector3(x,panel_height*0.49,0.020), timber)
		_box(Vector3(0.136,0.055,0.135), Vector3(x,0.032,0.020), iron)
	_box(Vector3(0.60,0.37,0.072), Vector3(0,panel_height,0.0), trim)
	_box(Vector3(0.553,0.324,0.019), Vector3(0,panel_height,-0.040), ink)
	_box(Vector3(0.446,0.006,0.007), Vector3(0,panel_height-0.017,-0.053), warm)
	_label(TITLES[_level-1], Vector3(0,panel_height+0.078,-0.054), 32, 0.00155, 0.51)
	_label("РЕКЛАМА · %d" % _level, Vector3(0,panel_height-0.089,-0.054), 33, 0.0020, 0.50)

	var top := panel_height + 0.205
	match _level:
		1: _box(Vector3(0.066,0.068,0.041),Vector3(-0.219,top-0.056,-0.048),warm).rotation.z=0.18
		2:
			for i in 2:
				_box(Vector3(0.10,0.13,0.014),Vector3(-0.197+i*0.072,top-0.003+i*0.030,-0.029),warm).rotation.z=0.18-i*0.44
		3:
			_mast(-0.23,top+0.23,timber)
			_flag(Vector3(-0.22,top+0.20,-0.014),0.23,ink)
		4:
			_box(Vector3(0.20,0.12,0.09),Vector3(0,top+0.043,0.010),iron)
			_box(Vector3(0.166,0.083,0.009),Vector3(0,top+0.057,-0.040),warm)
			_box(Vector3(0.12,0.009,0.010),Vector3(0,top+0.044,-0.047),trim)
		5:
			_disc(Vector3(0,top+0.051,0.0),0.045,0.101,warm)
			_disc(Vector3(0,top+0.111,0.0),0.069,0.025,ink)
		6:
			var megaphone := _disc(Vector3(0,top+0.082,-0.003),0.069,0.15,trim,0.028)
			megaphone.rotation.x = -PI * 0.43
		7:
			_box(Vector3(0.217,0.128,0.11),Vector3(0,top+0.066,0.010),iron)
			_disc(Vector3(-0.052,top+0.063,-0.051),0.038,0.010,warm).rotation.x=PI*0.5
			_mast(0.085,top+0.30,trim)
		8:
			_mast(-0.237,top+0.20,timber)
			_mast(0.236,top+0.20,timber)
			_flag(Vector3(-0.23,top+0.177,-0.014),0.19,warm)
			_flag(Vector3(0.23,top+0.177,-0.014),-0.19,ink)
		9:
			_disc(Vector3(0,top+0.052,0.005),0.079,0.040,ink).rotation.x=PI*0.5
			_disc(Vector3(0,top+0.052,-0.019),0.053,0.011,trim).rotation.x=PI*0.5
		10:
			_mast(-0.241,top+0.33,iron)
			_flag(Vector3(-0.231,top+0.26,-0.014),0.39,ink)
			_flag(Vector3(-0.232,top+0.165,-0.020),0.30,warm)

func _mast(x: float, y: float, material: Material) -> void:
	var lower := 1.25
	_box(Vector3(0.023,y-lower,0.026),Vector3(x,(y+lower)*0.5,0.010),material)

func _flag(at: Vector3, reach: float, material: Material) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.add_vertex(Vector3.ZERO)
	mesh.add_vertex(Vector3(0,-0.118,0))
	mesh.add_vertex(Vector3(reach,-0.047,0.028))
	mesh.generate_normals()
	_shape(mesh.commit(), at, material)

func _label(words: String, at: Vector3, pixels: int, want: float, limit: float) -> void:
	var words_3d := preload("res://gameplay/boardwalk_print/printed_sign.gd").new()
	words_3d.text = words
	words_3d.font_size = pixels
	var width := ThemeDB.fallback_font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x
	words_3d.pixel_size = minf(want,limit/maxf(width,1.0))
	words_3d.modulate = Color("#fff1cc")
	words_3d.outline_size = 0
	words_3d.position = at
	words_3d.rotation.y = PI
	_art.add_child(words_3d)

func _box(size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _shape(mesh, at, material)

func _disc(at: Vector3, radius: float, height: float, material: Material, inner := -1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius if inner < 0.0 else inner
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 0
	return _shape(mesh, at, material)

func _shape(mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.mesh = mesh
	model.material_override = material
	model.position = at
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_art.add_child(model)
	return model

func _mat(hex: String) -> StandardMaterial3D:
	if _mats.has(hex):
		return _mats[hex]
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(hex)
	material.roughness = 0.90
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[hex] = material
	return material
