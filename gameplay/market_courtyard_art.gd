extends Node3D
## Cosmetic courtyard beside the workshop. The shopping inputs, stage ownership,
## NPC routes and pipe stay entirely in their existing scripts.
const ROOT_NAME := &"MarketCourtyard"
const SOURCE := "res://gameplay/market_courtyard_art.gd"
const Map = preload("res://gameplay/open_map.gd")
const TradeBase = preload("res://gameplay/trade_base_layout.gd")
const Surfaces = preload("res://gameplay/coast_surfaces.gd")
const WEAR_COLOR := Color("#a98259")
const STENCIL := Color("#d0af81")

var _terrain := Callable()
var _level := 0
var _tier: Node3D

static func populate(parent: Node3D, terrain_height: Callable) -> Node3D:
	var old := parent.get_node_or_null(NodePath(ROOT_NAME)) as Node3D
	if is_instance_valid(old):
		return old
	var scene := load(SOURCE) as GDScript
	var courtyard := scene.new() as Node3D
	courtyard.name = ROOT_NAME
	courtyard.set("_terrain", terrain_height)
	parent.add_child(courtyard)
	return courtyard

func _ready() -> void:
	_worn_sand()
	_queue_edge()
	_rebuild_tier()

func set_level(stall_level: int) -> void:
	var level := clampi(stall_level, 0, 2)
	if level == _level:
		return
	_level = level
	if is_node_ready():
		_rebuild_tier()

func _rebuild_tier() -> void:
	if is_instance_valid(_tier):
		remove_child(_tier)
		_tier.queue_free()
	_tier = Node3D.new()
	_tier.name = &"ShopStageCourtyard"
	add_child(_tier)
	# All raised storage stays behind the left workshop wall, not in doors or
	# interactions. Maturing market stages reuse the same storage footprint.
	var wood := Surfaces.wood()
	if _level > 0:
		var width := 0.79 if _level == 1 else 1.06
		var rows := 4 if _level == 1 else 6
		var board_size := Vector3(width, 0.026, 0.12)
		var mat_finish := wood.duplicate() as ShaderMaterial
		mat_finish.set_shader_parameter("half_size", board_size * 0.5)
		mat_finish.set_shader_parameter("age", 0.63)
		for i in rows:
			var z := 1.70 - float(i) * 0.132
			var at := Vector2(sin(float(i)*3.2)*0.012, z) + TradeBase.WORKSHOP_SHIFT
			var piece := _box(_tier, board_size, _at(at, 0.019), mat_finish)
			piece.name = "EntranceSlat%d" % i
			piece.rotation.y = 0.012 * sin(float(i) * 4.8)
		if _level == 2:
			var bundle := _wood_bundle(Vector2(-1.22, 3.40) + TradeBase.WORKSHOP_SHIFT, wood)
			bundle.name = &"SupplyCrate"
			bundle.rotation.y = 0.21
	_basket(Vector2(-1.45 if _level == 2 else -1.32, 3.63 if _level == 2 else 3.45) + TradeBase.WORKSHOP_SHIFT, 0.12)

func _worn_sand() -> void:
	var at := Vector2(-0.02, 1.34) + TradeBase.WORKSHOP_SHIFT
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_smooth_group(0)
	for col in 8:
		for row in 9:
			var a := Vector2(float(col) / 8.0, float(row) / 9.0)
			var b := Vector2(float(col + 1) / 8.0, float(row + 1) / 9.0)
			var uv := [a, Vector2(b.x,a.y), b, a, b, Vector2(a.x,b.y)]
			for sample: Vector2 in uv:
				var q := (sample - Vector2.ONE * 0.5) * 2.0
				var grain := 0.81 + 0.19 * cos(q.y * 8.3 + q.x * 2.6)
				var softness := maxf(0.0, 1.0 - pow(absf(q.x), 2.4) - pow(absf(q.y), 2.0))
				var tone := WEAR_COLOR
				tone.a = 0.40 * softness * grain
				var p := at + q * Vector2(0.55,0.455)
				_v(mesh, _at(p, 0.0105), tone)
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	finish.roughness = 0.96
	_finish(self, &"CompactedWorkshopSand", mesh, finish)

