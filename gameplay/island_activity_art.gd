extends Node3D
## Cosmetic district survey stones and post board. No interaction or state authority.

const Activities = preload("res://economy/isle_activities.gd")
const OpenMap = preload("res://gameplay/open_map.gd")
const PALETTES := ["#397e83", "#618451", "#b36b48", "#66698d"]
const STONE_TONES := ["#979fa0", "#aa9d79", "#b79b87", "#9393a1"]

var _survey_mask := 0
var _courier_done := 0
var _courier_active := false
var _stations: Node3D
var _stamps: Array[Label3D] = []
var _badges: Array[MeshInstance3D] = []
var _courier_flags: Array[MeshInstance3D] = []
var _courier_flag_indices: Array[int] = []
var _board_labels: Array[Label3D] = []
var _materials: Dictionary = {}

func _ready() -> void:
	_rebuild()

func update_state(survey_mask: int, courier_done: int, courier_active: bool) -> void:
	if _survey_mask == survey_mask and _courier_done == courier_done and _courier_active == courier_active:
		return
	_survey_mask = survey_mask
	_courier_done = courier_done
	_courier_active = courier_active
	if is_node_ready():
		_refresh()

func _rebuild() -> void:
	if is_instance_valid(_stations):
		remove_child(_stations)
		_stations.queue_free()
	_stamps.clear()
	_badges.clear()
	_courier_flags.clear()
	_courier_flag_indices.clear()
	_board_labels.clear()
	_stations = Node3D.new()
	_stations.name = "IslandActivityMarkers"
	add_child(_stations)
	for i in Activities.SURVEYS.size():
		_build_survey(i, Activities.SURVEYS[i])
	_build_post(Activities.COURIER_ORIGIN)
	_refresh()

func _at_location(exact: Vector2, position_offset: Vector2, toward_market: bool) -> Node3D:
	var at := exact + position_offset
	var stand := Node3D.new()
	_stations.add_child(stand)
	stand.position = Vector3(at.x, OpenMap.ground_y(at) - 0.035, at.y)
	if toward_market and exact.length_squared() > 0.01:
		var approach := -exact.normalized()
		stand.rotation.y = atan2(approach.x, approach.y)
	return stand

func _build_survey(i: int, exact: Vector2) -> void:
	var direction := (-exact).normalized()
	var trail_side := Vector2(direction.y, -direction.x)
	var stand := _at_location(exact, trail_side * (0.56 if i % 2 == 0 else -0.56), true)
	stand.name = "DistrictMarker%d" % (i + 1)
	var stone := Color(STONE_TONES[i])
	var tint := Color(PALETTES[i])
	_cylinder(stand, Vector3(0, 0.119, 0), 0.371, 0.421, 0.238, _finish(stone.darkened(0.13)), 7)
	_cylinder(stand, Vector3(0, 0.229, 0), 0.312, 0.372, 0.105, _finish(stone.lightened(0.09)), 7)
	var shaft := _cylinder(stand, Vector3(0, 0.585, 0), 0.172, 0.228, 0.727, _finish(stone), 6)
	shaft.rotation.y = 0.21 + i * 0.27
	_cylinder(stand, Vector3(0, 0.918, 0), 0.236, 0.198, 0.124, _finish(stone.lightened(0.13)), 6)
	_box(stand, Vector3(0, 1.099, 0), Vector3(0.90, 0.283, 0.154), _finish(Color("#d4c6a9")))
	_box(stand, Vector3(0, 1.102, 0), Vector3(0.853, 0.241, 0.180), _finish(tint))
	for side: int in [1, -1]:
		var face := Node3D.new()
		stand.add_child(face)
		face.rotation.y = 0.0 if side == 1 else PI
		_badges.append(_box(face, Vector3(-0.324, 1.104, 0.099), Vector3(0.092, 0.091, 0.016), _finish(tint.lightened(0.34))))
		_stamps.append(_tag(face, str(i + 1), Vector3(-0.324, 1.104, 0.112), 0.115, Color("#f9f0dc"), 0.0025))
		_tag(face, Activities.DISTRICT_NAMES[i], Vector3(0.051, 1.115, 0.101), 0.608, Color("#fff4d8"), 0.00215)
		_tag(face, "V · Осмотр", Vector3(0.051, 1.026, 0.101), 0.608, Color("#e8e2c9"), 0.00115)
	if Activities.COURIER_SURVEY_INDICES.has(i):
		# Side-mounted mailbox socket; the stone itself remains the survey sign.
		var socket := Vector3(0.30, 0.765, 0)
		_box(stand, socket, Vector3(0.32, 0.235, 0.26), _finish(Color("#655640")))
		_box(stand, socket + Vector3(0, 0.117, 0), Vector3(0.339, 0.045, 0.279), _finish(Color("#bc8d55")))
		for side: int in [-1, 1]:
			_envelope(stand, socket + Vector3(0, 0, side * 0.143), side, 0.109)
		_courier_flags.append(_box(stand, socket + Vector3(0.162, 0.06, 0), Vector3(0.025, 0.153, 0.106), _finish(Color("#dda65d"))))
		_courier_flag_indices.append(Activities.COURIER_SURVEY_INDICES.find(i))

