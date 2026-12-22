extends Node3D
## Presentation of the authoritative three mainland lots. Only the private
## brush set on these designated parcels disappears when a plot is cleared.
const Lots = preload("res://economy/isle_build_lots.gd")
const Map = preload("res://gameplay/open_map.gd")
const Plants = preload("res://gameplay/north_plant_meshes.gd")
const Printed = preload("res://gameplay/boardwalk_print/printed_sign.gd")
const Buildings = preload("res://gameplay/plot_building_art.gd")
const ROOT_NAME := &"MainlandPlotDressing"
const RAW_ACCENT := Color("#af8750")
const OPEN_ACCENT := Color("#4c8579")
const COMPLETED_ACCENT := Color("#376d83")

var _plots: Array[Dictionary] = []
var _timber: StandardMaterial3D
var _terrain_finish: StandardMaterial3D
var _plant_finish: StandardMaterial3D
var _rock_finish: StandardMaterial3D
var _rope_finish: StandardMaterial3D
var _plant_meshes := {}

static func populate(parent: Node3D) -> Node3D:
	var old := parent.get_node_or_null(NodePath(ROOT_NAME)) as Node3D
	if old:
		return old
	var layer: Node3D = load("res://gameplay/mainland_plot_dressing.gd").new()
	layer.name = ROOT_NAME
	parent.add_child(layer)
	return layer

func _ready() -> void:
	_timber = _material(Color("#875c42"))
	_terrain_finish = _material(Color.WHITE)
	_terrain_finish.vertex_color_use_as_albedo = true
	_plant_finish = _material(Color.WHITE)
	_plant_finish.vertex_color_use_as_albedo = true
	_plant_finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	_rock_finish = _material(Color("#8d826b"))
	_rope_finish = _material(Color("#cab184"))
	_plant_meshes = Plants.meshes()
	for id in Lots.PLOT_COUNT:
		_plots.append(_make(id))
	set_plot_state(Lots.initial(), 0)

func set_plot_state(stages: Array, survey_mask: int) -> void:
	for id in mini(stages.size(), _plots.size()):
		var plot: Dictionary = _plots[id]
		var stage := int(stages[id])
		var surveyed := Lots.surveyed(id, survey_mask)
		if int(plot.stage) == stage and bool(plot.surveyed) == surveyed:
			continue
		var stage_changed := int(plot.stage) != stage
		plot.stage = stage
		plot.surveyed = surveyed
		plot.brush.visible = stage == Lots.RAW
		plot.staking.visible = stage < 2
		plot.ground_finish.visible = stage >= Lots.CLEARED
		var title: Label3D = plot.title
		var status: Label3D = plot.status
		var kind := Lots.building_for(stage)
		# Printed sign caches its material when the tint changes.
		status.modulate = Color("#eed6a4") if not surveyed else (Color("#f9e7bc") if stage < 2 else Color("#ffedc7"))
		if not surveyed:
			status.text = "НУЖНА РАЗВЕДКА"
			status.painted_face_color = RAW_ACCENT.darkened(0.25)
		elif stage == Lots.RAW:
			status.text = "МОЖНО РАСЧИСТИТЬ"
			status.painted_face_color = RAW_ACCENT.darkened(0.16)
		elif stage == Lots.CLEARED:
			status.text = "ПЛАН СТРОЙКИ"
			status.painted_face_color = OPEN_ACCENT.darkened(0.18)
		else:
			status.text = String(Lots.BUILDING_NAMES[kind]).to_upper()
			status.painted_face_color = COMPLETED_ACCENT
		title.call(&"sync")
		status.call(&"sync")
		if stage_changed:
			_build_shell(id, kind, plot.shell)

func _make(id: int) -> Dictionary:
	var site := Node3D.new()
	site.name = "Plot%02d" % (id + 1)
	add_child(site)
	site.set_meta(&"plot_id", id)
	var brush := _group(site, "NativeBrush")
	var staking := _group(site, "SurveyStakes")
	var pad := _group(site, "ClearedPad")
	var shell := _group(site, "CompletedBuilding")
	_brush(id, brush)
	_fence(id, staking)
	var rect := Lots.footprint(id)
	_overlay(pad, rect.grow(-0.15), false)
	# Short tread to the notice, drawn along real terrain without a floating flat pad.
	var gate: Vector2 = Lots.STATIONS[id]
	var inner: Vector2 = Lots.CENTERS[id]
	var access_rect := Rect2(Vector2(gate.x - 0.62, minf(gate.y, inner.y)), Vector2(1.24, absf(gate.y - inner.y)))
	_overlay(site, access_rect, true)
	var yaw := float(Lots.FRONT_YAWS[id])
	var notice := _group(site, "PlotNotice")
	var at := gate + Vector2(1.05, 0).rotated(-yaw)
	notice.position = _at(at)
	notice.rotation.y = yaw
	for x: float in [-0.46, 0.46]:
		_box(notice, Vector3(x, 0.64, 0), Vector3(0.095, 1.33, 0.11), _timber)
	_box(notice, Vector3(0, 1.06, 0.022), Vector3(1.27, 0.57, 0.11), _timber)
	var title := _print(notice, Vector3(0,1.14,0.094), Vector2(1.16, 0.25),
		String(Lots.NAMES[id]).to_upper(), Color("#254c4b"))
	var status := _print(notice, Vector3(0,0.92,0.094), Vector2(1.16, 0.16), "НУЖНА РАЗВЕДКА", RAW_ACCENT.darkened(0.25))
	return {"brush": brush, "staking": staking, "ground_finish": pad, "shell": shell,
		"title": title, "status": status, "stage": -1, "surveyed": false}

