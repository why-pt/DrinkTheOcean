extends Node3D
## Two weathered shelves on the west shoulder of the central hill.
## Terrain-native positions; assign Callable(Vector2)->float before add_child.

var height_at := Callable()
const DARK := Color("#9a8668")
const BED := Color("#aa906c")
const TOP := Color("#bd9f75")
const SHADE := Color("#617253")
const LEAF := Color("#85906b")

func _ready() -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_smooth_group(-1)
	var outer: Array[Vector3] = [
		Vector3(-5.07,0.02,8.36), Vector3(-4.68,0.14,8.00), Vector3(-4.37,0.225,7.91),
		Vector3(-4.09,0.12,8.06), Vector3(-3.78,0.19,7.98), Vector3(-3.49,0.26,7.91),
		Vector3(-3.11,0.14,8.12), Vector3(-2.94,0.07,8.23), Vector3(-2.73,0.17,8.22),
		Vector3(-2.42,0.12,8.49), Vector3(-2.18,0.07,8.81), Vector3(-2.10,0.015,9.17)
	]
	var inner: Array[Vector3] = [
		Vector3(-5.31,0.02,9.76), Vector3(-4.84,0.13,9.49), Vector3(-4.58,0.16,9.38),
		Vector3(-4.23,0.18,9.40), Vector3(-4.04,0.24,9.29), Vector3(-3.74,0.29,9.36),
		Vector3(-3.56,0.18,9.57), Vector3(-3.26,0.27,9.52), Vector3(-2.95,0.19,9.70),
		Vector3(-2.73,0.09,9.96), Vector3(-2.52,0.020,10.22)
	]
	_shelf(mesh, outer, 0.79, 0.35)
	_shelf(mesh, inner, 0.72, -0.40)
	_rock(mesh, Vector2(-4.93,8.58), Vector2(0.59,0.35), 0.54, 0.79)
	_rock(mesh, Vector2(-4.52,8.71), Vector2(0.42,0.31), 0.37, 1.65)
	_rock(mesh, Vector2(-3.03,9.50), Vector2(0.30,0.37), 0.30, 2.45)
	# Only two rooted, asymmetric shrub groups: a lower accent and an upper anchor.
	_shrub(mesh, Vector2(-4.56,8.89), 0.78, 0.64)
	_shrub(mesh, Vector2(-4.27,10.15), 0.94, 1.86)
	mesh.generate_normals()
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.roughness = 0.94
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	var piece := MeshInstance3D.new()
	piece.mesh = mesh.commit()
	piece.material_override = finish
	add_child(piece)

func _shelf(mesh: SurfaceTool, anchors: Array[Vector3], bury: float, phase: float) -> void:
	var rows: Array[PackedVector3Array] = []
	for i in anchors.size():
		var anchor := anchors[i]
		var at := Vector2(anchor.x, anchor.z)
		var crest := at + Vector2(-0.068 - sin(float(i) * 2.3 + phase) * 0.06, 0.29 + 0.035 * cos(float(i) * 1.65 + phase))
		var back := crest + Vector2(-0.17, bury + 0.21 * sin(float(i) * 1.8))
		rows.append(PackedVector3Array([
			_at(at, -0.057), _at(at.lerp(crest, 0.30), anchor.y * 0.22),
			_at(at.lerp(crest, 0.64), anchor.y * 0.56 + 0.014), _at(crest, anchor.y),
			_at(crest.lerp(back, 0.54), anchor.y * 0.50), _at(back, -0.027),
		]))
	for i in range(rows.size() - 1):
		var a := rows[i]
		var b := rows[i + 1]
		for j in 5:
			var color: Color = [DARK, TOP.darkened(0.05), BED, TOP, TOP.lightened(0.04)][j]
			var shift := 0.12 + 0.10 * sin(float(i) * 2.85 + phase)
			color = color.lerp(DARK, shift)
			_tri(mesh, a[j], b[j], a[j+1], color)
			_tri(mesh, a[j+1], b[j], b[j+1], color.lightened(0.037))

func _rock(mesh: SurfaceTool, at: Vector2, width: Vector2, rise: float, yaw: float) -> void:
	var rim := PackedVector2Array([Vector2(-1,-.38),Vector2(-.61,-.88),Vector2(.15,-.93),
		Vector2(.89,-.59),Vector2(.82,.47),Vector2(.10,.82),Vector2(-.76,.70)])
	var front := PackedVector3Array()
	var top := PackedVector3Array()
	for i in rim.size():
		var offset := (rim[i] * width).rotated(yaw)
		front.append(_at(at + offset, -0.05))
		top.append(_at(at + offset * 0.62, rise * (0.63 + 0.18 * cos(float(i) * 2.51 + yaw))))
	var tip := _at(at + Vector2(-0.12,0.04), rise)
	for i in rim.size():
		var j := (i + 1) % rim.size()
		_tri(mesh,front[i],front[j],top[i], DARK.lerp(BED, 0.49))
		_tri(mesh,front[j],top[j],top[i], BED)
		_tri(mesh,top[i],top[j],tip, TOP.lerp(BED, 0.08 + 0.10 * float(i % 3)))

func _shrub(mesh: SurfaceTool, at: Vector2, size: float, turn: float) -> void:
	var root := _at(at, 0.01)
	for i in 12:
		var angle := turn + float(i) * 2.39996
		var forward := Vector3(cos(angle),0,sin(angle))
		var across := Vector3(-forward.z,0,forward.x)
		var variation := (0.54 + 0.42 * sin(float(i) * 8.13) * sin(float(i) * 8.13)) * size
		var mid := root + forward * variation * 0.26 + Vector3.UP * variation * 0.34
		var tip := root + forward * variation * 0.49 + Vector3.UP * variation * 0.46
		var keel := mid + Vector3.UP * 0.025
		for side: int in [-1,1]:
			var edge := mid + across * variation * float(side) * 0.12
			var color := SHADE.lerp(LEAF, 0.38 if side < 0 else 0.73)
			_tri(mesh, root, keel, edge, color.darkened(0.10))
			_tri(mesh, edge, keel, tip, color)

func _at(at: Vector2, offset: float) -> Vector3:
	return Vector3(at.x, (float(height_at.call(at)) if height_at.is_valid() else 0.0) + offset, at.y)

func _tri(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	mesh.set_color(color)
	mesh.add_vertex(a)
	mesh.add_vertex(b)
	mesh.add_vertex(c)
