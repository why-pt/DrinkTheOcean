extends RefCounted
## Disused net shed on the east dunes. Cosmetic only.
const Surfaces = preload("res://gameplay/coast_surfaces.gd")
const SITE := Vector2(53.2, 72.1)
const NODE_NAME := &"DuneOutpost"

static func populate(parent: Node3D, height_at: Callable) -> void:
	if not height_at.is_valid() or parent.has_node(NodePath(NODE_NAME)):
		return
	var shed := Node3D.new()
	shed.name = NODE_NAME
	parent.add_child(shed)
	shed.position = Vector3(SITE.x,float(height_at.call(SITE)),SITE.y)
	shed.rotation.y = -2.40

	var materials := {
		"wood": Surfaces.wood(),
		"aged": _material(Color("#80664e"),0.91),
		"trim": _material(Color("#a78863"),0.83),
		"roof": _material(Color("#427873"),0.77),
		"seams": _material(Color("#345c60"),0.77),
		"net": _material(Color("#9f8c64"),0.96),
		"float": _material(Color("#b8694a"),0.61),
		"stripe": _material(Color("#d8c29a"),0.68),
		"inside": _material(Color("#554940"),0.96),
	}
	var batches := {}
	for key in materials:
		var out := SurfaceTool.new()
		out.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[key] = out

	# Low buried skids; sturdy posts and a windbreak make a readable silhouette.
	for x in [-1.18,1.18]:
		_box(batches.aged,Vector3(0.20,0.19,2.14),Vector3(x,0.016,0))
		for z in [-0.82,0.82]:
			_box(batches.wood,Vector3(0.14,1.97,0.16),Vector3(x,0.94,z),Vector3(0,0,x*0.015))
			_box(batches.trim,Vector3(0.23,0.20,0.24),Vector3(x,0.066,z))
	for i in 12:
		var x := -1.11 + 0.202*float(i)
		var offset := 0.031*sin(float(i)*2.12)
		_box(batches.wood if i%4!=0 else batches.aged,Vector3(0.197,1.50+offset,0.075),
			Vector3(x,0.81,-0.83+offset*0.35))
	for side in [-1.0,1.0]:
		for i in 5:
			var z := -0.75 + 0.202*float(i)
			_box(batches.wood if i%3!=0 else batches.aged,Vector3(0.073,1.31,0.195),
				Vector3(side*1.17,0.71,z))
		_box(batches.trim,Vector3(0.165,0.16,2.02),Vector3(side*1.16,1.90,0.0))
		_line(batches.aged,Vector3(side*1.12,1.42,0.85),Vector3(side*0.76,1.84,0.85),0.112)
	_box(batches.aged,Vector3(2.44,0.13,0.18),Vector3(0,1.91,0.83))

	# Weathered folded roof. Thin raised seams catch the same sunlight as the bay.
	for side in [-1.0,1.0]:
		var tilt: float = -side*0.30
		_box(batches.roof,Vector3(1.48,0.089,2.34),Vector3(side*0.70,2.114,0),Vector3(0,0,tilt))
		for z in [-1.09,-0.72,-0.36,0.0,0.36,0.72,1.09]:
			_box(batches.seams,Vector3(1.47,0.023,0.019),Vector3(side*0.70,2.166,z),Vector3(0,0,tilt))
		_box(batches.trim,Vector3(1.49,0.081,0.057),Vector3(side*0.7,2.091,1.180),Vector3(0,0,tilt))
	_box(batches.roof,Vector3(0.135,0.071,2.39),Vector3(0,2.35,0))

	# Workbench, drying rack and dark sill keep the structure legible as a net shed.
	_box(batches.inside,Vector3(2.21,0.087,0.50),Vector3(0,0.055,0.14))
	for x in [-0.85,0.85]:
		_box(batches.aged,Vector3(0.104,0.81,0.36),Vector3(x,0.42,0.51))
	_box(batches.trim,Vector3(2.03,0.075,0.39),Vector3(0,0.86,0.52))
	_line(batches.trim,Vector3(-1.07,1.71,0.88),Vector3(0.03,1.62,0.94),0.045)
	for i in 12:
		var x := -1.06+0.094*float(i)
		var level := 1.64 - 0.08*float(i)/11.0
		_line(batches.net,Vector3(x,level,0.89),Vector3(x+0.155,1.08+0.17*sin(float(i)*0.20),0.96),0.0105)
	for j in 6:
		for i in 11:
			var f := float(i)
			var u := 1.0-float(j)/6.0
			var a := Vector3(-1.06+0.094*f+0.15*(1.0-u),lerpf(1.08+0.17*sin(f*0.2),1.64-0.08*f/11.0,u),0.956)
			var b := Vector3(a.x+0.094, a.y+0.009*cos(f*0.2),0.956)
			_line(batches.net,a,b,0.011)
	for i in 4:
		_float(batches,Vector3(-1.03+0.235*float(i),1.63-0.027*float(i),0.93),0.041)
	_float(batches,Vector3(0.65,0.50,0.87),0.17)
	_line(batches.net,Vector3(0.65,0.55,0.85),Vector3(0.78,1.53,0.87),0.016)
	_float(batches,Vector3(0.91,0.96,0.89),0.12)

	for key in batches:
		var out: SurfaceTool = batches[key]
		out.set_material(materials[key])
		var part := MeshInstance3D.new()
		part.name = key.capitalize()
		part.mesh = out.commit()
		shed.add_child(part)

static func _float(batches: Dictionary, p: Vector3, radius: float) -> void:
	var shape := SphereMesh.new()
	shape.radius = radius
	shape.height = radius*2.7
	shape.radial_segments = 12
	shape.rings = 6
	batches["float"].append_from(shape,0,Transform3D(Basis.IDENTITY,p))
	if radius > 0.08:
		var stripe := CylinderMesh.new()
		stripe.top_radius = radius*1.022
		stripe.bottom_radius = radius*1.022
		stripe.height = radius*0.39
		stripe.radial_segments = 12
		batches.stripe.append_from(stripe,0,Transform3D(Basis.IDENTITY,p))

static func _line(out: SurfaceTool, a: Vector3, b: Vector3, thickness: float) -> void:
	var shape := BoxMesh.new()
	shape.size = Vector3(thickness,a.distance_to(b),thickness)
	var aim := Basis(Quaternion(Vector3.UP,(b-a).normalized()))
	out.append_from(shape,0,Transform3D(aim,a.lerp(b,0.5)))

static func _box(out: SurfaceTool, size: Vector3, p: Vector3, rotation := Vector3.ZERO) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	out.append_from(shape,0,Transform3D(Basis.from_euler(rotation),p))

static func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color=color
	finish.roughness=roughness
	return finish
