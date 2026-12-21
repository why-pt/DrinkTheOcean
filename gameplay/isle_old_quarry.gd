extends RefCounted
## A small, abandoned stonecutters' bench; scenery only, never covers the main trail.
const CENTER := Vector2(-18.0, 46.6)
const STONE = preload("res://gameplay/coast_surface_stone.gdshader")
const QUARTZ := Color("#a49f91")
const SHALE := Color("#817f74")
const BASALT := Color("#615f56")

static func populate(parent: Node3D, height_at: Callable) -> Node3D:
	var old := parent.get_node_or_null("OldQuarry") as Node3D
	if old != null:
		return old
	if not height_at.is_valid():
		return null
	var root := Node3D.new()
	root.name = "OldQuarry"
	parent.add_child(root)
	var stone_finish := ShaderMaterial.new()
	stone_finish.shader = STONE
	stone_finish.set_shader_parameter("vertex_tint", true)
	var stones := SurfaceTool.new()
	stones.begin(Mesh.PRIMITIVE_TRIANGLES)
	stones.set_smooth_group(-1)
	# Tilted, joined quarry bedding, low in the east and broken high in the west.
	# Every base meets the sampled terrain; the southeast mouth deliberately stays empty.
	var bed: Array[Vector4] = [
		Vector4(-2.00,1.30,1.16,0.65), Vector4(-0.88,1.59,1.18,0.75),
		Vector4(0.27,1.52,1.15,0.62), Vector4(1.43,1.44,1.17,0.42),
		Vector4(-2.43,0.44,0.70,0.44), Vector4(-2.61,-0.24,0.61,0.31),
	]
	for i in bed.size():
		var entry := bed[i]
		var at := _ground(Vector2(entry.x, entry.y), height_at)
		var lower := SHALE.lerp(QUARTZ, 0.19 + 0.06 * (i % 3))
		_rock(stones, at, Vector3(entry.z, entry.w, 0.81), -0.035 * i, lower, 101 + i * 19)
		if i <= 3:
			var ledge_y := entry.w * 0.73
			_rock(stones, at + Vector3(0.052, ledge_y, 0.129), Vector3(entry.z * 0.89, entry.w * 0.64, 0.64),
				0.035 * i, lower.lightened(0.09), 135 + i * 11)
		if i < 2:
			_rock(stones, at + Vector3(0.087, entry.w * 1.15, 0.26), Vector3(entry.z * 0.78, entry.w * 0.49, 0.57),
				-0.11, lower.lightened(0.16), 139 + i * 13)
	# A waist-low dressed slab marks a rest point, set back from the open way in.
	var bench := _ground(Vector2(-1.64, -0.06), height_at)
	_rock(stones, bench + Vector3(-0.51, 0, 0.0), Vector3(0.38,0.39,0.44), 0.08, SHALE, 84)
	_rock(stones, bench + Vector3(0.51, -0.068, 0.0), Vector3(0.38,0.46,0.44), 0.08, SHALE, 92)
	_rock(stones, bench + Vector3(0,0.34,0), Vector3(1.51,0.17,0.54), 0.04, QUARTZ, 76)
	# Discarded millstone: the incomplete arc and keyed center retain the story without a prop marker.
	var disk := _ground(Vector2(1.45, 0.56), height_at)
	_millstone(stones, disk + Vector3(0,0.36,0), 0.58, 0.17, -0.75, 4.86)
	_rock(stones, disk + Vector3(0.04,0.01,0.18), Vector3(0.83,0.26,0.52), 0.21, BASALT.lerp(SHALE,0.44), 151)
	# Angular spoil chips are clustered on the edge, never in the walk-up.
	var random := RandomNumberGenerator.new()
	random.seed = 923018
	for i in 22:
		var offset := Vector2(random.randf_range(-2.56, 2.45), random.randf_range(-1.66, 2.19))
		if absf(offset.x) < 0.9 and offset.y < 1.25:
			continue
		var size := random.randf_range(0.12,0.36)
		_rock(stones, _ground(offset, height_at), Vector3(size,size*0.52,size*0.74),
			random.randf_range(-PI,PI), SHALE.lerp(QUARTZ,random.randf_range(0.11,0.50)), 203 + i * 3)
	stones.generate_normals()
	_place(root, "QuarryStoneMesh", stones.commit(), stone_finish)

	var greens := SurfaceTool.new()
	greens.begin(Mesh.PRIMITIVE_TRIANGLES)
	greens.set_smooth_group(0)
	for i in 17:
		var angle := random.randf_range(0.0, PI)
		var offset := Vector2(cos(angle) * random.randf_range(1.85, 2.56), sin(angle) * random.randf_range(1.52, 2.40) - 0.21)
		var h := 0.0 if i % 4 != 0 else random.randf_range(0.10, 0.28)
		_tuft(greens, _ground(offset, height_at) + Vector3.UP * h, random)
	for offset: Vector2 in [Vector2(-2.22,-1.2),Vector2(2.31,-0.88),Vector2(-2.65,-0.53)]:
		_tuft(greens, _ground(offset, height_at), random)
	greens.generate_normals()
	var plant := StandardMaterial3D.new()
	plant.roughness = 0.87
	plant.vertex_color_use_as_albedo = true
	plant.cull_mode = BaseMaterial3D.CULL_DISABLED
	_place(root, "CrevicePlants", greens.commit(), plant)
	return root

