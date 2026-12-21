extends Node3D
## Cosmetic open-world event dressing. Coordinates are island-local. Only the
## active event is shown; nearby Label3D is informational, never an action.

@export var gull_flock_kind := 1
@export var tide_message_kind := 3
@export var washed_crate_kind := 2
const NOTE_RADIUS := 3.8
const NAVY := Color("#163440")
const CREAM := Color("#fff1da")
const WOOD := Color("#98714e")
const BLEACH := Color("#bea17b")
const DARK_WOOD := Color("#694f3f")
const TEAL := Color("#587e76")

var _kind := -1
var _anchor := Vector2.ZERO
var _ground_y := 0.0
var _event_root: Node3D
var _note: Label3D
var _observer := Vector2.INF
var _gulls: Array[MeshInstance3D] = []
var _clock := 0.0

func _ready() -> void:
	set_process(false)

func show_event(kind: int, at: Vector2, ground_y: float) -> void:
	if kind not in [gull_flock_kind, tide_message_kind, washed_crate_kind] or not at.is_finite() or not is_finite(ground_y):
		hide_event()
		return
	if is_instance_valid(_event_root) and _kind == kind and _anchor.is_equal_approx(at) and is_equal_approx(_ground_y, ground_y):
		_event_root.show()
		set_process(kind == gull_flock_kind)
		_update_note()
		return
	if is_instance_valid(_event_root):
		remove_child(_event_root)
		_event_root.queue_free()
	_kind = kind
	_anchor = at
	_ground_y = ground_y
	_clock = 0.0
	_gulls.clear()
	_event_root = Node3D.new()
	add_child(_event_root)
	_event_root.position = Vector3(at.x, ground_y, at.y)
	_note = Label3D.new()
	_note.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_note.font_size = 34
	_note.outline_size = 6
	_note.pixel_size = 0.0034
	_note.modulate = CREAM
	_note.outline_modulate = NAVY
	_note.no_depth_test = false
	_event_root.add_child(_note)
	if kind == gull_flock_kind:
		_note.text = "Чайки над берегом"
		_note.position.y = 1.35
		_make_flock()
	elif kind == tide_message_kind:
		_note.text = "Записка в бутылке:\n«Просьба вернуть океан до понедельника»"
		_note.position.y = 0.49
		_make_tide_message()
	else:
		_note.text = "Прибой выбросил старый ящик"
		_note.position.y = 0.60
		_make_crate()
	_update_note()
	set_process(kind == gull_flock_kind)

func hide_event() -> void:
	if is_instance_valid(_event_root):
		_event_root.hide()
		_note.hide()
	set_process(false)

## Optional: feed only this client's position; omission keeps the note hidden.
func set_observer(at: Vector2) -> void:
	_observer = at
	_update_note()

func _update_note() -> void:
	if is_instance_valid(_note):
		_note.visible = _event_root.visible and _observer.is_finite() and _observer.distance_squared_to(_anchor) <= NOTE_RADIUS * NOTE_RADIUS

func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(_event_root) or not _event_root.visible:
		return
	_clock = fposmod(_clock + clampf(delta, 0.0, 0.075), 26.0)
	_pose_flock()

func _make_flock() -> void:
	var surface := _surface()
	var body_color := CREAM.darkened(0.13)
	var wing := Color("#9eaab0")
	var wing_tip := Color("#576c77")
	_triangle(surface, Vector3(0, 0.017, -0.16), Vector3(-0.041, 0, 0.09), Vector3(0.041, 0, 0.09), body_color)
	for sign_x: float in [-1, 1]:
		var inner := Vector3(sign_x * 0.021, 0.015, 0.001)
		var upper := Vector3(sign_x * 0.16, 0.045, -0.047)
		var lower := Vector3(sign_x * 0.12, -0.015, 0.084)
		var tip := Vector3(sign_x * 0.33, 0.057, 0.05)
		_triangle(surface, inner, upper, lower, wing)
		_triangle(surface, lower, upper, tip, wing_tip)
	var mesh := surface.commit()
	var material := _finish(true)
	for i in 3:
		var gull := MeshInstance3D.new()
		gull.mesh = mesh
		gull.material_override = material
		gull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_event_root.add_child(gull)
		_gulls.append(gull)
	_pose_flock()

func _pose_flock() -> void:
	for i in _gulls.size():
		var a := _clock * TAU / 13.0 + i * 0.51
		var gull := _gulls[i]
		var flutter := sin(_clock * TAU / 26.0 * 20.0 + i * 1.7)
		var x := sin(a) * (1.3 + i * 0.23)
		var z := cos(a) * (0.74 + i * 0.27)
		var dx := cos(a) * (1.3 + i * 0.23)
		var dz := -sin(a) * (0.74 + i * 0.27)
		gull.position = Vector3(x, 2.26 + i * 0.21 + 0.12 * flutter, z)
		gull.rotation = Vector3(0.035 * flutter, atan2(-dx, -dz), 0.18 + 0.17 * flutter)

