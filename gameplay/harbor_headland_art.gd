extends Node3D
## Western rocks beyond the beacon pedestal. Keep the sandy eastern approach clear.
## Set height_at: Callable(Vector2) -> float before add_child() on an identity parent.

var height_at := Callable()
const DARK := Color("#6a6561")
const BED := Color("#917b68")
const TOP := Color("#b09a80")
const CRUST := Color("#a49b88")

func _ready() -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_smooth_group(-1)
	# Long fractured flank backed by two differently rotated masses, not radial tiers.
	_slab(mesh, Vector2(-16.68,-3.95), Vector2(1.02,1.48), 1.15, -0.41, 0)
	_slab(mesh, Vector2(-16.18,-4.88), Vector2(0.91,1.37), 1.48, 0.44, 1)
	_slab(mesh, Vector2(-15.27,-5.49), Vector2(1.24,0.93), 1.14, 0.30, 2)
	_slab(mesh, Vector2(-14.11,-5.32), Vector2(0.94,0.72), 0.82, -0.64, 0)
	_slab(mesh, Vector2(-17.67,-3.63), Vector2(0.61,0.91), 0.66, 0.08, 2)
	_slab(mesh, Vector2(-17.16,-2.62), Vector2(0.59,0.77), 0.51, 0.56, 1)
	# Apron: each slab is grounded independently rather than hung off the feature.
	_slab(mesh, Vector2(-16.65,-2.26), Vector2(0.44,0.35), 0.42, -0.40, 0)
	_slab(mesh, Vector2(-17.62,-2.47), Vector2(0.29,0.51), 0.33, 2.10, 2)
	_slab(mesh, Vector2(-13.65,-4.58), Vector2(0.32,0.39), 0.29, -1.32, 1)
	_slab(mesh, Vector2(-15.86,-6.46), Vector2(0.44,0.28), 0.39, 0.70, 0)
	_slab(mesh, Vector2(-17.57,-4.72), Vector2(0.32,0.41), 0.36, 1.72, 1)
	mesh.generate_normals()
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://gameplay/coast_surface_stone.gdshader")
	finish.set_shader_parameter("vertex_tint", true)
	var display := MeshInstance3D.new()
	display.mesh = mesh.commit()
	display.material_override = finish
	add_child(display)

func _slab(mesh: SurfaceTool, center: Vector2, width: Vector2, height: float, yaw: float, cut: int) -> void:
	var outline: Array[Vector2]
	match cut:
		0: outline = [Vector2(-1,-0.36), Vector2(-0.74,-0.86), Vector2(0.24,-1.0), Vector2(0.75,-0.59), Vector2(1,0.25), Vector2(0.39,0.87), Vector2(-0.49,0.83), Vector2(-0.90,0.46)]
		1: outline = [Vector2(-0.88,-0.51), Vector2(-0.39,-0.94), Vector2(0.56,-0.83), Vector2(0.93,-0.18), Vector2(0.84,0.57), Vector2(0.35,0.98), Vector2(-0.66,0.63)]
		_: outline = [Vector2(-0.92,-0.24), Vector2(-0.76,-0.62), Vector2(0.14,-0.86), Vector2(0.79,-0.46), Vector2(0.92,0.04), Vector2(0.57,0.69), Vector2(-0.01,0.95), Vector2(-0.66,0.77), Vector2(-0.89,0.35)]
	var rings: Array[PackedVector3Array] = []
	var top_y := _ground(center)
	for k in 5:
		var row := PackedVector3Array()
		for i in outline.size():
			var q: Vector2 = outline[i]
			var offset := q * width
			var vertical := offset.x * 0.14 - offset.y * 0.15
			var shelf_bias := sin(float(i) * 2.93 + float(cut) * 1.43) * 0.086
			var shrink: float = [1.0, 0.94, 0.80, 0.73, 0.53][k]
			var forward: float = [0.0, 0.02, -0.08, -0.18, -0.27][k]
			var at := center + (offset * shrink + Vector2(forward, -forward * 0.55) * width).rotated(yaw)
			var level: float = [-0.20, 0.20, 0.59, 0.65, 1.0][k]
			var h := top_y + height * (level + shelf_bias) + vertical
			if k == 0:
				h = _ground(at) - 0.16
			row.append(Vector3(at.x,h,at.y))
		rings.append(row)
	for k in 4:
		var first := rings[k]
		var second := rings[k + 1]
		for i in outline.size():
			var j := (i + 1) % outline.size()
			var pigment: Color = [DARK, BED, CRUST, TOP][k]
			var t := 0.12 + 0.10 * sin(float(i) * 4.13 + yaw * 2.1 + float(k))
			pigment = pigment.lerp(DARK, t)
			_tri(mesh, first[i], first[j], second[i], pigment)
			_tri(mesh, first[j], second[j], second[i], pigment.lightened(0.032))
	var top := rings.back() as PackedVector3Array
	var crest := center + Vector2(-0.22,0.06).rotated(yaw)
	for i in outline.size():
		_tri(mesh, top[i], top[(i + 1) % outline.size()],
			Vector3(crest.x,top_y + 1.04 * height,crest.y), TOP.lerp(CRUST, float((i + cut) % 4) * 0.16))

func _ground(at: Vector2) -> float:
	return float(height_at.call(at)) if height_at.is_valid() else 0.0

func _tri(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, pigment: Color) -> void:
	mesh.set_color(pigment)
	mesh.add_vertex(a)
	mesh.add_vertex(b)
	mesh.add_vertex(c)
