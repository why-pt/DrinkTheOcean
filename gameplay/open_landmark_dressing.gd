extends Node3D
## Passive open-island set pieces; no labels, collisions or interaction.
## build(height_at, ...): height_at receives a Vector2 world X/Z and returns metres.
## Add under the open-world root at identity. Centre lines are kept open.

const SignEnamel = preload("res://gameplay/landmark_sign_enamel.gdshader")

const WEATHERED := Color("#85674e")
const SUNNY_WOOD := Color("#b38a60")
const DARK_WOOD := Color("#59453d")
const NAVY := Color("#345463")
const SEA_GREEN := Color("#548779")
const AMBER := Color("#c99859")
const STONE := Color("#8a7b6e")
const PALE := Color("#dfc59c")
const CORAL := Color("#bd8472")

var _height_at: Callable
var _material: StandardMaterial3D
var _out: SurfaceTool
var _previous: Array[MeshInstance3D] = []

func build(height_at: Callable, west := Vector2(-14, -2), inland := Vector2(0, 10), east := Vector2(13, 3)) -> void:
	if not height_at.is_valid():
		return
	for old in _previous:
		if is_instance_valid(old):
			old.hide()
			old.queue_free()
	_previous.clear()
	_height_at = height_at
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.88
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_start()
	_lookout(west)
	_commit("HeadlandLookout")
	_start()
	_view_edge(inland)
	_commit("HillClearingEdge")
	_start()
	_tide_ruin(east)
	_commit("CoveTideShedRemains")

func _ground(xz: Vector2) -> float:
	var answer: Variant = _height_at.call(xz)
	if answer is float or answer is int:
		var y := float(answer)
		if is_finite(y):
			return y
	return 0.0

func _at(center: Vector2, height: float) -> Vector3:
	return Vector3(center.x, height, center.y)

func _lookout(center: Vector2) -> void:
	# Sited to one side of the projected route to the lighthouse.
	var origin := center + Vector2(0.82, 1.18)
	# Face the actual approach from the east/southeast, not its back.
	var yaw := 2.25
	var board_p := origin + Vector2(-0.15, 0.57)
	var top := _ground(board_p) + 1.15
	for x in [-0.38, 0.38]:
		var foot := board_p + Vector2(x, 0.0).rotated(-yaw)
		var bottom := _ground(foot) - 0.035
		_stick(_at(foot, bottom), _at(foot, maxf(top + 0.085, bottom + 0.56)), 0.074, 0.074, DARK_WOOD)
	var p := _at(board_p, top - 0.15)
	_box(p, Vector3(0.94, 0.33, 0.061), yaw, WEATHERED)
	var plaque_at := p + Vector3(0.0, 0.0, 0.044).rotated(Vector3.UP, yaw)
	_painted_sign(plaque_at, yaw)
	for side: float in [-1, 1]:
		var cap := p + Vector3(side * 0.43, 0.0, 0.047).rotated(Vector3.UP, yaw)
		_box(cap, Vector3(0.036, 0.28, 0.023), yaw, SUNNY_WOOD.darkened(0.14))
		for y: float in [-0.095, 0.095]:
			_box(cap + Vector3(0.0, y, 0.014).rotated(Vector3.UP, yaw), Vector3(0.013, 0.013, 0.006), yaw, AMBER)
	# Paint shape only, with stylised waves under a little wind glyph.
	for j in 2:
		var a := p + Vector3(-0.33, -0.04 - j * 0.052, 0.060).rotated(Vector3.UP, yaw)
		for i in 4:
			var start := a + Vector3(i * 0.15, 0.007 * (i % 2), 0).rotated(Vector3.UP, yaw)
			var end := a + Vector3((i + 1) * 0.15, 0.007 * ((i + 1) % 2), 0).rotated(Vector3.UP, yaw)
			_stick(start, end, 0.012, 0.011, PALE)
	var pennant := p + Vector3(-0.28, 0.048, 0.061).rotated(Vector3.UP, yaw)
	_face(pennant, pennant + Vector3(0.0, 0.064, 0.0),
		pennant + Vector3(0.19, 0.027, 0.0).rotated(Vector3.UP, yaw), AMBER, Vector3.BACK.rotated(Vector3.UP, yaw))
	# The old bench sat on the path centreline. Shape this as a deliberately
	# recessed lookout: all added dressing is north of the board and trail.
	var bench := center + Vector2(0.33, 2.62)
	var bench_yaw := 1.15
	var seat := _ground(bench) + 0.40
	for x in [-0.40, 0.40]:
		var foot := bench + Vector2(x, 0.0).rotated(-bench_yaw)
		_stick(_at(foot, _ground(foot) - 0.025), _at(foot, seat), 0.09, 0.10, DARK_WOOD)
		_box(_at(foot, _ground(foot) + 0.035), Vector3(0.20, 0.095, 0.19), bench_yaw, STONE.darkened(0.12))
		var brace := bench + Vector2(x * 0.86, -0.104).rotated(-bench_yaw)
		_stick(_at(brace, seat - 0.10), _at(brace, seat + 0.318), 0.045, 0.053, DARK_WOOD)
	for z in [-0.092, 0.0, 0.092]:
		var part := bench + Vector2(0.0, z).rotated(-bench_yaw)
		_box(_at(part, seat), Vector3(1.02, 0.045, 0.081), bench_yaw, SUNNY_WOOD.lerp(WEATHERED, absf(z) * 3.0))
	for dy: float in [0.19, 0.275]:
		var rear := bench + Vector2(0.0, -0.122).rotated(-bench_yaw)
		_box(_at(rear, seat + dy), Vector3(1.02, 0.064, 0.038), bench_yaw, SUNNY_WOOD)
	for i in 6:
		var stone := center + Vector2(-0.45 - sin(i * 0.22) * 0.32, 2.16 + i * 0.17)
		_stone(stone, 0.12 + 0.023 * float(i % 3), STONE, float(i) * 0.57)
	_wind_marker(center + Vector2(0.98, 3.02), yaw)

