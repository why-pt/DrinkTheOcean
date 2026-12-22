extends Node3D
## Static horizon dressing with gentle drift; no light, shadow or gameplay state.
const CLOUD_FINISH = preload("res://gameplay/coast_cloud_finish.gdshader")
const CLOUDS := [
	Vector3(-31.0, 15.6, -63.0), Vector3(3.0, 13.2, -79.0),
	Vector3(37.0, 16.4, -62.0), Vector3(69.0, 12.5, 9.0),
	Vector3(38.0, 20.5, 62.0), Vector3(-26.0, 13.3, 73.0),
	Vector3(-70.0, 17.0, 13.0),
]
const CLOUD_SIZES := [
	Vector2(1.29,0.86), Vector2(1.62,0.68), Vector2(1.07,0.96),
	Vector2(1.46,0.76), Vector2(1.10,1.01), Vector2(1.54,0.72), Vector2(1.20,0.93),
]
var wisps: Array[MeshInstance3D] = []
var elapsed := 0.0

func _ready() -> void:
	var shape := QuadMesh.new()
	shape.size = Vector2(18.5, 6.2)
	for i in CLOUDS.size():
		var ink := ShaderMaterial.new()
		ink.shader = CLOUD_FINISH
		ink.set_shader_parameter("style", float(i) * 1.379)
		ink.set_shader_parameter("transparency", 0.51 + 0.07 * float(i % 3))
		var cloud := MeshInstance3D.new()
		cloud.mesh = shape
		cloud.material_override = ink
		cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cloud)
		cloud.position = CLOUDS[i]
		var size: Vector2 = CLOUD_SIZES[i]
		cloud.rotation.y = atan2(-cloud.position.x, -cloud.position.z)
		cloud.scale = Vector3(size.x, size.y, 1.0)
		wisps.append(cloud)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	elapsed = fposmod(elapsed + delta, 900.0)
	for i in wisps.size():
		wisps[i].position.x = CLOUDS[i].x + sin(elapsed * TAU / 900.0 + float(i) * 0.72) * 2.2

func set_day_grade(light: Color, base: Color, haze: Color) -> void:
	for cloud in wisps:
		var material := cloud.material_override as ShaderMaterial
		material.set_shader_parameter("cloud_light", light)
		material.set_shader_parameter("cloud_base", base)
		material.set_shader_parameter("cloud_haze", haze)
