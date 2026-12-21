extends Node3D
## Cosmetic shallow-water silhouettes. The opaque coast shader is left unchanged;
## fish are flat pigment masks just above its upper plane, depth-tested against terrain.
const COUNT := 7
const SURFACE_LIFT := 0.004
const FULL_SEA_SURFACE := -0.245
const SILHOUETTE = preload("res://gameplay/sea_fish_pigment.gdshader")

var _fish: Array[Node3D] = []
var _tails: Array[Node3D] = []
var _inks: Array[ShaderMaterial] = []
var external_motion := false
var _surface_y := FULL_SEA_SURFACE
var _time := 0.0

func _ready() -> void:
	var pigment := ShaderMaterial.new()
	pigment.shader = SILHOUETTE
	var pale := pigment.duplicate() as ShaderMaterial
	pale.set_shader_parameter("pigment", Color(0.16, 0.43, 0.47, 0.57))
	var body := _polygon(PackedVector2Array([Vector2(0.133, 0), Vector2(0.080, 0.049),
		Vector2(0.024, 0.052), Vector2(-0.035, 0.041), Vector2(-0.105, 0.016),
		Vector2(-0.122, 0), Vector2(-0.105, -0.016), Vector2(-0.035, -0.041),
		Vector2(0.024, -0.052), Vector2(0.080, -0.049)]))
	var tail := _polygon(PackedVector2Array([Vector2(0.025, 0), Vector2(-0.058, 0.043),
		Vector2(-0.043, 0), Vector2(-0.058, -0.043)]))
	for i in COUNT:
		var fish := Node3D.new()
		add_child(fish)
		fish.scale = Vector3.ONE * (0.77 + float((i * 3) % 7) * 0.069)
		var material := (pigment if i % 3 != 1 else pale).duplicate() as ShaderMaterial
		_inks.append(material)
		_piece(fish, body, material)
		var fin := Node3D.new()
		fin.position = Vector3(-0.119, -0.0007, 0)
		fish.add_child(fin)
		_piece(fin, tail, material)
		_fish.append(fish)
		_tails.append(fin)
	_update_school()

## Supply the top of the water (sea mesh center + half its thickness).
func set_water_height(surface_y: float) -> void:
	_surface_y = surface_y
	if not external_motion:
		_update_school()

func _process(delta: float) -> void:
	if external_motion:
		return
	_time += clampf(delta, 0.0, 0.075)
	_update_school()

func _update_school() -> void:
	var setback := clampf((FULL_SEA_SURFACE - _surface_y) * 3.25, 0.0, 2.2)
	for i in _fish.size():
		var phase := float(i) * 0.54 + float((i * 7) % 5) * 0.09
		var t := _time * (0.76 + float(i % 3) * 0.045) + phase
		var spread := 0.79 + 0.093 * float(i % 5)
		var x := -0.25 + 1.42 * spread * sin(t) + 0.09 * sin(t * 2.0 + float(i))
		var z := -5.60 - setback + 0.46 * spread * cos(t) - 0.068 * float(i % 4)
		var direction := Vector2(1.42 * spread * cos(t) + 0.18 * cos(2.0 * t + float(i)), -0.46 * spread * sin(t))
		_fish[i].position = Vector3(x, _surface_y + SURFACE_LIFT + 0.0002 * i, z)
		_fish[i].rotation.y = -direction.angle() + 0.065 * sin(_time * 9.0 + phase)
		_tails[i].rotation.y = 0.33 * sin(_time * 9.0 + phase - 0.65)

func apply_motion(index: int, state: Dictionary) -> void:
	if index < 0 or index >= _fish.size():
		return
	var piece := _fish[index]
	piece.visible = bool(state.get("visible", false))
	if not piece.visible:
		return
	piece.position = state.position
	piece.rotation.y = float(state.yaw_x) + 0.045 * sin(float(state.phase) * 3.9)
	_tails[index].rotation.y = 0.34 * sin(float(state.phase) * 3.9 - 0.65)
	_inks[index].set_shader_parameter("coverage", float(state.opacity))

func _piece(parent: Node3D, mesh: Mesh, material: Material) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)

func _polygon(points: PackedVector2Array) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for triangle_index: int in Geometry2D.triangulate_polygon(points):
		var p := points[triangle_index]
		surface.add_vertex(Vector3(p.x, 0.0, p.y))
	return surface.commit()
