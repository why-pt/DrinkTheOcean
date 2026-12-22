extends Node3D
## Mainland village exteriors. Session owns the unchanged lodging rank.
const Layout = preload("res://gameplay/isle_housing_layout.gd")
const SITES = Layout.SITES
const YAW = Layout.YAW
const PAINT := ["#477672","#a5624b","#547785","#8c714d"]
var stages: Array[Node3D] = []
var _level := -1

static func populate(parent: Node3D, height_at: Callable) -> Node3D:
	var layout := new()
	layout.name = "TourismCabins"
	parent.add_child(layout)
	layout._assemble(height_at)
	layout.set_level(0)
	return layout

func set_level(rank: int) -> void:
	var level := clampi(rank,0,10)
	if _level == level:
		return
	_level = level
	for i in range(stages.size()):
		stages[i].visible = i < level

func _assemble(height_at: Callable) -> void:
	for rank in range(1,11):
		stages.append(_group(self,Vector3.ZERO,0.0,"LodgingStage%02d" % rank))
	var timber := _mat("#76533a")
	var wall := _mat("#bd9770")
	var white := _mat("#e2cab0")
	var glass := _mat("#343f3b")
	var brass := _mat("#b98c4b")
	var feet: Array[Vector2] = [Vector2(-0.88,-0.75),Vector2(0.88,-0.75),Vector2(-0.88,0.75),Vector2(0.88,0.75)]
	for i in range(SITES.size()):
		var point := SITES[i]
		var yaw: float = YAW[i]
		var y: float = height_at.call(point)
		for foot in feet:
			y = maxf(y,height_at.call(point+foot.rotated(-yaw)))
		var origin := Vector3(point.x,y+0.14,point.y)
		var stage := i*2
		var base := _group(stages[stage],origin,yaw,"Plot%d" % (i+1))
		for foot in feet:
			var ground: float = height_at.call(point+foot.rotated(-yaw))
			var span := origin.y-ground+0.10
			_box(base,Vector3(foot.x,-span/2.0,foot.y),Vector3(0.16,span,0.16),timber)
		for slat in range(8):
			_box(base,Vector3(-0.958+slat*0.274,0.008,0),Vector3(0.27,0.13,1.96),timber)
		var home := _group(stages[stage+1],origin,yaw,"Cabin%d" % (i+1))
		var accent := _mat(PAINT[i])
		var roof := _mat(Color(PAINT[i]).darkened(0.13).to_html())
		_box(home,Vector3(0,0.83,0.05),Vector3(1.95,1.55,1.61),wall)
		for j in range(6):
			_box(home,Vector3(0,0.14+0.235*j,-0.760),Vector3(1.92,0.028,0.035),wall)
			_box(home,Vector3(0,0.14+0.235*j,0.860),Vector3(1.92,0.028,0.035),wall)
		for x in [-0.967,0.967]:
			for z in [-0.74,0.83]:
				_box(home,Vector3(x,0.827,z),Vector3(0.10,1.58,0.09),white)
		_gable(home,wall)
		for side in [-1,1]:
			var panel := _box(home,Vector3(side*0.56,1.817,0.05),Vector3(1.24,0.095,1.92),roof)
			panel.rotation.z = -side*0.38
			for seam in range(4):
				var strip := _box(home,Vector3(side*0.56,1.873,-0.71+0.48*seam),Vector3(1.20,0.019,0.026),accent)
				strip.rotation.z = -side*0.38
		_box(home,Vector3(0,2.073,0.05),Vector3(0.13,0.078,1.95),accent)
		_box(home,Vector3(-0.37,0.71,-0.794),Vector3(0.62,1.34,0.085),white)
		_box(home,Vector3(-0.37,0.697,-0.843),Vector3(0.49,1.22,0.031),accent)
		_box(home,Vector3(-0.185,0.65,-0.871),Vector3(0.054,0.04,0.04),brass)
		_box(home,Vector3(0.43,0.92,-0.801),Vector3(0.61,0.52,0.075),white)
		_box(home,Vector3(0.43,0.92,-0.844),Vector3(0.50,0.4,0.026),glass)
		_box(home,Vector3(0.43,0.92,-0.862),Vector3(0.046,0.41,0.02),white)
		for x in [0.104,0.756]:
			_box(home,Vector3(x,0.92,-0.846),Vector3(0.15,0.47,0.048),accent)
		_box(home,Vector3(0.43,0.646,-0.87),Vector3(0.66,0.065,0.15),timber)
		_box(home,Vector3(-0.38,-0.04,-1.035),Vector3(0.83,0.11,0.28),timber)
	for i in range(2):
		var p := Layout.local_point(i, Vector2(1.40,-.82))
		var flag := _group(stages[8],Vector3(p.x,height_at.call(p),p.y),0.20,"CabinFlag%d" % (i+1))
		_box(flag,Vector3(0,0.95,0),Vector3(0.056,1.90,0.056),timber)
		_box(flag,Vector3(0.23,1.64,0),Vector3(0.45,0.27,0.025),_mat(PAINT[i])).rotation.z = -0.08
		_box(flag,Vector3(0.23,1.64,-0.018),Vector3(0.42,0.042,0.012),white).rotation.z = -0.08
	var p := Layout.local_point(0, Vector2(.10,-1.27))
	var porch := _group(stages[9],Vector3(p.x,height_at.call(p),p.y),YAW[0],"CabinPorch")
	_box(porch,Vector3(0,0.16,0),Vector3(1.64,0.12,0.66),timber)
	for x in [-0.72,0.72]:
		_box(porch,Vector3(x,0.77,-0.24),Vector3(0.08,1.54,0.08),timber)
	_box(porch,Vector3(0,1.54,0.01),Vector3(1.74,0.068,0.72),_mat(PAINT[0])).rotation.x = -0.10

func _gable(parent: Node3D, material: Material) -> void:
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	out.set_material(material)
	for side in [-1.0,1.0]:
		var z: float = 0.05+side*0.803
		for p in [Vector3(side*0.98,1.60,z),Vector3(-side*0.98,1.60,z),Vector3(0,2.043,z)]:
			out.set_normal(Vector3(0,0,side))
			out.add_vertex(p)
	var panel := MeshInstance3D.new()
	panel.mesh = out.commit()
	parent.add_child(panel)

func _group(parent: Node3D, at: Vector3, yaw: float, title: String) -> Node3D:
	var group := Node3D.new()
	group.name = title
	group.position = at
	group.rotation.y = yaw
	parent.add_child(group)
	return group

func _box(parent: Node3D, at: Vector3, size: Vector3, surface: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	box.material = surface
	var object := MeshInstance3D.new()
	object.mesh = box
	object.position = at
	parent.add_child(object)
	return object

func _mat(hex: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(hex)
	material.roughness = 0.89
	return material