static func _ground(offset: Vector2, height_at: Callable) -> Vector3:
	var at := CENTER + offset
	return Vector3(at.x, float(height_at.call(at)), at.y)

static func _rock(st: SurfaceTool, at: Vector3, size: Vector3, angle: float, color: Color, seed: int) -> void:
	var local := RandomNumberGenerator.new()
	local.seed = seed
	var outline := PackedVector2Array([
		Vector2(-0.49,-0.27),Vector2(-0.33,-0.52),Vector2(0.36,-0.47),Vector2(0.51,-0.29),
		Vector2(0.47,0.34),Vector2(0.25,0.48),Vector2(-0.34,0.48),Vector2(-0.54,0.24)])
	var rings: Array[PackedVector3Array] = []
	for row in 4:
		var ring := PackedVector3Array()
		for coord in outline:
			var scale_at: float = [0.87,1.0,0.96,0.72][row]
			var p := coord * scale_at + Vector2(local.randf_range(-0.07,0.07),local.randf_range(-0.06,0.06))
			p = Vector2(p.x*size.x,p.y*size.z).rotated(angle)
			var normalized_y: float = [-0.11,0.18,0.76,1.00][row]
			var y := (normalized_y + local.randf_range(-0.07,0.065)) * size.y
			ring.append(at + Vector3(p.x,y,p.y))
		rings.append(ring)
	for row in 3:
		for i in outline.size():
			var j := (i+1) % outline.size()
			var hue := color.darkened(0.13 if row == 0 else 0.027).lightened((i % 3) * 0.018)
			if row == 2 and (seed + i) % 4 == 0:
				hue = hue.lerp(Color("#647151"),0.25)
			_tri(st,rings[row][i],rings[row][j],rings[row+1][i],hue)
			_tri(st,rings[row][j],rings[row+1][j],rings[row+1][i],hue)
	var center := at + Vector3.UP * size.y * 0.98
	for i in outline.size():
		_tri(st,center,rings[3][i],rings[3][(i+1)%outline.size()],color.lightened(0.046))

static func _millstone(st: SurfaceTool, at: Vector3, radius: float, depth: float, start: float, sweep: float) -> void:
	var pose := Basis(Vector3(0.94,0.07,0.31).normalized(), -0.83)
	var layers := PackedFloat32Array([-0.5,-0.30,0.29,0.50])
	var rings: Array[PackedVector3Array] = []
	for row in 8:
		var outer := row < 4
		var at_row := row % 4
		var band := PackedVector3Array()
		for j in 35:
			var theta := start + sweep * float(j)/34.0
			var basic := radius * (1.0 if outer else 0.291)
			var bevel := (0.945 if outer else 1.11) if at_row == 0 or at_row == 3 else 1.0
			var wobble := 1.0 + 0.014*cos(theta*11.0+1.4) + 0.024*sin(theta*5.0)
			var r := basic * bevel * wobble
			band.append(at + pose * Vector3(cos(theta)*r, layers[at_row]*depth, sin(theta)*r))
		rings.append(band)
	for k in 34:
		for row in 3:
			_quad(st,rings[row][k],rings[row+1][k],rings[row][k+1],rings[row+1][k+1],SHALE.darkened(0.097))
			_quad(st,rings[row+4][k+1],rings[row+5][k+1],rings[row+4][k],rings[row+5][k],BASALT)
		_quad(st,rings[3][k],rings[7][k],rings[3][k+1],rings[7][k+1],QUARTZ.darkened(0.05))
		_quad(st,rings[0][k+1],rings[4][k+1],rings[0][k],rings[4][k],SHALE)
	for j: int in [0,34]:
		if j == 0:
			_quad(st,rings[0][j],rings[4][j],rings[3][j],rings[7][j],QUARTZ)
		else:
			_quad(st,rings[4][j],rings[0][j],rings[7][j],rings[3][j],QUARTZ)

static func _tuft(st: SurfaceTool, at: Vector3, rng: RandomNumberGenerator) -> void:
	for i in 8:
		var angle := float(i)*2.399 + rng.randf_range(-0.24,0.24)
		var ahead := Vector3(cos(angle),0,sin(angle))
		var across := ahead.cross(Vector3.UP)
		var length := rng.randf_range(0.105,0.275)
		var w := length * rng.randf_range(0.07,0.14)
		var base := at + ahead*0.015 - Vector3.UP * 0.021
		var middle := at + ahead*length*0.44 + Vector3.UP*length*0.78
		var tip := at + ahead*length*0.95 + Vector3.UP*length*0.98
		var hue := Color("#68764b").lerp(Color("#9a9d57"),rng.randf_range(0.0,0.49))
		_tri(st,base,middle-across*w,middle+across*w,hue.darkened(0.23))
		_tri(st,middle+across*w,middle-across*w,tip,hue)

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, hue: Color) -> void:
	for p in [a,b,c]:
		st.set_color(hue)
		st.add_vertex(p)

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, hue: Color) -> void:
	_tri(st,a,c,b,hue)
	_tri(st,c,d,b,hue)

static func _place(parent: Node3D, title: String, mesh: Mesh, finish: Material) -> void:
	var model := MeshInstance3D.new()
	model.name = title
	model.mesh = mesh
	model.material_override = finish
	parent.add_child(model)
