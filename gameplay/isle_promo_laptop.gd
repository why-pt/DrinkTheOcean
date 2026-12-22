extends Node3D
## Cosmetic local-market ads terminal. It never uses an external service.
const SOURCE := "res://gameplay/isle_promo_laptop.gd"
const ROOT_NAME := &"IslePromoLaptop"
const SITE := preload("res://economy/island_tourism.gd").AD_TERMINAL_SITE
const Growth = preload("res://economy/market_growth.gd")
const Surfaces = preload("res://gameplay/coast_surfaces.gd")

var _level := 0
var _hinged_screen: Node3D
var _screen_motion: Tween
var _activity_light: StandardMaterial3D
var _is_in_use := false
var _readout: Label3D
var _off: StandardMaterial3D
var _on: StandardMaterial3D
var _bars: Array[MeshInstance3D] = []

static func populate(parent: Node3D, height_at: Callable) -> Node3D:
	var previous := parent.get_node_or_null(NodePath(ROOT_NAME)) as Node3D
	if previous != null:
		return previous
	var laptop := load(SOURCE).new() as Node3D
	laptop.name = ROOT_NAME
	var height := float(height_at.call(SITE)) if height_at.is_valid() else 0.0
	laptop.position = Vector3(SITE.x,height,SITE.y)
	laptop.rotation.y = -2.91
	parent.add_child(laptop)
	return laptop

func _ready() -> void:
	var wood := Surfaces.wood()
	var trim := _finish(Color("#785b48"),0.86)
	var steel := _finish(Color("#858e8b"),0.56,0.27)
	var graphite := _finish(Color("#304750"),0.55,0.13)
	var gasket := _finish(Color("#20343a"),0.72)
	var keys := _finish(Color("#e1ccac"),0.71)
	var terracotta := _finish(Color("#ad6c4a"),0.59)
	for side in [-1.0,1.0]:
		_box(self,Vector3(0.055,0.72,0.055),Vector3(side*0.252,0.357,-0.151),trim)
		_box(self,Vector3(0.055,0.72,0.055),Vector3(side*0.252,0.357,0.146),trim)
		_box(self,Vector3(0.048,0.083,0.37),Vector3(side*0.252,0.22,0),wood)
	for i in 4:
		_box(self,Vector3(0.144,0.065,0.419),Vector3(-0.219+0.146*float(i),0.73,0),wood)
	_box(self,Vector3(0.588,0.095,0.042),Vector3(0,0.696,0.166),trim)
	_box(self,Vector3(0.48,0.035,0.337),Vector3(0,0.782,0),steel)
	_box(self,Vector3(0.468,0.019,0.323),Vector3(0,0.799,0),graphite)
	_box(self,Vector3(0.406,0.005,0.124),Vector3(0,0.811,-0.014),gasket)
	for group in 2:
		var batch := SurfaceTool.new()
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		for row in (range(0,1) if group == 0 else range(1,4)):
			for col in 12:
				var blank := BoxMesh.new()
				blank.size = Vector3(0.027 if col < 11 else 0.033,0.004,0.017)
				var at := Vector3(-0.180+float(col)*0.032,0.816,-0.059+float(row)*0.025)
				batch.append_from(blank,0,Transform3D(Basis.IDENTITY,at))
		batch.set_material(keys if group == 0 else steel)
		var keyboard := MeshInstance3D.new()
		keyboard.mesh = batch.commit()
		add_child(keyboard)
	_box(self,Vector3(0.102,0.005,0.050),Vector3(0,0.812,0.105),steel)
	_box(self,Vector3(0.034,0.004,0.026),Vector3(0.182,0.813,0.108),terracotta)
	for x in [-0.181,0.181]:
		_box(self,Vector3(0.061,0.035,0.027),Vector3(x,0.812,-0.147),gasket)

	var screen := Node3D.new()
	screen.name = &"LaptopHingedScreen"
	_hinged_screen = screen
	add_child(screen)
	screen.position=Vector3(0,0.813,-0.151)
	screen.rotation.x = deg_to_rad(-15.0)
	_box(screen,Vector3(0.479,0.304,0.032),Vector3(0,0.151,0),graphite)
	_box(screen,Vector3(0.451,0.272,0.012),Vector3(0,0.150,0.021),gasket)
	var surface := _finish(Color("#234d59"),0.81)
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_box(screen,Vector3(0.421,0.235,0.004),Vector3(0,0.151,0.030),surface)
	_label(screen,"РЕКЛАМА",Vector3(0,0.219,0.035),Color("#fff0c8"),0.00225,37)
	_readout = _label(screen,"",Vector3(0,0.145,0.035),Color("#ddf2d3"),0.00155,32)
	_off = _finish(Color("#3a6671"),0.84)
	_on = _finish(Color("#e9ac66"),0.74)
	_off.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_on.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var sections := Growth.AD_PRICES.size()
	for i in sections:
		var step := 0.347 / float(sections)
		_bars.append(_box(screen,Vector3(step*0.82,0.026,0.003),
			Vector3(-0.1735+step*(float(i)+0.5),0.074,0.036),_off))
	_activity_light = _finish(Color("#537d73"), 0.55)
	_activity_light.emission_enabled = true
	_activity_light.emission = Color("#84f6cc")
	_activity_light.emission_energy_multiplier = 0.09
	_box(screen,Vector3(0.024,0.011,0.004),Vector3(0.160,0.040,0.030),_activity_light)
	_apply_level()

func set_interaction_active(active: bool) -> void:
	if not is_instance_valid(_hinged_screen) or active == _is_in_use:
		return
	_is_in_use = active
	if _screen_motion:
		_screen_motion.kill()
	_screen_motion = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	_screen_motion.tween_property(_hinged_screen, "rotation:x", deg_to_rad(-22.0 if active else -15.0), 0.20)
	_screen_motion.tween_property(_activity_light, "emission_energy_multiplier", 0.95 if active else 0.09, 0.15)

func set_ad_level(level: int) -> void:
	var next := clampi(level,0,Growth.AD_PRICES.size())
	if next == _level:
		return
	_level = next
	_apply_level()

func _apply_level() -> void:
	if not is_instance_valid(_readout):
		return
	_readout.text = "НЕ АКТИВНА" if _level == 0 else "УРОВЕНЬ %02d" % _level
	for i in _bars.size():
		_bars[i].material_override = _on if i < _level else _off

func _box(parent: Node3D, size: Vector3, at: Vector3, finish: Material) -> MeshInstance3D:
	var tile := BoxMesh.new()
	tile.size = size
	var node := MeshInstance3D.new()
	node.mesh = tile
	node.material_override = finish
	parent.add_child(node)
	node.position = at
	return node

func _label(parent: Node3D, word: String, at: Vector3, color: Color, px: float, glyph: int) -> Label3D:
	var label := preload("res://gameplay/boardwalk_print/printed_sign.gd").new()
	label.text=word
	label.position=at
	label.modulate=color
	label.font_size=glyph
	label.pixel_size=px
	label.outline_size=0
	parent.add_child(label)
	return label

func _finish(color: Color, roughness: float, metal := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color=color
	material.roughness=roughness
	material.metallic=metal
	return material