func _build_post(exact: Vector2) -> void:
	var board := _at_location(exact, Vector2(-0.52, -0.16), false)
	board.name = "HarborPostBoard"
	var wood := _finish(Color("#76563c"))
	var trim := _finish(Color("#c5a26c"))
	var navy := _finish(Color("#274f59"))
	for x: float in [-0.38, 0.38]:
		_box(board, Vector3(x, 0.585, 0), Vector3(0.082, 1.28, 0.105), wood)
		_box(board, Vector3(x, 0.073, 0), Vector3(0.127, 0.160, 0.143), trim)
	_box(board, Vector3(0, 1.075, 0), Vector3(0.95, 0.489, 0.125), trim)
	_box(board, Vector3(0, 1.073, 0), Vector3(0.884, 0.424, 0.146), navy)
	_box(board, Vector3(0, 1.338, 0), Vector3(1.002, 0.048, 0.224), _finish(Color("#ac724e")))
	for side: int in [1, -1]:
		var face := Node3D.new()
		board.add_child(face)
		face.rotation.y = 0.0 if side == 1 else PI
		_envelope(face, Vector3(-0.33, 1.14, 0.083), 1, 0.138)
		_tag(face, "ОСТРОВНАЯ ПОЧТА", Vector3(0.066, 1.148, 0.084), 0.589, Color("#fff0cf"), 0.0024)
		_box(face, Vector3(0, 1.056, 0.078), Vector3(0.77, 0.006, 0.009), trim)
		_board_labels.append(_tag(face, "", Vector3(0, 0.977, 0.084), 0.785, Color("#a9e3ce"), 0.00225))

func _refresh() -> void:
	for i in Activities.SURVEYS.size():
		var known := (_survey_mask & (1 << i)) != 0
		for side in 2:
			var j := i * 2 + side
			_stamps[j].text = "✓" if known else str(i + 1)
			_badges[j].material_override = _finish(Color("#387b62") if known else Color(PALETTES[i]).lightened(0.34))
	for j in _courier_flags.size():
		var route_id := _courier_flag_indices[j]
		var delivered := _courier_done > route_id
		var active := _courier_active and route_id == _courier_done
		_courier_flags[j].material_override = _finish(Color("#438d72") if delivered else (Color("#e6bc65") if active else Color("#876a50")))
		_courier_flags[j].rotation.x = -PI * 0.5 if delivered else (0.0 if active else -0.37)
	var count := clampi(_courier_done, 0, Activities.COURIER_SURVEY_INDICES.size())
	for label: Label3D in _board_labels:
		label.text = "В пути  ·  %d / %d" % [count, Activities.COURIER_SURVEY_INDICES.size()] if _courier_active else "V · Доставлено: %d / %d" % [count, Activities.COURIER_SURVEY_INDICES.size()]
		_fit(label, 0.785, 0.0020)

func _envelope(parent: Node3D, at: Vector3, side: int, width: float) -> void:
	_box(parent, at, Vector3(width, width * 0.66, 0.013), _finish(Color("#ead2a0")))
	for arm: int in [-1, 1]:
		var fold := _box(parent, at + Vector3(arm * width * 0.206, width * 0.098, side * 0.009), Vector3(width * 0.49, 0.007, 0.006), _finish(Color("#98744c")))
		fold.rotation.z = arm * 0.47

func _finish(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if _materials.has(key):
		return _materials[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.81
	_materials[key] = mat
	return mat

func _tag(parent: Node3D, words: String, at: Vector3, max_width: float, color: Color, pixels: float) -> Label3D:
	var tag := preload("res://gameplay/boardwalk_print/printed_sign.gd").new()
	tag.font_size = 48
	tag.outline_size = 0
	tag.text = words
	tag.modulate = color
	tag.shaded = false
	_fit(tag, max_width, pixels)
	tag.position = at
	parent.add_child(tag)
	return tag

func _place(parent: Node3D, at: Vector3, mesh: Mesh, material: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = material
	item.position = at
	parent.add_child(item)
	return item

func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _place(parent, at, mesh, material)

func _cylinder(parent: Node3D, at: Vector3, top: float, bottom: float, size: float, material: Material, sides: int) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = size
	mesh.radial_segments = sides
	mesh.rings = 0
	return _place(parent, at, mesh, material)

func _fit(tag: Label3D, max_width: float, pixels: float) -> void:
	var width := ThemeDB.fallback_font.get_string_size(tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tag.font_size).x
	tag.pixel_size = minf(pixels, max_width / maxf(1.0, width))
