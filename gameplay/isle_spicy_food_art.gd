extends Node3D
## Cosmetic upgradeable food stall. A rank-zero island has no kiosk geometry.
const Rules := preload("res://economy/isle_spicy_food.gd")
const Map := preload("res://gameplay/open_map.gd")
const STALL_AT := Rules.STALL_AT
const STALL_NAME := &"IsleSpicyFoodArt"

var _level := -1
var _score: Label3D
var _extras: Array[Node3D] = []
var _materials: Dictionary = {}

static func populate(parent: Node3D, ground: Callable) -> Node3D:
	var reused := parent.get_node_or_null(NodePath(STALL_NAME)) as Node3D
	if reused:
		return reused
	var node := (load("res://gameplay/isle_spicy_food_art.gd") as GDScript).new() as Node3D
	node.name = STALL_NAME
	var h := float(ground.call(STALL_AT)) if ground.is_valid() else Map.ground_y(STALL_AT)
	node.position = Vector3(STALL_AT.x, h, STALL_AT.y)
	node.rotation.y = -0.75
	parent.add_child(node)
	node._build()
	node.set_level(0)
	return node

func set_level(rank: int) -> void:
	var next := Rules.normalize_level(rank)
	if next == _level:
		return
	_level = next
	visible = next > 0
	if _score:
		_score.text = "УР. %02d" % next
	for i in _extras.size():
		_extras[i].visible = next >= [3, 5, 8][i]

func _build() -> void:
	_box(self, Vector3(1.70,0.12,1.24), Vector3(0,0.060,0), "#987050", 0.88)
	_box(self, Vector3(1.40,0.72,0.82), Vector3(0,0.49,-0.06), "#ad4739", 0.79)
	for i in 5:
		_box(self, Vector3(0.224,0.52,0.023), Vector3(-0.49 + 0.245*i,0.45,0.362), "#bb5940" if i%2==0 else "#ae4e39", 0.83)
	_box(self, Vector3(1.61,0.10,1.03), Vector3(0,0.89,0.03), "#ebc697", 0.70)
	for x: float in [-0.70, 0.70]:
		for z: float in [-0.44, 0.37]:
			_box(self,Vector3(0.062,0.75,0.065),Vector3(x,1.23,z),"#654c3b",0.9)
	var roof := _box(self,Vector3(1.76,0.085,1.17),Vector3(0,1.60,0.02),"#ae4234",0.78)
	roof.rotation.x = 0.10
	var lip := _box(self,Vector3(1.76,0.17,0.065),Vector3(0,1.47,0.60),"#a63e34",0.78)
	lip.rotation.x = 0.06
	for i in 7:
		if i % 2 == 0:
			_box(self,Vector3(0.206,0.166,0.012),Vector3(-0.72 + i*0.24,1.47,0.637),"#e9c79d",0.91)
	_box(self,Vector3(1.12,0.335,0.10),Vector3(0,1.73,0.28),"#623f35",0.8)
	_box(self,Vector3(1.055,0.269,0.023),Vector3(0,1.73,0.338),"#eacda4",0.89)
	_mark(self,Vector3(-0.36,1.715,0.354))
	_text(self,"ПЕРЕЦ",Vector3(0.12,1.739,0.356),0.0026,"#773525")
	var menu := _box(self,Vector3(0.34,0.27,0.045),Vector3(0.51,1.05,0.40),"#643f39",0.9)
	menu.rotation.y = -0.12
	_score = _text(self,"",Vector3(0.51,1.068,0.429),0.00155,"#fff0c8")
	_box(self,Vector3(0.31,0.105,0.25),Vector3(-0.45,0.995,0.10),"#4c4846",0.63)
	_box(self,Vector3(0.265,0.020,0.205),Vector3(-0.45,1.057,0.10),"#645c4c",0.76)
	for i in 3:
		_box(self,Vector3(0.020,0.015,0.19),Vector3(-0.51 + i*0.06,1.075,0.10),"#342d27",0.78)
	var jars := _stage("SauceShelf")
	for i in 3:
		var color: String = ["#9a3e34","#c56a38","#bd8a43"][i]
		_cylinder(jars,Vector3(-0.07 + 0.105*i,1.006,0.215),0.033,0.10,color)
		_cylinder(jars,Vector3(-0.07 + 0.105*i,1.066,0.215),0.028,0.030,"#e7c89d")
	var chimney := _stage("StoveChimney")
	_box(chimney,Vector3(0.13,0.38,0.135),Vector3(-0.56,1.76,-0.33),"#594b46",0.79)
	_box(chimney,Vector3(0.20,0.06,0.205),Vector3(-0.56,1.97,-0.33),"#716057",0.74)
	var board := _stage("HotSpecials")
	_box(board,Vector3(0.40,0.34,0.090),Vector3(-0.65,0.36,0.67),"#693f34",0.89).rotation.x = -0.20
	_box(board,Vector3(0.33,0.055,0.07),Vector3(-0.65,0.15,0.64),"#987050",0.89)
	_mark(board,Vector3(-0.70,0.34,0.73))
	_text(board,"!",Vector3(-0.55,0.36,0.735),0.0022,"#f2cd84")

func _stage(title: String) -> Node3D:
	var node := Node3D.new()
	node.name = title
	add_child(node)
	_extras.append(node)
	return node

func _mark(parent: Node3D, at: Vector3) -> void:
	var poly := PackedVector2Array([
		Vector2(-.087,-.046),Vector2(-.017,-.050),Vector2(.046,-.024),Vector2(.079,.024),
		Vector2(.065,.057),Vector2(.029,.052),Vector2(-.002,.021),Vector2(-.018,-.003)
	])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for id in Geometry2D.triangulate_polygon(poly):
		var p := poly[id]
		surface.set_normal(Vector3.BACK)
		surface.add_vertex(Vector3(p.x,p.y,0))
	var mark := MeshInstance3D.new()
	mark.mesh = surface.commit()
	mark.position = at
	var rouge := _material("#a43b33",0.89)
	rouge.cull_mode = BaseMaterial3D.CULL_DISABLED
	mark.material_override = rouge
	parent.add_child(mark)
	var stem := _box(parent,Vector3(0.012,0.031,0.010),at+Vector3(.072,.062,.003),"#53805c",0.86)
	stem.rotation.z = -0.38
	_box(parent,Vector3(0.047,0.008,0.011),at+Vector3(.013,.014,.006),"#d16c52",0.76).rotation.z = 0.51

func _text(parent: Node3D, message: String, at: Vector3, pixels: float, color: String) -> Label3D:
	var text := preload("res://gameplay/boardwalk_print/printed_sign.gd").new()
	text.text = message
	text.position = at
	text.pixel_size = pixels
	text.font_size = 56
	text.outline_size = 0
	text.modulate = Color(color)
	parent.add_child(text)
	return text

func _box(parent: Node3D, size: Vector3, at: Vector3, color: String, rough: float) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(parent,mesh,at,_material(color,rough))

func _cylinder(parent: Node3D, at: Vector3, radius: float, height: float, color: String) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 8
	return _mesh(parent,mesh,at,_material(color,0.7))

func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, mat: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = at
	parent.add_child(instance)
	return instance

func _material(color: String, rough: float) -> StandardMaterial3D:
	var key := "%s %s" % [color, rough]
	if not _materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(color)
		mat.roughness = rough
		_materials[key] = mat
	return _materials[key]
