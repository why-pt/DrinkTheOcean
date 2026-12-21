extends Node3D
## Standalone replacement for only the decorative _ball rocks/shells.
## Add under TradeIsland without a transform. Old X/Z centers and exclusions
## are retained; planted vegetation, routes and rainfall/tide are independent.

const SANDSTONE := Color("#a18a70")
const SLATE := Color("#77706b")
const SHELL_CREAM := Color("#e8cca7")
const SHELL_CORAL := Color("#c78376")
const STONE_CENTER_COUNT := 39
const BEACH_CENTER_COUNT := 14
var _builder: SurfaceTool
var _hero: SurfaceTool

func _ready() -> void:
	_builder = SurfaceTool.new()
	_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	_hero = SurfaceTool.new()
	_hero.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in STONE_CENTER_COUNT:
		var x := sin(float(i) * 8.25) * 5.24
		var z := cos(float(i) * 5.72) * 3.18
		if absf(x) < 3.9 and absf(z) < 2.77:
			continue
		var radius := 0.085 + float(i % 5) * 0.064
		_stone(Vector3(x, _ground(x, z), z), radius, 170 + i * 413, i % 2 == 0)
	for i in BEACH_CENTER_COUNT:
		var x := -2.02 + float(i) * 0.24
		var z := -3.12 + sin(float(i) * 2.1) * 0.16
		var radius := 0.036 + float(i % 3) * 0.008
		var center := Vector3(x, _ground(x, z), z)
		if i % 3 == 0:
			_shell(center, 0.061 + float(i % 4) * 0.005, float(i) * 2.32, i % 2 == 0)
		else:
			_stone(center, radius, 771 + i * 143, true)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.88
	var combined := MeshInstance3D.new()
	combined.mesh = _builder.commit()
	combined.material_override = material
	add_child(combined)
	var hero := MeshInstance3D.new()
	hero.name = "RoundedCoastStones"
	hero.mesh = _hero.commit()
	var stone_shader := load("res://gameplay/coast_surface_stone.gdshader") as Shader
	if stone_shader != null:
		var finish := ShaderMaterial.new()
		finish.shader = stone_shader
		finish.set_shader_parameter("vertex_tint", true)
		hero.material_override = finish
	else:
		hero.material_override = material
	add_child(hero)
	_builder = null
	_hero = null

func _ground(x: float, z: float) -> float:
	var p := Vector2(absf(x) - 4.48, absf(z - 0.10) - 2.46)
	var outside := p.max(Vector2.ZERO).length() + minf(maxf(p.x, p.y), 0.0) - 1.22
	return -0.31 * maxf(outside, 0.0)

