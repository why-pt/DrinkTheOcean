extends Node3D
## Distant decorative ridge tiers. Replace only the four far _islet() calls in
## CoastLandmarks._ready(), retaining local nooks and the lighthouse as-is.

const BED_Y := -1.08 # Continues below the lowest rendered ocean surface.
const LEFT_RIDGE: Array[float] = [0.09,0.38,0.67,1.10,1.62,2.34,1.99,1.29,1.55,1.08,0.57,0.26,0.08]
const RIGHT_RIDGE: Array[float] = [0.08,0.25,0.55,0.84,1.18,1.03,1.58,2.11,1.72,1.31,0.97,0.48,0.09]
const LOW_RIDGE: Array[float] = [0.06,0.21,0.51,0.58,0.86,0.71,0.48,0.54,0.42,0.27,0.16,0.07,0.06]

# These are authored distance colors, not physical lights. Retain the same
# unlit material, vertex contrast and fog, while grading the base colors.
const NIGHT_HAZE_REDUCTION: Array[float] = [0.07, 0.18, 0.13]
var _ridge_materials: Array[StandardMaterial3D] = []
var _day_albedo: Array[Color] = []

func _ready() -> void:
	var distant := _begin()
	_ridge(distant, Vector2(-24.4, -59.0), Vector2(9.8, 2.4), LEFT_RIDGE, 1.06, 0.6)
	_ridge(distant, Vector2(28.7, -65.2), Vector2(12.1, 2.9), RIGHT_RIDGE, 1.04, 1.5)
	_commit(distant, "Far_Ridges", Color("#8daeb9"))

	var nearer := _begin()
	_ridge(nearer, Vector2(-25.8, -49.5), Vector2(8.7, 3.2), LEFT_RIDGE, 0.86, 1.9)
	_ridge(nearer, Vector2(28.2, -54.4), Vector2(9.8, 3.9), RIGHT_RIDGE, 0.85, 3.4)
	_commit(nearer, "Middle_Ridges", Color("#719aa8"))

	var shoals := _begin()
	_ridge(shoals, Vector2(-14.21, -50.2), Vector2(2.8, 1.65), LOW_RIDGE, 0.72, 4.5)
	_ridge(shoals, Vector2(18.2, -48.4), Vector2(2.5, 1.53), LOW_RIDGE, 0.78, 4.2)
	_commit(shoals, "Low_Shoals", Color("#82a5ae"))

func set_day_grade(daylight: float, haze: Color) -> void:
	for i in _ridge_materials.size():
		var dark := haze.darkened(NIGHT_HAZE_REDUCTION[i])
		var color := dark.lerp(_day_albedo[i],daylight)
		if _ridge_materials[i].albedo_color != color:
			_ridge_materials[i].albedo_color = color

func _begin() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface

## A ridge spine has several peaks and saddles, with independent front/back slopes
## and an irregular low shore. Every piece is closed below the lowest viewable tide.
func _ridge(surface: SurfaceTool, center: Vector2, dimensions: Vector2, heights: Array[float], height_scale: float, seed: float) -> void:
	var length := heights.size()
	var spine := PackedVector3Array()
	var front := PackedVector3Array()
	var rear := PackedVector3Array()
	var front_foot := PackedVector3Array()
	var rear_foot := PackedVector3Array()
	for i in length:
		var step := float(i) / float(length - 1)
		var x := center.x + lerpf(-dimensions.x, dimensions.x, step)
		var flank := pow(maxf(0.0, sin(PI * step)), 0.50)
		var shape := 0.84 + 0.13 * sin(i * 2.38 + seed)
		var spine_z := center.y + sin(i * 1.32 + seed) * dimensions.y * 0.19
		var h := heights[i] * height_scale
		spine.append(Vector3(x, h - 0.025, spine_z))
		var front_reach := flank * dimensions.y * shape + 0.11
		var rear_reach := flank * dimensions.y * (1.69 - shape) + 0.11
		front.append(Vector3(x, h * (0.25 + 0.10 * sin(i * 1.29 + seed)) - 0.27, spine_z + front_reach * 0.65))
		rear.append(Vector3(x, h * (0.32 + 0.10 * cos(i * 1.44 + seed)) - 0.27, spine_z - rear_reach * 0.56))
		front_foot.append(Vector3(x, BED_Y, spine_z + front_reach))
		rear_foot.append(Vector3(x, BED_Y, spine_z - rear_reach))
	for i in length - 1:
		var j := i + 1
		_quad(surface, spine[i], spine[j], front[j], front[i])
		_quad(surface, front[i], front[j], front_foot[j], front_foot[i])
		_quad(surface, spine[j], spine[i], rear[i], rear[j])
		_quad(surface, rear[j], rear[i], rear_foot[i], rear_foot[j])
		_quad(surface, front_foot[i], front_foot[j], rear_foot[j], rear_foot[i])
	for edge in [0, length - 1]:
		_triangle(surface, spine[edge], front[edge], front_foot[edge])
		_triangle(surface, spine[edge], front_foot[edge], rear_foot[edge])
		_triangle(surface, spine[edge], rear_foot[edge], rear[edge])

func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_triangle(surface, a, b, d)
	_triangle(surface, b, c, d)

func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (b - a).cross(c - a).normalized()
	var light := lerpf(0.89, 1.0, absf(normal.dot(Vector3(-0.49, 0.47, 0.73))))
	for position in [a, b, c]:
		surface.set_color(Color(light, light, light))
		surface.add_vertex(position)

func _commit(surface: SurfaceTool, title: String, tint: Color) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	_day_albedo.append(tint)
	_ridge_materials.append(material)
	material.vertex_color_use_as_albedo = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.set_material(material)
	var instance := MeshInstance3D.new()
	instance.name = title
	instance.mesh = surface.commit()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
