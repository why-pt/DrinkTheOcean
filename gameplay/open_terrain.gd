extends Node3D
const World = preload("res://gameplay/open_map.gd")
const COLUMNS := 384
const ROWS := 400
const CHUNK := 32

func build(surface: Material) -> void:
	# Keep ~40cm terrain resolution at the starter shore, while frustum culling
	# the extended terrain in 12.6m tiles. Shared heights/normals seal chunk seams.
	var count := (COLUMNS + 1) * (ROWS + 1)
	var elevations := PackedFloat32Array()
	elevations.resize(count)
	var step := (World.VIEW_MAX - World.VIEW_MIN) / Vector2(COLUMNS, ROWS)
	for row in ROWS + 1:
		var z := World.VIEW_MIN.y + float(row) * step.y
		for col in COLUMNS + 1:
			var point := Vector2(World.VIEW_MIN.x + float(col) * step.x, z)
			var distance := World.visual_distance(point)
			# Exact coast at the exposed waterline prevents apparent beach/nav seams.
			if absf(distance) < 3.40:
				distance = World.coast_distance(point)
			elevations[row * (COLUMNS + 1) + col] = World.terrain_height(point, distance)
	for row in range(0, ROWS, CHUNK):
		for col in range(0, COLUMNS, CHUNK):
			_chunk(surface, elevations, step, col, row, mini(CHUNK, COLUMNS - col), mini(CHUNK, ROWS - row))

func _chunk(surface: Material, elevations: PackedFloat32Array, step: Vector2,
		left: int, top: int, across: int, down: int) -> void:
	var stride := COLUMNS + 1
	var inner_stride := across + 1
	var n := inner_stride * (down + 1)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var triangles := PackedInt32Array()
	points.resize(n)
	normals.resize(n)
	uv.resize(n)
	triangles.resize(across * down * 6)
	for y in range(down + 1):
		var row := top + y
		for x in range(across + 1):
			var col := left + x
			var i := y * inner_stride + x
			var index := row * stride + col
			points[i] = Vector3(World.VIEW_MIN.x + float(col) * step.x,
				elevations[index], World.VIEW_MIN.y + float(row) * step.y)
			var h_l := elevations[index - (1 if col > 0 else 0)]
			var h_r := elevations[index + (1 if col < COLUMNS else 0)]
			var h_t := elevations[index - (stride if row > 0 else 0)]
			var h_b := elevations[index + (stride if row < ROWS else 0)]
			normals[i] = Vector3((h_l - h_r) / (step.x * 2.0), 1.0,
				(h_t - h_b) / (step.y * 2.0)).normalized()
			uv[i] = Vector2(float(col) / COLUMNS, float(row) / ROWS)
			if x < across and y < down:
				var j := (y * across + x) * 6
				var next := i + inner_stride
				triangles[j] = i
				triangles[j + 1] = i + 1
				triangles[j + 2] = next + 1
				triangles[j + 3] = i
				triangles[j + 4] = next + 1
				triangles[j + 5] = next
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_INDEX] = triangles
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	var land := MeshInstance3D.new()
	land.mesh = mesh
	land.material_override = surface
	land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(land)