func _stone(center: Vector3, radius: float, seed_value: int, warm: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var yaw := rng.randf_range(0.0, TAU)
	var sides := rng.randi_range(7, 8)
	var slope := rng.randf_range(-0.15, 0.15)
	var shape := Vector3(radius * rng.randf_range(0.95, 1.24), radius * rng.randf_range(0.45, 0.78), radius * rng.randf_range(0.70, 0.91))
	var rings: Array[PackedVector3Array] = []
	var angles := PackedFloat32Array()
	var edges := PackedFloat32Array()
	for i in sides:
		angles.append(TAU * float(i) / float(sides) + rng.randf_range(-0.10, 0.10))
		edges.append(rng.randf_range(0.82, 1.0))
	var levels := [-0.29, 0.14, 0.55, 0.95]
	var widths := [0.76, 1.0, 0.86, 0.57]
	for j in levels.size():
		var ring := PackedVector3Array()
		for i in sides:
			var a := angles[i]
			var local := Vector3(cos(a) * shape.x * edges[i] * widths[j], shape.y * levels[j], sin(a) * shape.z * edges[i] * widths[j])
			local.y += local.x * slope + shape.y * 0.09 * sin(a * 2.0 + j)
			local.x += shape.x * 0.11 * float(j) / 4.0
			ring.append(center + local.rotated(Vector3.UP, yaw))
		rings.append(ring)
	var base := SANDSTONE if warm else SLATE
	if radius >= 0.145:
		_rounded(rings, center, shape, base, yaw, slope)
		return
	for j in range(rings.size() - 1):
		for i in sides:
			var k := (i + 1) % sides
			var color := base.lightened(0.035 * j + maxf(0.0, 0.075 * cos(angles[i] * 2.0)))
			if j == (1 if warm else 2):
				color = color.darkened(0.17)
			_triangle(rings[j][i], rings[j][k], rings[j + 1][k], color, 0.17, center, shape)
			_triangle(rings[j][i], rings[j + 1][k], rings[j + 1][i], color.lightened(0.025), 0.17, center, shape)
	var top := center + Vector3(0, shape.y * 0.96, 0)
	for i in sides:
		_triangle(top, rings[3][i], rings[3][(i + 1) % sides], base.lightened(0.15), 0.19, center, shape)

# Two angular subdivisions and two rows between original control rings.
# Existing corners are retained and refined samples cannot exceed original bounds.
func _rounded(rings: Array[PackedVector3Array], center: Vector3, extent: Vector3, pigment: Color, yaw: float, slope: float) -> void:
	var around := rings[0].size()
	var cols := around * 2
	var rows := 6
	var lower := rings[0][0]
	var upper := lower
	var cap := center + Vector3.UP * extent.y * 0.96
	for ring in rings:
		for p in ring:
			lower = lower.min(p)
			upper = upper.max(p)
	lower = lower.min(cap)
	upper = upper.max(cap)
	var samples: Array[PackedVector3Array] = []
	for row in range(rows + 3):
		var path := float(mini(row, rows)) / 2.0
		var m := mini(floori(path), 2)
		var t := path - float(m)
		var ring := PackedVector3Array()
		for col in cols:
			var a := col / 2
			var azimuth_weight := float(col % 2) / 2.0
			var p0 := _wrap_sample(rings[maxi(0, m - 1)], a, azimuth_weight)
			var p1 := _wrap_sample(rings[m], a, azimuth_weight)
			var p2 := _wrap_sample(rings[m + 1], a, azimuth_weight)
			var p3 := _wrap_sample(rings[mini(3, m + 2)], a, azimuth_weight)
			var p := p1.cubic_interpolate(p2, p0, p3, t)
			if row > rows:
				var inward := float(row - rows) / 3.0
				p = p.lerp(cap, inward)
				p.y += extent.y * 0.055 * sin(inward * PI)
			ring.append(p.clamp(lower, upper))
		samples.append(ring)
	for row in range(samples.size() - 1):
		for col in cols:
			var next := (col + 1) % cols
			_soft_triangle(samples[row][col], samples[row][next], samples[row + 1][next], center, extent, pigment, yaw, slope)
			_soft_triangle(samples[row][col], samples[row + 1][next], samples[row + 1][col], center, extent, pigment, yaw, slope)
	for col in cols:
		_soft_triangle(cap, samples.back()[col], samples.back()[(col + 1) % cols], center, extent, pigment, yaw, slope)

func _wrap_sample(ring: PackedVector3Array, i: int, t: float) -> Vector3:
	var sides := ring.size()
	return ring[i].cubic_interpolate(ring[(i + 1) % sides], ring[posmod(i - 1, sides)], ring[(i + 2) % sides], t)

func _soft_triangle(a: Vector3, b: Vector3, c: Vector3, center: Vector3, extent: Vector3, pigment: Color, yaw: float, slope: float) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var voxel := extent.max(Vector3.ONE * 0.001)
	for vertex: Vector3 in [a, b, c]:
		var local := (vertex - center).rotated(Vector3.UP, -yaw)
		var height := clampf(local.y / voxel.y, 0.0, 1.0)
		var blend := (0.50 + 0.50 * cos(local.x * 17.0 + local.z * 11.0 + height * 2.5)) * 0.065
		var gradient := pigment.lightened(height * 0.12 + blend)
		var seam := local.y / voxel.y - 0.48 - 0.28 * local.x / voxel.x
		seam += 0.14 * sin(local.z / voxel.z * 3.4 + yaw)
		var mineral := (1.0 - smoothstep(0.053, 0.21, absf(seam))) * (0.50 + 0.50 * cos(local.z * 9.0 + yaw))
		gradient = gradient.darkened(mineral * 0.14)
		var upright := Vector3(local.x / (voxel.x * voxel.x), (local.y - local.x * slope) / (voxel.y * voxel.y), local.z / (voxel.z * voxel.z))
		var soft := upright.rotated(Vector3.UP, yaw).normalized()
		var final_normal := soft.lerp(normal, 0.19).normalized()
		_hero.set_normal(final_normal if final_normal.length_squared() > 0.0001 else Vector3.UP)
		_hero.set_color(gradient)
		_hero.add_vertex(vertex)

func _shell(center: Vector3, radius: float, yaw: float, coral: bool) -> void:
	var pigment := SHELL_CORAL if coral else SHELL_CREAM
	var rib_count := 7
	var end := PackedVector3Array()
	var ridge := PackedVector3Array()
	var hinge := center + Vector3(0, 0.004, radius * -0.38).rotated(Vector3.UP, yaw)
	for i in range(rib_count * 2 + 1):
		var theta := lerpf(-1.02, 1.02, float(i) / float(rib_count * 2))
		var rib := 1.0 if i % 2 == 0 else 0.0
		var edge := Vector3(sin(theta) * radius * (0.90 + 0.065 * rib),
			0.004 + rib * 0.005, cos(theta) * radius * (0.70 + rib * 0.055))
		var peel := edge * 0.58
		peel.y = (sin(PI * (float(i) + 1.0) / float(rib_count * 2 + 2)) * 0.018) + 0.004 + rib * 0.008
		end.append(center + edge.rotated(Vector3.UP, yaw))
		ridge.append(center + peel.rotated(Vector3.UP, yaw))
	for i in range(end.size() - 1):
		var pink := pigment.lerp(SHELL_CORAL, 0.15 if i % 2 == 0 else 0.32)
		var gold := pigment.lerp(SHELL_CREAM, 0.23 + float(i % 2) * 0.17)
		_triangle(hinge, ridge[i + 1], ridge[i], pink, 0.10, center, Vector3.ONE)
		_triangle(ridge[i], ridge[i + 1], end[i + 1], gold, 0.06, center, Vector3.ONE)
		_triangle(ridge[i], end[i + 1], end[i], gold.lightened(0.10), 0.06, center, Vector3.ONE)
		# Fine thickness at the sand line: no hovering shell silhouette.
		_triangle(end[i], end[i + 1], end[i] - Vector3.UP * 0.008, pigment.darkened(0.18), 0.0, center, Vector3.ONE)
		_triangle(end[i + 1], end[i + 1] - Vector3.UP * 0.008, end[i] - Vector3.UP * 0.008, pigment.darkened(0.18), 0.0, center, Vector3.ONE)

func _triangle(a: Vector3, b: Vector3, c: Vector3, pigment: Color, smoothing: float, center: Vector3, extent: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var voxel := extent.max(Vector3.ONE * 0.001)
	for vertex: Vector3 in [a, b, c]:
		var soft := ((vertex - center) / voxel).normalized()
		_builder.set_normal(normal.lerp(soft, smoothing).normalized())
		_builder.set_color(pigment)
		_builder.add_vertex(vertex)
