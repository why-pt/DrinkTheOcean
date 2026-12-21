extends Node3D
## Call once per confirmed photo event at the camera prop's GLOBAL position.
## Cosmetic only. No RPC, light, world exposure changes, or gameplay feedback.

@export var enabled := true
@export_range(1.0, 40.0) var visible_distance := 15.0
const DURATION := 0.26

var _glint: MeshInstance3D
var _ink: StandardMaterial3D

func play(at_pos: Vector3) -> void:
	if not enabled or not is_inside_tree() or is_instance_valid(_glint):
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_squared_to(at_pos) > visible_distance * visible_distance:
		return
	_ink = StandardMaterial3D.new()
	_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ink.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_ink.billboard_keep_scale = true
	_ink.albedo_color = Color(1.0, 0.91, 0.67, 0.78)
	var geometry := SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ray(geometry, Vector2(0.019, 0.142), 0.0)
	_ray(geometry, Vector2(0.019, 0.106), PI * 0.5)
	_ray(geometry, Vector2(0.010, 0.065), PI * 0.25)
	_ray(geometry, Vector2(0.010, 0.065), -PI * 0.25)
	_glint = MeshInstance3D.new()
	_glint.mesh = geometry.commit()
	_glint.material_override = _ink
	_glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glint)
	_glint.top_level = true
	_glint.global_position = at_pos
	_glint.scale = Vector3.ONE * 0.45
	var tween := create_tween().set_parallel()
	tween.tween_property(_glint, "scale", Vector3.ONE * 1.12, DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_ink, "albedo_color:a", 0.0, DURATION)
	tween.chain().tween_callback(_clear_glint)

func _ray(geometry: SurfaceTool, size: Vector2, angle: float) -> void:
	var tip := Vector2(0, size.y * 0.5)
	var left := Vector2(-size.x * 0.5, 0)
	for point: Vector2 in [tip, left, -left, -tip, -left, left]:
		var rotated := point.rotated(angle)
		geometry.add_vertex(Vector3(rotated.x, rotated.y, 0))

func _clear_glint() -> void:
	if is_instance_valid(_glint):
		_glint.queue_free()
	_glint = null
	_ink = null