func _painted_sign(at: Vector3, yaw: float) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.84, 0.25, 0.021)
	var part := MeshInstance3D.new()
	part.name = &"HeadlandPaintedInset"
	part.mesh = mesh
	part.position = at
	part.rotation.y = yaw
	var material := ShaderMaterial.new()
	material.shader = SignEnamel
	material.set_shader_parameter("paint_color", NAVY)
	material.set_shader_parameter("board_center", at)
	material.set_shader_parameter("board_yaw", yaw)
	part.material_override = material
	add_child(part)
	_previous.append(part)

func _wind_marker(at: Vector2, yaw: float) -> void:
	var ground := _ground(at)
	var post := _at(at, ground - 0.025)
	var top := _at(at, ground + 1.46)
	_stick(post, top, 0.047, 0.047, DARK_WOOD)
	_box(_at(at, ground + 0.041), Vector3(0.235, 0.13, 0.21), yaw, STONE)
	var side := Vector3.RIGHT.rotated(Vector3.UP, yaw)
	var normal := Vector3.BACK.rotated(Vector3.UP, yaw)
	var upper := top - Vector3.UP * 0.07 + side * 0.018
	var lower := upper - Vector3.UP * 0.173
	var split := upper + side * 0.34 - Vector3.UP * 0.103 + normal * 0.022
	_face(upper, lower, split, CORAL, normal)
	_face(lower, split, lower + side * 0.30 - Vector3.UP * 0.065 - normal * 0.011, CORAL.darkened(0.13), normal)
	var trim_top := upper.lerp(lower, 0.43) + normal * 0.003
	var trim_bottom := upper.lerp(lower, 0.54) + normal * 0.003
	_face(trim_top, trim_bottom, split + normal * 0.003, PALE, normal)

func _view_edge(center: Vector2) -> void:
	# Keep the viewpoint open: weathered rocks only at one shoulder of the clearing.
	for i in 7:
		var a := 0.45 + float(i) * 0.29
		var point := center + Vector2(1.9 + cos(a) * 0.79, 0.65 + sin(a) * 0.80)
		var size := 0.10 + 0.07 * float((i * 3) % 4)
		_stone(point, size, STONE.lerp(PALE, float(i % 3) * 0.10), a)

func _tide_ruin(center: Vector2) -> void:
	# Recoverable shoreline vignette, not a crafting station or collision maze.
	var origin := center + Vector2(1.47, 1.24)
	var yaw := 0.47
	var p := _at(origin, _ground(origin))
	var back_rail := p + Vector3(0.0, 0.34, 0.19).rotated(Vector3.UP, yaw)
	_stick(back_rail + Vector3(-0.52, 0.0, 0.0).rotated(Vector3.UP, yaw),
		back_rail + Vector3(0.51, -0.11, 0.0).rotated(Vector3.UP, yaw), 0.052, 0.061, DARK_WOOD)
	for x: float in [-0.55, -0.22, 0.25, 0.57]:
		var foot := origin + Vector2(x, 0.19).rotated(-yaw)
		var base := _ground(foot)
		var stump_height := 0.63 - 0.20 * (x + 0.5)
		var lean := Vector2(0.051 * signf(x), -0.036)
		_stick(_at(foot, base - 0.027), _at(foot + lean, base + stump_height), 0.083, 0.081, WEATHERED)
		_box(_at(foot + lean, base + stump_height), Vector3(0.095, 0.024, 0.087), yaw, PALE.darkened(0.15))
	for i in 5:
		var x := -0.49 + 0.202 * i
		var base := origin + Vector2(x, 0.04).rotated(-yaw)
		var y := _ground(base)
		var panel := Vector3(0.14, 0.28 + 0.061 * (i % 3), 0.045)
		_box(_at(base, y + panel.y * 0.42), panel, yaw + 0.13 * sin(float(i) * 3.9),
			SEA_GREEN.lerp(WEATHERED, float(i % 4) * 0.20))
	for i in 4:
		var base := origin + Vector2(-0.34 + 0.15 * i, -0.34 - (i % 2) * 0.074).rotated(-yaw)
		_box(_at(base, _ground(base) + 0.025), Vector3(0.086, 0.045, 0.34 - 0.031 * i),
			yaw + sin(float(i) * 3.0) * 0.19, SUNNY_WOOD.darkened(float(i) * 0.055))
	for i in 5:
		var point := origin + Vector2(0.78 + 0.10 * sin(float(i) * 2.8), -0.21 + 0.13 * i)
		_stone(point, 0.05 + 0.014 * float(i % 3), CORAL.lerp(PALE, float(i % 4) * 0.22), float(i) * 1.43)
	for i in 3:
		var x := 0.61 + i * 0.14
		var point := origin + Vector2(x, 0.34 - 0.10 * i)
		_stone(point, 0.11 + 0.04 * (i % 2), STONE, float(i) * 0.82)

