extends RefCounted
## Near-range opaque lawn geometry shared by all streaming tiles.
# The three blade bases sit off-centre; bridge downhill gaps without moving tips.
const ROOT_SKIRT := 0.035
const WIND := preload("res://gameplay/isle_dense_grass_wind.gdshader")

static func mesh() -> Mesh:
	var build := SurfaceTool.new()
	build.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material := ShaderMaterial.new()
	material.shader = WIND
	build.set_material(material)
	_blade(build, Vector3(-0.027, 0, 0.008), 0.1, 0.157, 0.014, 0.042, 0.98)
	_blade(build, Vector3(0.018, 0, 0.019), 2.2, 0.107, 0.013, 0.031, 1.07)
	_blade(build, Vector3(0.006, 0, -0.024), 4.65, 0.076, 0.011, 0.029, 0.91)
	build.index()
	var out := build.commit()
	out.custom_aabb = AABB(Vector3(-0.10, -ROOT_SKIRT, -0.10), Vector3(0.20, 0.17 + ROOT_SKIRT, 0.20))
	return out

static func _blade(build: SurfaceTool, root: Vector3, yaw: float, height: float, width: float, lean: float, tint: float) -> void:
	var direction := Vector3(cos(yaw), 0, sin(yaw))
	var across := direction.cross(Vector3.UP)
	var a := root - across * width - Vector3.UP * ROOT_SKIRT
	var b := root + across * width - Vector3.UP * ROOT_SKIRT
	var mid := root + Vector3.UP * (height * 0.52) + direction * (lean * 0.26)
	var c := mid - across * (width * 0.61)
	var d := mid + across * (width * 0.61)
	var tip := root + Vector3.UP * height + direction * lean
	_face(build, a, c, b, 0.0, 0.52, 0.0, tint)
	_face(build, b, c, d, 0.0, 0.52, 0.52, tint)
	_face(build, c, tip, d, 0.52, 1.0, 0.52, tint)

static func _face(build: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ta: float, tb: float, tc: float, tint: float) -> void:
	var normal := (c - a).cross(b - a).normalized()
	_point(build, a, normal, ta, tint)
	_point(build, b, normal, tb, tint)
	_point(build, c, normal, tc, tint)

static func _point(build: SurfaceTool, point: Vector3, normal: Vector3, u: float, tint: float) -> void:
	var color := Color("#4c5937").lerp(Color("#9ba45d"), pow(u, 0.72) * 0.83)
	build.set_uv(Vector2(u, 0.0))
	build.set_color(Color(color.r * tint, color.g * tint, color.b * tint))
	build.set_normal(normal)
	build.add_vertex(point)
