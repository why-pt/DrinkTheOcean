extends Node3D
## Cosmetic wrack line, independent of the existing shells, rockpool, coral and wreck crate.
## Pass the actual surface height, including the +0.045 m top of the water plane.
## Positions and water height are relative to the island's coordinate system.

const OpenMap = preload("res://gameplay/open_map.gd")
const SITES: Array[Vector2] = [Vector2(0.82, -4.65), Vector2(18.0, 5.25)]
var _patches: Array[Node3D] = []
var _emergence_y: Array[float] = []
var _water_y := -0.245
var _kelp := _pigment("#587b64", 0.85)
var _kelp_dark := _pigment("#3b665f", 0.81)
var _stones := _pigment("#748888", 0.89)

func _ready() -> void:
	for i in SITES.size():
		var at := SITES[i]
		var patch := Node3D.new()
		patch.name = &"NorthernWrack" if i == 0 else &"EasternWrack"
		add_child(patch)
		patch.position = Vector3(at.x, _bank_y(at), at.y)
		_patches.append(patch)
		var heading := 0.16 if i == 0 else PI * 0.51
		_build_patch(patch, at, heading, i)
		_emergence_y.append(patch.position.y + 0.027)
	set_water_surface_y(_water_y)

func set_water_surface_y(height_y: float) -> void:
	_water_y = height_y
	for i in _patches.size():
		if i < _emergence_y.size():
			_patches[i].visible = height_y <= _emergence_y[i]

func _bank_y(at: Vector2) -> float:
	return OpenMap.ground_y(at)

func _build_patch(parent: Node3D, at: Vector2, heading: float, seed: int) -> void:
	var landward := Vector2(-sin(heading), cos(heading))
	var sideways := Vector2(cos(heading), sin(heading))
	var stones := SurfaceTool.new()
	stones.begin(Mesh.PRIMITIVE_TRIANGLES)
	stones.set_material(_stones)
	var fronds := SurfaceTool.new()
	fronds.begin(Mesh.PRIMITIVE_TRIANGLES)
	fronds.set_material(_kelp)
	var dark_fronds := SurfaceTool.new()
	dark_fronds.begin(Mesh.PRIMITIVE_TRIANGLES)
	dark_fronds.set_material(_kelp_dark)
	for i in 6:
		var noise := sin((i + 1 + seed * 8) * 2.638)
		var offset := sideways * ((i - 2.5) * 0.17) + landward * (noise * 0.085)
		var origin := Vector3(offset.x, _bank_y(at + offset) - parent.position.y, offset.y)
		_stone(stones, origin, 0.049 + absf(noise) * 0.037, 0.033 + absf(noise) * 0.029, noise)
		for j in 2:
			var direction := sideways.rotated(0.52 * j + noise * 0.84 + i * 0.18)
			_frond(fronds if (i + j) % 3 != 0 else dark_fronds, at, origin, parent.position.y,
				direction, 0.17 + absf(noise) * 0.15 + j * 0.047, 0.021 + j * 0.008)
	_mesh(parent, stones)
	_mesh(parent, fronds)
	_mesh(parent, dark_fronds)

func _stone(surface: SurfaceTool, at: Vector3, width: float, rise: float, phase: float) -> void:
	const SIDES := 5
	var top := at + Vector3(width * 0.18, rise, -width * 0.13)
	for side in SIDES:
		var a := TAU * float(side) / SIDES + phase
		var b := TAU * float(side + 1) / SIDES + phase
		var pa := at + Vector3(cos(a) * width, -0.008, sin(a) * width * 0.76)
		var pb := at + Vector3(cos(b) * width, -0.008, sin(b) * width * 0.76)
		_triangle(surface, pa, pb, top)

func _frond(surface: SurfaceTool, at: Vector2, origin: Vector3, root_y: float, direction: Vector2, length: float, width: float) -> void:
	var across := direction.orthogonal()
	var left_old := origin
	var right_old := origin
	for step in range(1, 7):
		var mix_t := float(step) / 6.0
		var center := Vector2(origin.x, origin.z) + direction * length * mix_t + across * sin(mix_t * 4.7) * 0.044
		var side := across * width * sin(mix_t * PI) * (0.77 + 0.23 * cos(mix_t * TAU * 2.0))
		var y := _bank_y(at + center) - root_y + 0.012 + sin(mix_t * PI) * 0.037
		var l := Vector3(center.x - side.x, y - 0.004, center.y - side.y)
		var r := Vector3(center.x + side.x, y + 0.005, center.y + side.y)
		if step > 1:
			_triangle(surface, left_old, right_old, r)
		_triangle(surface, left_old, r, l)
		left_old = l
		right_old = r

func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)

func _mesh(parent: Node3D, surface: SurfaceTool) -> void:
	surface.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = surface.commit()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

func _pigment(hex: String, roughness: float) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = Color(hex)
	finish.roughness = roughness
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	return finish
