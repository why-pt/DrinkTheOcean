extends RefCounted
## Low-poly opaque blades authored once for each instanced grass biome.
# Bury only the lowest ring: a tuft spans several centimetres across a slope.
# Keep upper rows, tips and wind silhouette unchanged.
const ROOT_SKIRT := 0.075
const WIND := preload("res://gameplay/isle_grass_blade_wind.gdshader")

static func variants() -> Array[Mesh]:
	var material := ShaderMaterial.new()
	material.shader = WIND
	return [_tuft(false, material), _tuft(true, material)]

static func _tuft(dune: bool, material: ShaderMaterial) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12971 if dune else 78219
	var shapes := SurfaceTool.new()
	shapes.begin(Mesh.PRIMITIVE_TRIANGLES)
	shapes.set_material(material)
	var count := 9 if dune else 11
	for i in range(count):
		var angle := TAU * float(i) / float(count) + rng.randf_range(-0.26, 0.26)
		var heading := Vector3(cos(angle), 0.0, sin(angle))
		var across := heading.cross(Vector3.UP)
		var root := heading * rng.randf_range(0.004, 0.100)
		var height := rng.randf_range(0.18, 0.35) if dune else rng.randf_range(0.17, 0.42)
		var lean := rng.randf_range(0.06, 0.13) if dune else rng.randf_range(0.035, 0.118)
		var width := rng.randf_range(0.011, 0.018) if dune else rng.randf_range(0.012, 0.023)
		var dark := Color("#4b5133") if dune else Color("#375235")
		var green := Color("#87894a") if dune else Color("#668448")
		var bright := Color("#aaa478") if dune else Color("#94a464")
		var tint := rng.randf_range(0.83, 1.09)
		var prior := PackedVector3Array()
		for row in range(3):
			var t := float(row) / 3.0
			var center := root + Vector3.UP * (height * (t - 0.09 * t * t)) + heading * (lean * t * t)
			if row == 0:
				center.y -= ROOT_SKIRT
			var spread := width * (1.0 - 0.77 * t)
			var points := PackedVector3Array([center - across * spread, center + heading * (spread * 0.25), center + across * spread])
			if row > 0:
				for facet in range(2):
					_tri(shapes, prior[facet], points[facet], prior[facet+1], t - 1.0/3.0, t, t - 1.0/3.0, dark, green, bright, tint)
					_tri(shapes, prior[facet+1], points[facet], points[facet+1], t - 1.0/3.0, t, t, dark, green, bright, tint)
			prior = points
		var tip := root + Vector3.UP * (height * 0.91) + heading * lean
		for facet in range(2):
			_tri(shapes, prior[facet], tip, prior[facet+1], 2.0/3.0, 1.0, 2.0/3.0, dark, green, bright, tint)
	shapes.index()
	var mesh := shapes.commit()
	# Include maximum animated horizontal tip deflection in the culling bounds.
	mesh.custom_aabb = AABB(Vector3(-0.32, -ROOT_SKIRT, -0.32), Vector3(0.64, 0.43 + ROOT_SKIRT, 0.64))
	return mesh

static func _tri(shapes: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ta: float, tb: float, tc: float, dark: Color, green: Color, bright: Color, tint: float) -> void:
	var normal := (c - a).cross(b - a).normalized()
	_vertex(shapes, a, normal, ta, dark, green, bright, tint)
	_vertex(shapes, b, normal, tb, dark, green, bright, tint)
	_vertex(shapes, c, normal, tc, dark, green, bright, tint)

static func _vertex(shapes: SurfaceTool, p: Vector3, normal: Vector3, t: float, dark: Color, green: Color, bright: Color, tint: float) -> void:
	var pigment := dark.lerp(green, smoothstep(0.0, 0.65, t)).lerp(bright, smoothstep(0.54, 1.0, t) * 0.68)
	shapes.set_color(Color(pigment.r * tint, pigment.g * tint, pigment.b * tint))
	shapes.set_normal(normal)
	shapes.set_uv(Vector2(t, 0.0))
	shapes.add_vertex(p)
