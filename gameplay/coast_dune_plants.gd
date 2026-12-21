extends Node3D
## Patches of dune grass, batched into one shadowless, non-colliding surface.

const ROOTS := Color("#657458")
const SAGE := Color("#82906b")
const STRAW := Color("#a49d70")
const SEED := Color("#a2956b")
const PLACES: Array[Vector4] = [
	Vector4(-4.65, -0.91, 0.39, 0.21), Vector4(-4.92, -0.68, 0.27, 0.16),
	Vector4(-4.78, 0.68, 0.29, 0.16), Vector4(-4.65, 0.94, 0.16, 0.11),
	Vector4(-3.04, 3.03, 0.36, 0.13), Vector4(-2.70, 2.98, 0.22, 0.13),
	Vector4(2.17, 3.15, 0.40, 0.18), Vector4(2.55, 3.12, 0.23, 0.14),
	Vector4(4.98, 2.29, 0.29, 0.17), Vector4(5.12, 2.07, 0.19, 0.13),
	Vector4(5.07, -1.32, 0.37, 0.16), Vector4(4.95, -2.35, 0.22, 0.14),
]

func _ready() -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_smooth_group(0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 52705
	for patch in PLACES.size():
		var center := PLACES[patch]
		_clump(mesh, rng, Vector3(center.x, -0.013, center.y), Vector2(center.z, center.w), patch)
	mesh.index()
	mesh.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.93
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var patch_mesh := MeshInstance3D.new()
	patch_mesh.mesh = mesh.commit()
	patch_mesh.material_override = material
	patch_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(patch_mesh)

func _clump(out: SurfaceTool, rng: RandomNumberGenerator, center: Vector3, extent: Vector2, style: int) -> void:
	for i in range(24 if style % 3 == 0 else 17):
		var angle := rng.randf_range(0.0, TAU)
		var spread := pow(rng.randf(), 1.12)
		var radial := Vector3(cos(angle), 0.0, sin(angle))
		var pos := center + Vector3(radial.x * extent.x, 0, radial.z * extent.y) * spread
		var height := rng.randf_range(0.09, 0.30) * (1.0 - spread * 0.29)
		var along := (radial * (0.36 + spread * 0.38) + Vector3(0.70, 0, -0.37)).normalized()
		var reach := rng.randf_range(0.085, 0.20) * (0.79 + spread * 0.48)
		var width := rng.randf_range(0.0039, 0.009)
		var end_mix := rng.randf_range(0.0, 0.48)
		_blade(out, pos, along, height, reach, width, SAGE.lerp(STRAW, end_mix))
	if style in [0, 4, 8, 10]:
		var stem := center + Vector3(0.042, 0.0, -0.026)
		var along := Vector3(0.73, 0, -0.39).normalized()
		_blade(out, stem, along, 0.34, 0.12, 0.0032, SEED)
		for i in 4:
			var t := 0.80 + 0.053 * float(i)
			var end := _spine(stem, along, 0.34, 0.12, t)
			var side := Vector3(-along.z, 0, along.x) * (1.0 if i % 2 == 0 else -1.0)
			_blade(out, end, side, 0.020, 0.023, 0.0040, SEED)

func _blade(out: SurfaceTool, origin: Vector3, along: Vector3, height: float,
		reach: float, width: float, tip_color: Color) -> void:
	var across := Vector3(-along.z, 0, along.x)
	var previous := _row(origin, along, across, height, reach, width, 0.0)
	for step in range(1, 7):
		var t := float(step) / 6.0
		var current := _row(origin, along, across, height, reach, width, t)
		var a := ROOTS.lerp(tip_color, 0.13 + 0.87 * (t - 1.0 / 6.0))
		var b := ROOTS.lerp(tip_color, 0.13 + 0.87 * t)
		for side in 2:
			var k := 0.89 if side == 0 else 1.0
			_tri(out, previous[side], current[side], previous[side + 1], a * k, b * k, a)
			if step < 6:
				_tri(out, previous[side + 1], current[side], current[side + 1], a, b * k, b)
		previous = current

func _spine(origin: Vector3, along: Vector3, height: float, reach: float, t: float) -> Vector3:
	return origin + along * reach * t * t + Vector3.UP * height * sin(t * PI * 0.61)

func _row(origin: Vector3, along: Vector3, across: Vector3, height: float,
		reach: float, width: float, t: float) -> PackedVector3Array:
	var center := _spine(origin, along, height, reach, t)
	var half := width * (0.52 + 0.48 * sin(t * PI)) * pow(1.0 - t, 0.72)
	var twist := across.rotated(along, 0.20 + t * 0.34)
	return PackedVector3Array([center - twist * half, center + Vector3.UP * half * 0.2, center + twist * half])

func _tri(out: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	out.set_color(Color(ca.r, ca.g, ca.b))
	out.add_vertex(a)
	out.set_color(Color(cb.r, cb.g, cb.b))
	out.add_vertex(b)
	out.set_color(Color(cc.r, cc.g, cc.b))
	out.add_vertex(c)