func _build_shell(id: int, kind: int, node: Node3D) -> void:
	for old in node.get_children():
		node.remove_child(old)
		old.queue_free()
	if kind == Lots.NONE:
		return
	var center: Vector2 = Lots.CENTERS[id]
	var half := Buildings.body_size(kind) * 0.5
	var highest := Map.ground_y(center)
	var lowest := highest
	for x: float in [-1, 0, 1]:
		for z: float in [-1, 0, 1]:
			var y := Map.ground_y(center + Vector2(x, z) * half)
			highest = maxf(highest, y)
			lowest = minf(lowest, y)
	node.position = Vector3(center.x, highest - 0.01, center.y)
	node.rotation.y = float(Lots.FRONT_YAWS[id])
	Buildings.add_to(node, kind, 1, maxf(0.18, highest - lowest + 0.17))

func _brush(id: int, brush: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 39587 + id * 731
	var center: Vector2 = Lots.CENTERS[id]
	# Hand-authored placement seed only within this rect. The land budget
	# excludes large wild trees so no neighbouring plant has to disappear.
	var grasses: Array = _plant_meshes.get("meadow", [])
	var shrubs: Array = _plant_meshes.get("understory", [])
	var clump_mesh: Mesh = grasses[0] if not grasses.is_empty() else null
	var shrub_mesh: Mesh = shrubs[0] if not shrubs.is_empty() else clump_mesh
	for i in 34:
		var offset := Vector2(rng.randf_range(-2.87, 2.87), rng.randf_range(-2.25, 2.25))
		var at := center + offset
		var item := _mesh(brush, shrub_mesh if i < 7 else clump_mesh, _at(at), _plant_finish)
		if item:
			item.rotation.y = rng.randf_range(0, TAU)
			item.scale = Vector3.ONE * rng.randf_range(0.51, 0.93)
	for i in 7:
		var at := center + Vector2(rng.randf_range(-2.8, 2.8), rng.randf_range(-2.10, 2.10))
		var stone := SphereMesh.new()
		stone.radius = 0.5
		stone.height = 1.0
		stone.radial_segments = 8
		stone.rings = 4
		var mound := _mesh(brush, stone, _at(at) + Vector3.UP*0.04, _rock_finish)
		mound.scale = Vector3(rng.randf_range(0.21,0.42), rng.randf_range(0.14,0.33), rng.randf_range(0.21,0.46))
		mound.rotation.y = rng.randf_range(0, TAU)

func _fence(id: int, staking: Node3D) -> void:
	var rect := Lots.footprint(id).grow(-0.10)
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	var road_at_north := is_equal_approx(float(Lots.FRONT_YAWS[id]), PI)
	for corner: Vector2 in corners:
		var at := _at(corner)
		_box(staking, at + Vector3.UP*0.25, Vector3(0.065, 0.53, 0.065), _timber)
		_box(staking, at + Vector3.UP*0.42, Vector3(0.073, 0.08, 0.073), _rope_finish)
	for i in corners.size():
		if (i == 0 and road_at_north) or (i == 2 and not road_at_north):
			continue # gate side stays completely open
		var a := _at(corners[i]) + Vector3.UP*0.29
		var b := _at(corners[(i + 1) % corners.size()]) + Vector3.UP*0.29
		var tangent := b - a
		var beam := _box(staking, (a+b)*0.5, Vector3(0.021, 0.022, tangent.length()), _rope_finish)
		beam.quaternion = Quaternion(Vector3.BACK, tangent.normalized())

func _overlay(parent: Node3D, rect: Rect2, path: bool) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid := Vector2i((rect.size / 0.38).ceil()).max(Vector2i.ONE)
	for j in grid.y:
		for i in grid.x:
			var a := rect.position + Vector2(i,j) / Vector2(grid) * rect.size
			var b := rect.position + Vector2(i+1,j) / Vector2(grid) * rect.size
			var c := rect.position + Vector2(i+1,j+1) / Vector2(grid) * rect.size
			var d := rect.position + Vector2(i,j+1) / Vector2(grid) * rect.size
			for p: Vector2 in [a,b,c,a,c,d]:
				var wave := 0.5+0.5*sin(p.x*3.1 + p.y*2.7 + 0.3*sin(p.y*8.6))
				var sand := Color("#b09b74").lerp(Color("#bba077"), wave)
				mesh.set_color(sand.lightened(0.035) if path else sand)
				mesh.add_vertex(_at(p) + Vector3.UP*(0.024 if path else 0.038))
	mesh.generate_normals()
	var laid := _mesh(parent, mesh.commit(), Vector3.ZERO, _terrain_finish)
	laid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _at(at: Vector2) -> Vector3:
	return Vector3(at.x, Map.ground_y(at), at.y)

func _group(parent: Node3D, title: String) -> Node3D:
	var node := Node3D.new()
	node.name = title
	parent.add_child(node)
	return node

func _mesh(parent: Node3D, geometry: Mesh, position: Vector3, finish: Material) -> MeshInstance3D:
	if geometry == null:
		return null
	var node := MeshInstance3D.new()
	node.mesh = geometry
	node.position = position
	node.material_override = finish
	parent.add_child(node)
	return node

func _box(parent: Node3D, position: Vector3, size: Vector3, finish: Material) -> MeshInstance3D:
	var geometry := BoxMesh.new()
	geometry.size = size
	return _mesh(parent, geometry, position, finish)

func _material(color: Color) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	finish.roughness = 0.91
	return finish

func _print(parent: Node3D, position: Vector3, size: Vector2, text: String, color: Color) -> Label3D:
	var label := Printed.new()
	label.position = position
	label.font_size = 26
	label.pixel_size = 0.005
	label.text = text
	label.painted_face_size = size
	label.painted_face_color = color
	label.modulate = Color("#f9e7bc")
	parent.add_child(label)
	return label