func _stone(xz: Vector2, radius: float, color: Color, phase: float) -> void:
	var y := _ground(xz)
	var center := _at(xz, y)
	var peak := center + Vector3(cos(phase) * radius * 0.20, radius * 0.66, sin(phase) * radius * 0.14)
	for i in 6:
		var a := phase + TAU * float(i) / 6.0
		var b := phase + TAU * float((i + 1) % 6) / 6.0
		var pa := xz + Vector2(cos(a), sin(a)) * radius
		var pb := xz + Vector2(cos(b), sin(b)) * radius
		var a_base := _at(pa, _ground(pa) - radius * 0.13)
		var b_base := _at(pb, _ground(pb) - radius * 0.13)
		var a_side := center + Vector3(cos(a) * radius * 0.69, radius * 0.31, sin(a) * radius * 0.70)
		var b_side := center + Vector3(cos(b) * radius * 0.69, radius * 0.27, sin(b) * radius * 0.70)
		var normal := Vector3(cos(a), 0, sin(a))
		var tone := color.darkened(0.07 * float(i % 3))
		_face(a_base, b_base, a_side, tone.darkened(0.10), normal)
		_face(b_base, b_side, a_side, tone, normal)
		_face(a_side, b_side, peak, tone.lightened(0.10), Vector3.UP)

func _box(p: Vector3, size: Vector3, yaw: float, color: Color) -> void:
	var h := size * 0.5
	_cuboid(p, Vector3.RIGHT.rotated(Vector3.UP, yaw) * h.x, Vector3.UP * h.y,
		Vector3.BACK.rotated(Vector3.UP, yaw) * h.z, color)

func _stick(a: Vector3, b: Vector3, width: float, depth: float, color: Color) -> void:
	var along := b - a
	if along.length_squared() < 0.00001:
		return
	var unit := along.normalized()
	var ref := Vector3.BACK if absf(unit.dot(Vector3.UP)) > 0.90 else Vector3.UP
	var x := ref.cross(unit).normalized()
	var z := x.cross(unit).normalized()
	_cuboid((a + b) * 0.5, x * width * 0.5, along * 0.5, z * depth * 0.5, color)

func _cuboid(p: Vector3, x: Vector3, y: Vector3, z: Vector3, c: Color) -> void:
	_rectangle(p + x, y, z, c.darkened(0.07), x)
	_rectangle(p - x, y, z, c, -x)
	_rectangle(p + y, x, z, c.lightened(0.11), y)
	_rectangle(p - y, x, z, c.darkened(0.20), -y)
	_rectangle(p + z, x, y, c.darkened(0.03), z)
	_rectangle(p - z, x, y, c, -z)

func _rectangle(p: Vector3, u: Vector3, v: Vector3, c: Color, direction: Vector3) -> void:
	_face(p - u - v, p + u - v, p + u + v, c, direction)
	_face(p - u - v, p + u + v, p - u + v, c, direction)

func _face(a: Vector3, b: Vector3, c: Vector3, color: Color, outward: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var front := normal.dot(outward) >= 0.0
	_out.set_normal(normal if front else -normal)
	_out.set_color(color)
	_out.add_vertex(a)
	_out.add_vertex(b if front else c)
	_out.add_vertex(c if front else b)

func _start() -> void:
	_out = SurfaceTool.new()
	_out.begin(Mesh.PRIMITIVE_TRIANGLES)

func _commit(title: String) -> void:
	_out.index()
	var instance := MeshInstance3D.new()
	instance.name = title
	instance.mesh = _out.commit()
	instance.material_override = _material
	add_child(instance)
	_previous.append(instance)
