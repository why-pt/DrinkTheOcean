extends RefCounted
## An abandoned survey cart by the north trail. Presentation-only.
const CENTER := Vector2(2.4, 74.7)
const ROOT_NAME := &"SurveyCartStop"

static func populate(parent: Node3D, ground: Callable) -> void:
	if parent.has_node(NodePath(ROOT_NAME)):
		return
	var root := Node3D.new()
	root.name = ROOT_NAME
	parent.add_child(root)
	var a := CENTER
	var base := Vector3(a.x, float(ground.call(a)), a.y)
	root.position = base
	root.rotation.y = -0.31
	var oak := _mat("#886344", 0.90)
	var cut := _mat("#bc8d59", 0.89)
	var charred := _mat("#554a3a", 0.94)
	var metal := _mat("#405252", 0.69, 0.18)
	var slate := _mat("#788681", 0.91)
	var moss := _mat("#75865c", 0.95)
	var canvas := _mat("#a98253", 0.96)
	var sling := _mat("#c7b18b", 0.96)
	# Body from mismatched planks and cross-braces instead of a single block.
	for i in 7:
		var x := (i - 3.0) * 0.135
		var plank := _box(root,Vector3(x,0.44,0),Vector3(0.125,0.068,1.31 + 0.018*cos(i*2.7)),cut if i%3==0 else oak)
		plank.rotation.y = sin(i*3.1)*0.027
	for z: float in [-0.39,0.38]:
		_box(root,Vector3(0,0.375,z),Vector3(1.02,0.09,0.125),charred)
	for x: float in [-0.45,0.45]:
		for side in 2:
			var y := 0.529 + 0.110*side
			_box(root,Vector3(x,y,-0.01+0.031*side),Vector3(0.074,0.097,1.26),oak if side==0 else cut)
		for z: float in [-0.56,0.32]:
			_box(root,Vector3(x,0.558,z),Vector3(0.115,0.27,0.109),metal)
		_bar(root,Vector3(x*0.70,0.40,0.47),Vector3(x*0.90,0.16,1.53),0.065,oak)
	for side: int in [-1,1]:
		var x := side * 0.545
		var wheel_center := Vector3(x,0.316,-0.035)
		_wheel(root, wheel_center, 0.306, metal, charred, cut)
		_peg(root, wheel_center + Vector3(side*0.05,0,0),0.052,0.077,Vector3.RIGHT,metal)
	# A folded survey blanket and an open storage tray on the cart.
	var stack := _box(root,Vector3(-0.15,0.514,-0.29),Vector3(0.35,0.074,0.44),canvas)
	stack.rotation.y = -0.13
	for z: float in [-0.42,-0.21]:
		var wrap := _box(root,Vector3(-0.146,0.552,z),Vector3(0.37,0.015,0.033),sling)
		wrap.rotation.y = -0.13
	_box(root,Vector3(0.125,0.515,0.202),Vector3(0.317,0.049,0.306),charred)
	for x: float in [-0.021,0.271]:
		_box(root,Vector3(x,0.563,0.203),Vector3(0.028,0.089,0.309),oak)
	for z: float in [0.061,0.346]:
		_box(root,Vector3(0.126,0.563,z),Vector3(0.302,0.089,0.027),oak)
	# Nearby little flat resting stone and visible stone cairn direct the eye.
	_rest_stone(parent, ground, Vector2(1.06,73.94), slate, moss)

static func _rest_stone(parent: Node3D, ground: Callable, at: Vector2, slate: Material, moss: Material) -> void:
	var marker := Node3D.new()
	marker.name = &"SurveyRestStones"
	parent.add_child(marker)
	marker.position = Vector3(at.x, float(ground.call(at)), at.y)
	for row in 4:
		var radius := 0.246 - float(row)*0.038
		var rock := CylinderMesh.new()
		rock.radial_segments = 5+row%2
		rock.rings = 0
		rock.top_radius = radius*0.71
		rock.bottom_radius = radius
		rock.height = 0.116 - float(row)*0.013
		var layer := _mesh(marker, rock, Vector3(0.016*sin(row*2.0),0.047 + float(row)*0.075,0.026*cos(row*2.4)), slate if row%3 != 1 else moss)
		layer.rotation = Vector3(0.10*sin(row*2.9),float(row)*0.59,0.09*cos(row*2.7))
	for side: float in [-1.0,1.0]:
		var edge := CylinderMesh.new()
		edge.radial_segments = 6
		edge.top_radius = 0.23
		edge.bottom_radius = 0.25
		edge.height = 0.084
		_mesh(marker, edge,Vector3(side*0.35,0.033,0.08+side*0.085),moss).scale = Vector3(0.9,1,0.73)

static func _wheel(root: Node3D, at: Vector3, radius: float, metal: Material, wood: Material, hub: Material) -> void:
	var hoop := TorusMesh.new()
	hoop.rings = 18
	hoop.ring_segments = 6
	hoop.outer_radius = radius
	hoop.inner_radius = radius - 0.038
	var rim := _mesh(root, hoop, at, metal)
	rim.rotation.z = PI / 2.0
	for spoke in 7:
		var angle := TAU*float(spoke)/7.0
		var tip := at + Vector3(0,cos(angle),sin(angle))*(radius-0.032)
		_bar(root,at,tip,0.032,wood)
	_peg(root, at, 0.071, 0.10, Vector3.RIGHT, hub)

static func _peg(root: Node3D, at: Vector3, radius: float, height: float, axis: Vector3, material: Material) -> void:
	var peg := CylinderMesh.new()
	peg.radial_segments = 10
	peg.top_radius = radius
	peg.bottom_radius = radius * 0.92
	peg.height = height
	_mesh(root,peg,at,material).quaternion = Quaternion(Vector3.UP,axis)

static func _bar(root: Node3D, a: Vector3, b: Vector3, width: float, material: Material) -> void:
	var v := b - a
	var bar := _box(root,a.lerp(b,0.5),Vector3(width,v.length(),width),material)
	bar.quaternion = Quaternion(Vector3.UP,v.normalized())

static func _box(root: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _mesh(root, box, at, material)

static func _mesh(root: Node3D, res: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = res
	part.material_override = material
	part.position = at
	root.add_child(part)
	return part

static func _mat(color: String, rough: float, metallic := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = rough
	mat.metallic = metallic
	return mat