func _queue_edge() -> void:
	# Three worn ticks sit parallel to the queue, not on it. Existing checkout
	# arrows/photo marks and the dock footpath remain entirely untouched.
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var center := TradeBase.QUEUE_HEAD + Vector2(-.42, .24) + TradeBase.QUEUE_STEP * (float(i) * .27)
		for flake in 3:
			var p := center + Vector2(float(flake) * 0.035 - 0.035, sin(float(flake+i))*0.009)
			var a := _at(p + Vector2(-0.022,-0.012), 0.0125)
			var b := _at(p + Vector2(0.024,-0.016), 0.0125)
			var c := _at(p + Vector2(0.016,0.017), 0.0125)
			var d := _at(p + Vector2(-0.016,0.012), 0.0125)
			var color := STENCIL
			color.a = 0.53 - float(flake) * 0.045
			for vertex: Vector3 in [a,b,c,a,c,d]:
				_v(mesh, vertex, color)
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	finish.roughness = 0.90
	_finish(self, &"QueueEdgeStencils", mesh, finish)

func _basket(at: Vector2, height: float) -> void:
	var base := _at(at, 0.015)
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 16
	for tier in 5:
		var span := 0.102 + tier * 0.006
		var top := 0.102 + (tier + 1) * 0.006
		for i in SIDES:
			var a := TAU*float(i)/SIDES
			var b := TAU*float(i+1)/SIDES
			var low_y := height * float(tier) / 5.0
			var high_y := height * float(tier+1) / 5.0
			var v0 := Vector3(cos(a)*span, low_y, sin(a)*span*0.81)
			var v1 := Vector3(cos(b)*span, low_y, sin(b)*span*0.81)
			var v2 := Vector3(cos(b)*top, high_y, sin(b)*top*0.81)
			var v3 := Vector3(cos(a)*top, high_y, sin(a)*top*0.81)
			var tint := Color("#b99562").lerp(Color("#876749"), 0.22 + 0.21*float((i+tier)%2))
			for vertex: Vector3 in [v0,v1,v2,v0,v2,v3]:
				_v(mesh, base+vertex, tint)
	var wicker := StandardMaterial3D.new()
	wicker.vertex_color_use_as_albedo = true
	wicker.vertex_color_is_srgb = true
	wicker.cull_mode = BaseMaterial3D.CULL_DISABLED
	wicker.roughness = 0.91
	_finish(_tier, &"WorkshopWicker", mesh, wicker)
	var clutter := StandardMaterial3D.new()
	clutter.albedo_color = Color("#718c79")
	clutter.roughness = 0.95
	_box(_tier, Vector3(0.107, 0.028, 0.10), base + Vector3(0, 0.043, 0), clutter).rotation.y = -0.51

func _wood_bundle(at: Vector2, wood: Material) -> Node3D:
	var crate := Node3D.new()
	crate.position = _at(at, 0.012)
	_tier.add_child(crate)
	var body := Vector3(0.34,0.139,0.26)
	var crate_finish := wood.duplicate() as ShaderMaterial
	crate_finish.set_shader_parameter("half_size", body * 0.5)
	crate_finish.set_shader_parameter("age", 0.76)
	_box(crate, body, Vector3(0,0.077,0), crate_finish)
	for x in [-0.119,0.119]:
		_box(crate, Vector3(0.033,0.15,0.034), Vector3(x,0.074,0.133), wood)
	var strip := StandardMaterial3D.new()
	strip.albedo_color = Color("#527b76")
	strip.roughness = 0.83
	_box(crate, Vector3(0.064,0.034,0.006), Vector3(0,0.095,0.130), strip)
	return crate

func _at(at: Vector2, height: float) -> Vector3:
	var ground := float(_terrain.call(at)) if _terrain.is_valid() else Map.ground_y(at)
	return Vector3(at.x, ground + height, at.y)

func _v(mesh: SurfaceTool, at: Vector3, color: Color) -> void:
	mesh.set_color(color)
	mesh.add_vertex(at)

func _finish(parent: Node3D, title: StringName, mesh: SurfaceTool, material: Material) -> void:
	mesh.index()
	mesh.generate_normals()
	var instance := MeshInstance3D.new()
	instance.mesh = mesh.commit()
	instance.name = title
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)

func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	var model := MeshInstance3D.new()
	model.mesh = shape
	model.position = at
	model.material_override = material
	parent.add_child(model)
	return model
