extends Node3D
## Quiet submerged eelgrass west of the harbor, separate from the east-cove reef.
## Provide actual terrain Callables before add_child() and current water TOP in world Y.
## The water plane is opaque: silhouettes are a thin projected color glaze just
## above it, never actual geometry sticking out of the water.

var height_at := Callable()
var coast_distance := Callable()
var _water_y := -0.245
var _finish: ShaderMaterial
const STEM := Color("#264c49")
const MID := Color("#39655a")
const TIPS := Color("#63806a")
const CURRENT = preload("res://gameplay/sea_depth_muted.gdshader")

func _ready() -> void:
	if not height_at.is_valid() or not coast_distance.is_valid():
		return
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_smooth_group(0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 80105
	for mark: Vector3 in [
		Vector3(-6.34, 1.69, 0.41), Vector3(-6.83, 1.88, 0.53),
		Vector3(-7.38, 2.16, 0.59), Vector3(-8.08, 2.35, 0.64),
		Vector3(-8.76, 2.55, 0.61), Vector3(-9.45, 2.75, 0.48),
		Vector3(-9.21, 1.84, 0.32), Vector3(-7.65, 1.55, 0.34)
	]:
		var anchor := _south_rim(mark.x, mark.y)
		_bed(mesh, rng, anchor, mark.z)
	mesh.index()
	mesh.generate_normals()
	_finish = ShaderMaterial.new()
	_finish.shader = CURRENT
	_finish.set_shader_parameter("water_surface_y", _water_y)
	var display := MeshInstance3D.new()
	display.mesh = mesh.commit()
	display.material_override = _finish
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	display.extra_cull_margin = 1.5
	add_child(display)

func set_water_surface_y(value: float) -> void:
	_water_y = value
	if is_instance_valid(_finish):
		_finish.set_shader_parameter("water_surface_y", value)

func _south_rim(x: float, offshore: float) -> Vector2:
	var sea := -13.1
	var land := -1.0
	for i in 16:
		var mid := 0.5 * (sea + land)
		if float(coast_distance.call(Vector2(x, mid))) > offshore:
			sea = mid
		else:
			land = mid
	return Vector2(x, 0.5 * (sea + land))

func _bed(out: SurfaceTool, rng: RandomNumberGenerator, at: Vector2, width: float) -> void:
	for i in 11:
		var turn := rng.randf_range(0.0, TAU)
		var scatter := pow(rng.randf(), 0.70)
		var root_2d := at + Vector2(cos(turn), sin(turn) * 0.56) * width * scatter
		var root := Vector3(root_2d.x, float(height_at.call(root_2d)) - 0.009, root_2d.y)
		var bend := Vector3(0.55 + cos(turn) * 0.46, 0, -0.72 + sin(turn) * 0.38).normalized()
		_blade(out, root, bend, rng.randf_range(0.16, 0.38), rng.randf_range(0.066, 0.20),
			rng.randf_range(0.008, 0.018), rng.randf_range(0.0, TAU))

func _blade(out: SurfaceTool, root: Vector3, bend: Vector3, height: float, reach: float, width: float, phase: float) -> void:
	var normal := Vector3(-bend.z, 0, bend.x)
	var last := _row(root, bend, normal, height, reach, width, 0.0)
	for step in range(1, 6):
		var t := float(step) / 5.0
		var next := _row(root, bend, normal, height, reach, width, t)
		for side in 2:
			var a := STEM.lerp(MID, t * 0.91).lerp(TIPS, t * 0.42)
			var b := a.darkened(0.14)
			if side == 0:
				_v(out, last[0], root.y, phase, b)
				_v(out, next[0], root.y, phase, a)
				_v(out, last[1], root.y, phase, b)
			elif step < 5:
				_v(out, last[1], root.y, phase, b)
				_v(out, next[0], root.y, phase, a)
				_v(out, next[1], root.y, phase, a)
		last = next

func _row(root: Vector3, bend: Vector3, normal: Vector3, height: float, reach: float,
		width: float, t: float) -> PackedVector3Array:
	var center := root + bend * reach * t * t + Vector3.UP * sin(t * PI * 0.54) * height
	var edge := normal.rotated(bend, t * 0.62) * width * sin((0.2 + t * 0.8) * PI)
	return PackedVector3Array([center - edge, center + edge])

func _v(out: SurfaceTool, position: Vector3, root_y: float, phase: float, tint: Color) -> void:
	out.set_uv(Vector2(phase, position.y - root_y))
	out.set_color(tint)
	out.add_vertex(position)