func _make_tide_message() -> void:
	var surface := _surface()
	var at := Vector3(0, 0.074, 0)
	var direction := Vector3(0.82, 0.09, -0.57).normalized()
	var along_side := Vector3.UP.cross(direction).normalized()
	var up := direction.cross(along_side).normalized()
	var bottle := Basis(along_side, up, direction)
	var glass := Color("#4c7162")
	var deep := Color("#385d55")
	var cork := Color("#b7865d")
	var paper := Color("#d6be89")
	var rings: Array[Vector2] = [
		Vector2(-0.175, 0.049), Vector2(-0.163, 0.069), Vector2(-0.137, 0.075),
		Vector2(0.032, 0.074), Vector2(0.076, 0.057), Vector2(0.103, 0.036),
		Vector2(0.158, 0.030), Vector2(0.170, 0.039), Vector2(0.185, 0.038),
		Vector2(0.187, 0.027), Vector2(0.217, 0.027), Vector2(0.220, 0.019),
	]
	const SIDES := 10
	for j in rings.size() - 1:
		for i in SIDES:
			var a := i * TAU / SIDES
			var b := (i + 1) * TAU / SIDES
			var prev := rings[j]
			var next := rings[j + 1]
			var p0 := at + bottle * Vector3(cos(a) * prev.y, sin(a) * prev.y, prev.x)
			var p1 := at + bottle * Vector3(cos(b) * prev.y, sin(b) * prev.y, prev.x)
			var p2 := at + bottle * Vector3(cos(b) * next.y, sin(b) * next.y, next.x)
			var p3 := at + bottle * Vector3(cos(a) * next.y, sin(a) * next.y, next.x)
			var tint := glass.lerp(deep, 0.13 + 0.37 * absf(cos(a)))
			if j >= 9:
				tint = cork.darkened(0.04 * (i % 3))
			elif (j == 2 or j == 3) and i == 2:
				tint = glass.lightened(0.14)
			_triangle(surface, p0, p1, p2, tint)
			_triangle(surface, p0, p2, p3, tint)
			if j == 0:
				_triangle(surface, at + direction * prev.x, p1, p0, deep)
			elif j == rings.size() - 2:
				_triangle(surface, at + direction * next.x, p3, p2, cork)
	# Faded parchment label wraps the upper glass: not a glow or pickup cue.
	for i in range(1, 5):
		var a := i * TAU / SIDES
		var b := (i + 1) * TAU / SIDES
		var p := Vector3(cos(a), sin(a), 0) * 0.077
		var q := Vector3(cos(b), sin(b), 0) * 0.077
		_triangle(surface, at + bottle * (p + Vector3(0, 0, -0.073)),
			at + bottle * (q + Vector3(0, 0, -0.073)), at + bottle * (q + Vector3(0, 0, -0.016)), paper)
		_triangle(surface, at + bottle * (p + Vector3(0, 0, -0.073)),
			at + bottle * (q + Vector3(0, 0, -0.016)), at + bottle * (p + Vector3(0, 0, -0.016)), paper)
	_add_static(surface)

func _make_crate() -> void:
	var surface := _surface()
	var drift := Vector3(0.08, 0.155, 0.05)
	var turn := Vector3(0.07, 0.41, -0.15)
	_box(surface, drift, Vector3(0.49, 0.33, 0.35), turn, DARK_WOOD)
	var rotated := Basis.from_euler(turn)
	for i in 4:
		var y := (i - 1.5) * 0.077
		_box(surface, drift + rotated * Vector3(0, y, 0.181), Vector3(0.47, 0.067, 0.038), turn, WOOD.lerp(BLEACH, 0.24 + i * 0.15))
		_box(surface, drift + rotated * Vector3(0, 0.172, (i - 1.5) * 0.085), Vector3(0.49, 0.027, 0.077), turn, WOOD.lerp(BLEACH, 0.23 + i * 0.12))
	for x: float in [-0.178, 0.178]:
		_box(surface, drift + rotated * Vector3(x, 0.008, 0.212), Vector3(0.036, 0.337, 0.021), turn, TEAL)
		_box(surface, drift + rotated * Vector3(x, 0.195, 0), Vector3(0.036, 0.030, 0.36), turn, TEAL)
	_box(surface, Vector3(-0.36, 0.035, 0.16), Vector3(0.32, 0.059, 0.115), Vector3(0.13, -0.32, -0.08), BLEACH)
	_add_static(surface)

func _surface() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface

func _add_static(surface: SurfaceTool) -> void:
	surface.generate_normals()
	var model := MeshInstance3D.new()
	model.mesh = surface.commit()
	model.material_override = _finish(false)
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_event_root.add_child(model)

func _finish(unshaded: bool) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.roughness = 0.90
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	if unshaded:
		finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return finish

func _beam(surface: SurfaceTool, from: Vector3, to: Vector3, width: float, shade: Color) -> void:
	var d := to - from
	var y := d.normalized()
	var x := Vector3.FORWARD.cross(y).normalized()
	var z := x.cross(y).normalized()
	_block(surface, (from + to) * 0.5, Vector3(width, d.length(), width), Basis(x, y, z), shade)

func _box(surface: SurfaceTool, at: Vector3, dims: Vector3, turn: Vector3, shade: Color) -> void:
	_block(surface, at, dims, Basis.from_euler(turn), shade)

func _block(surface: SurfaceTool, at: Vector3, dims: Vector3, orientation: Basis, shade: Color) -> void:
	var points := PackedVector3Array()
	for y: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			for x: float in [-0.5, 0.5]:
				points.append(at + orientation * (Vector3(x, y, z) * dims))
	var faces := [[0, 1, 3, 2],[4, 6, 7, 5],[0, 4, 5, 1],[2, 3, 7, 6],[0, 2, 6, 4],[1, 5, 7, 3]]
	for i in faces.size():
		var f: Array = faces[i]
		var tint := shade.darkened(0.11) if i in [2, 4] else shade
		_triangle(surface, points[f[0]], points[f[1]], points[f[2]], tint)
		_triangle(surface, points[f[0]], points[f[2]], points[f[3]], tint)

func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	surface.set_color(color)
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
