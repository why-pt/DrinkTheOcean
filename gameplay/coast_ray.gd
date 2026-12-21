extends Node3D
## A small, non-interactive ray silhouette. It rides just above the opaque water
## surface like the existing fish; the actual floor depth controls its visibility.

const OpenMap = preload("res://gameplay/open_map.gd")
const FINISH = preload("res://gameplay/sea_ray_pigment.gdshader")
const PACE := 0.39
var _water_y := -0.245
var _elapsed := 0.0
var external_motion := false
var _animal: MeshInstance3D
var _finish: ShaderMaterial
var _cover := -1.0

func _ready() -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var perimeter := PackedVector2Array([
		Vector2(0, -0.34), Vector2(0.12, -0.32), Vector2(0.19, -0.249),
		Vector2(0.34, -0.14), Vector2(0.455, 0.003), Vector2(0.385, 0.085),
		Vector2(0.249, 0.142), Vector2(0.112, 0.195), Vector2(0.054, 0.25),
		Vector2(-0.054, 0.25), Vector2(-0.112, 0.195), Vector2(-0.249, 0.142),
		Vector2(-0.385, 0.085), Vector2(-0.455, 0.003), Vector2(-0.34, -0.14),
		Vector2(-0.19, -0.249), Vector2(-0.12, -0.32),
	])
	for i in perimeter.size():
		var a := perimeter[i]
		var b := perimeter[(i + 1) % perimeter.size()]
		_vertex(mesh, Vector2(0.0, -0.048), 0.51)
		_vertex(mesh, a, 0.14)
		_vertex(mesh, b, 0.14)
	var tail := PackedVector2Array([
		Vector2(-0.037, 0.22), Vector2(0.039, 0.22), Vector2(0.044, 0.38),
		Vector2(-0.037, 0.73), Vector2(-0.048, 0.75), Vector2(-0.039, 0.66), Vector2(0.006, 0.37),
	])
	for idx in Geometry2D.triangulate_polygon(tail):
		_vertex(mesh, tail[idx], 0.08)
	_finish = ShaderMaterial.new()
	_finish.shader = FINISH
	_animal = MeshInstance3D.new()
	_animal.name = &"QuietRay"
	_animal.mesh = mesh.commit()
	_animal.material_override = _finish
	_animal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_animal)
	_update_pose()

## Actual water plane top (existing island: sea.position.y + 0.045).
func set_water_height(surface_y: float) -> void:
	if is_equal_approx(surface_y, _water_y):
		return
	_water_y = surface_y
	if _animal != null and not external_motion:
		_update_pose()

func _process(delta: float) -> void:
	if external_motion or not is_visible_in_tree() or _water_y < -0.80:
		return
	_elapsed = fposmod(_elapsed + clampf(delta, 0.0, 0.075), TAU / PACE * 12.0)
	_update_pose()

func _update_pose() -> void:
	var yaw_phase := _elapsed * PACE
	var p := Vector2(-2.51 + sin(yaw_phase) * 0.59, -5.76 + cos(yaw_phase) * 0.40)
	var d := Vector2(cos(yaw_phase) * 0.59, -sin(yaw_phase) * 0.40)
	var yaw := atan2(-d.x, -d.y)
	var floor_y := maxf(_bank_y(p), _bank_y(p + d.normalized() * 0.29))
	var available := _water_y - floor_y
	var cover := smoothstep(0.055, 0.21, available)
	_animal.visible = cover > 0.015 and _water_y >= -0.80
	if not _animal.visible:
		return
	_animal.position = Vector3(p.x, _water_y + 0.0040, p.y)
	_animal.rotation.y = yaw
	_finish.set_shader_parameter("phase", _elapsed)
	if not is_equal_approx(cover, _cover):
		_cover = cover
		_finish.set_shader_parameter("water_cover", cover)

func apply_motion(state: Dictionary) -> void:
	_animal.visible = bool(state.get("visible", false))
	if not _animal.visible:
		return
	_animal.position = state.position
	_animal.rotation.y = float(state.yaw_neg_z)
	_finish.set_shader_parameter("phase", float(state.phase))
	_finish.set_shader_parameter("water_cover", float(state.opacity))

func _bank_y(at: Vector2) -> float:
	return OpenMap.ground_y(at)

func _vertex(surface: SurfaceTool, p: Vector2, contrast: float) -> void:
	surface.set_color(Color(contrast, contrast, contrast))
	surface.add_vertex(Vector3(p.x, 0.0, p.y))
