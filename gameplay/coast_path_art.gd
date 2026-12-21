extends Node3D
## Single cairn replacing the existing "‹ МАЯК" sign by the lookout.
## Do not install alongside the sign; leave the bench, pavers and trails alone.

const WEATHERED := Color("#a99478")
const WARM := Color("#c1ab89")
const MOSS := Color("#7d8659")
const PAINT := Color("#ae6549")

func _ready() -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_smooth_group(-1)
	var marker := Vector3(-4.05, 0.006, 1.38)
	_stone(mesh, marker, Vector3(0.255, 0.142, 0.205), 0.24, false)
	_stone(mesh, marker + Vector3(-0.027, 0.111, -0.003), Vector3(0.192, 0.145, 0.157), 0.92, false)
	_stone(mesh, marker + Vector3(-0.070, 0.222, -0.038), Vector3(0.131, 0.133, 0.126), 0.36, true)
	_stone(mesh, marker + Vector3(-0.112, 0.331, -0.064), Vector3(0.090, 0.083, 0.090), 1.23, false)
	mesh.generate_normals()
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.roughness = 0.96
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cairn := MeshInstance3D.new()
	cairn.mesh = mesh.commit()
	cairn.material_override = finish
	cairn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cairn)

func _stone(out: SurfaceTool, at: Vector3, dimensions: Vector3, drift: float, marked: bool) -> void:
	var ring := PackedVector3Array()
	var shoulders := PackedVector3Array()
	for i in 7:
		var phase := TAU * float(i) / 7.0 + drift
		var edge := Vector3(cos(phase) * dimensions.x, 0.0, sin(phase) * dimensions.z)
		var jitter := 0.86 + 0.12 * sin(float(i) * 2.82 + drift)
		ring.append(at + edge * jitter)
		shoulders.append(at + edge * (jitter - 0.26) + Vector3.UP * dimensions.y
			* (0.65 + 0.17 * cos(float(i) * 3.2 + drift)))
	var tip := at + Vector3(-dimensions.x * 0.18, dimensions.y, -dimensions.z * 0.08)
	for i in 7:
		var j := (i + 1) % 7
		var tint := WEATHERED.lerp(WARM, 0.22 + 0.21 * sin(float(i) * 2.42 + drift))
		if i % 4 == 2:
			tint = tint.lerp(MOSS, 0.24)
		_tri(out, ring[i], ring[j], shoulders[i], tint, tint, WARM)
		_tri(out, ring[j], shoulders[j], shoulders[i], tint, WARM, WARM)
		_tri(out, shoulders[i], shoulders[j], tip, WARM, WARM, tint)
		if marked and i == 1:
			# Short, unlettered red paint accent on the front-facing sloped facet.
			var front := Vector3(0, 0.0007, 0.0015)
			var a := ring[i].lerp(shoulders[i], 0.58) + front
			var b := ring[j].lerp(shoulders[i], 0.58) + front
			var c := ring[i].lerp(shoulders[i], 0.75) + front
			var d := ring[j].lerp(shoulders[i], 0.75) + front
			_tri(out, a, b, c, PAINT, PAINT.lightened(0.06), PAINT)
			_tri(out, b, d, c, PAINT.lightened(0.06), PAINT, PAINT)

func _tri(out: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	out.set_color(ca)
	out.add_vertex(a)
	out.set_color(cb)
	out.add_vertex(b)
	out.set_color(cc)
	out.add_vertex(c)
