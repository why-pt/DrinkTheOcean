extends Node3D
## Decorative tank fixture. Gauge uses authoritative fill, never owns water or interaction.
const Balance = preload("res://economy/balance.gd")
const AXIS := Vector3(0, 0, 1)
const GLASS_BOTTOM := 0.265
const GLASS_HEIGHT := 0.93
var level_label: Label3D
var capacity_label: Label3D
var empty_status: Label3D
var indicator: MeshInstance3D
var last_units := -1
var last_capacity := -1
var displayed_level := 0
var _cap_hinge: Node3D
var _cap_motion: Tween
var level_badge: Label3D
var level_plate: StandardMaterial3D
var reinforcement: Array[Node3D] = []
var prestige_hardware: Array[Node3D] = []
const FRAME_LEVELS := [2, 5, 8]
const LEVEL_PAINTS := [Color("#486264"), Color("#976740"), Color("#3d777a"), Color("#a67542")]

# Use the same physical datum for barrel, cap, gauge, water and collision centre.
static func site() -> Vector3:
	var frame := Balance.TRADE_TANK + Vector2(-0.32, -0.30)
	return Vector3(frame.x, preload("res://gameplay/open_map.gd").ground_y(frame), frame.y)

func _ready() -> void:
	position = site()
	var navy := _material(Color("#25474f"), 0.71)
	var brass := _material(Color("#e1af65"), 0.38, 0.38)
	var steel := _material(Color("#768e91"), 0.49, 0.34)
	var enamel := _material(Color("#378389"), 0.42, 0.12)
	var inlay := _material(Color("#4b9998"), 0.73)
	var pale := Color("#fff1cc")
	# Recessed sight glass: teal liquid remains island-owned behind the lens.
	var glass := _material(Color(0.61, 0.86, 0.83, 0.11), 0.23)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var lens := _box(Vector3(0.081, 0.925, 0.007), Vector3(0.0, 0.73, 0.558), glass)
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glass_glint := _material(Color("#a9cfbc"), 0.31)
	_box(Vector3(0.006, 0.89, 0.007), Vector3(-0.035, 0.73, 0.560), glass_glint)
	for y in [0.252, 1.206]:
		_box(Vector3(0.117, 0.042, 0.049), Vector3(0, y, 0.537), navy)
		for x in [-0.037, 0.037]:
			_round(Vector3(x, y, 0.564), 0.009, 0.006, brass, AXIS)
	for i in 11:
		var y := GLASS_BOTTOM + GLASS_HEIGHT * float(i) / 10.0
		var major := i % 5 == 0
		_box(Vector3(0.027 if major else 0.014, 0.007, 0.008), Vector3(-0.104, y, 0.540), brass)
		if major:
			_text(str(i*10) + "%", Vector3(-0.153, y, 0.542), pale, 0.00160, 27)
	indicator = _box(Vector3(0.060, 0.018, 0.009), Vector3(0.0, GLASS_BOTTOM, 0.568), glass_glint)
	indicator.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# The gauge range is meaningful after tank upgrades: exact measured mL as litres.
	var panel_center := Vector3(-0.313, 0.985, 0.438)
	var panel := Node3D.new()
	add_child(panel)
	panel.position = panel_center
	panel.rotation.y = -0.45
	_box(Vector3(0.315, 0.260, 0.022), Vector3.ZERO, navy, 0.0, panel)
	_box(Vector3(0.299, 0.241, 0.012), Vector3(0,0,0.015), enamel, 0.0, panel)
	_text("ВОДА В БАКЕ", Vector3(0, 0.076, 0.024), pale, 0.00175, 27, 0.0, panel)
	level_label = _text("0 л", Vector3(0, 0.014, 0.024), pale, 0.00225, 30, 0.0, panel)
	capacity_label = _text("", Vector3(0, -0.049, 0.024), pale, 0.00145, 28, 0.0, panel)
	empty_status = _text("", Vector3(0, -0.091, 0.024), Color("#ffe4aa"), 0.0011, 24, 0.0, panel)
	for x in [-0.137, 0.137]:
		for y in [-0.104, 0.104]:
			_round(Vector3(x, y, 0.025), 0.007, 0.006, brass, AXIS, panel)

	# Rinse filter set against the front-left wall, never protrudes past tank skids.
	var filter_at := Vector3(-0.416, 0.555, 0.260)
	var ceramic := _material(Color("#bdb498"), 0.63)
	var red := _material(Color("#b57556"), 0.53, 0.14)
	_round(filter_at, 0.071, 0.247, steel)
	_round(filter_at + Vector3(0.0,-0.040,0.0), 0.074, 0.162, ceramic)
	for y in [0.436, 0.668]:
		var joint := Vector3(filter_at.x,y,filter_at.z)
		_round(joint, 0.087, 0.047, navy)
		_round(joint + Vector3.UP*0.006, 0.090, 0.012, brass)
	for y in [0.489, 0.539, 0.589]:
		_round(Vector3(filter_at.x,y,filter_at.z), 0.076, 0.010, steel)
	_pipe(Vector3(-0.416,0.684,0.260), Vector3(-0.416,0.747,0.260), 0.033, steel)
	_pipe(Vector3(-0.416,0.747,0.260), Vector3(-0.336,0.747,0.297), 0.034, steel)
	_pipe(Vector3(-0.416,0.414,0.260), Vector3(-0.416,0.340,0.260), 0.034, steel)
	_pipe(Vector3(-0.416,0.340,0.260), Vector3(-0.366,0.325,0.293), 0.034, steel)
	_round(Vector3(-0.416,0.745,0.260), 0.042, 0.047, brass)
	_round(Vector3(-0.416,0.346,0.260), 0.041, 0.038, brass)
	var filter_face := Vector3(-0.446,0.560,0.329)
	_box(Vector3(0.119,0.073,0.012), filter_face, navy, -0.45)
	_text("ФИЛЬТР", filter_face + Vector3(-0.007,0,0.012), pale, 0.00116, 22, -0.45)
	_box(Vector3(0.100,0.012,0.011), filter_face + Vector3(-0.004,-0.025,0.007), red, -0.45)
	# Collar and gasket connect the real outlet to the existing spout.
	_round(Vector3(0.23,0.35,0.437), 0.081, 0.041, steel, AXIS)
	_round(Vector3(0.23,0.35,0.458), 0.066, 0.013, navy, AXIS)
	_round(Vector3(0.23,0.199,0.64), 0.056, 0.024, navy)
	# Tap catch tray and a sturdy bracket. Flush behind the front spout.
	_box(Vector3(0.28, 0.060, 0.25), Vector3(0.23, 0.115, 0.601), navy)
	_box(Vector3(0.252, 0.018, 0.224), Vector3(0.23, 0.151, 0.601), steel)
	for i in 6:
		_box(Vector3(0.013, 0.008, 0.172), Vector3(0.137 + 0.037 * i, 0.162, 0.601), navy)
	for x in [0.145, 0.315]:
		_box(Vector3(0.028, 0.038, 0.156), Vector3(x, 0.056, 0.535), steel).rotation.x = -0.46
		_round(Vector3(x, 0.125, 0.731), 0.008, 0.005, brass, AXIS)
	# Reinforced fill cap on the lid, with hand-grip and rolled base.
	_round(Vector3(0.0, 1.335, 0.0), 0.112, 0.024, navy)
	_cap_hinge = Node3D.new()
	_cap_hinge.name = &"FillCapHinge"
	_cap_hinge.position = Vector3(0.0, 1.351, -0.091)
	add_child(_cap_hinge)
	_round(Vector3(0.0, 0.002, 0.091), 0.103, 0.018, enamel, Vector3.UP, _cap_hinge)
	_round(Vector3(0.0, 1.336, 0.003), 0.077, 0.011, navy)
	for x in [-0.055, 0.055]:
		_box(Vector3(0.022, 0.041, 0.038), Vector3(x, 0.028, 0.091), steel, 0.0, _cap_hinge)
	_box(Vector3(0.135, 0.026, 0.05), Vector3(0, 0.051, 0.091), inlay, 0.0, _cap_hinge)
	for j in 4:
		_box(Vector3(0.014, 0.003, 0.044), Vector3(-0.045 + 0.030 * j, 0.065, 0.091), navy, 0.0, _cap_hinge)

	_build_level_hardware(navy, steel, brass, pale)
	_apply_level()
	if last_units >= 0:
		var units := last_units
		var capacity := last_capacity
		last_units = -1
		update_fill(units, capacity)

func play_fill_accepted() -> void:
	if not is_instance_valid(_cap_hinge):
		return
	if _cap_motion:
		_cap_motion.kill()
	_cap_motion = create_tween().set_trans(Tween.TRANS_SINE)
	_cap_motion.tween_property(_cap_hinge, "rotation:x", -1.02, 0.24).set_ease(Tween.EASE_OUT)
	_cap_motion.tween_interval(0.31)
	_cap_motion.tween_property(_cap_hinge, "rotation:x", 0.0, 0.28).set_ease(Tween.EASE_IN_OUT)

func reset_interaction_motion() -> void:
	if _cap_motion:
		_cap_motion.kill()
	if is_instance_valid(_cap_hinge):
		_cap_hinge.rotation.x = 0.0

func set_level(level: int) -> void:
	var safe_level := clampi(level, 0, 9)
	if displayed_level == safe_level:
		return
	displayed_level = safe_level
	_apply_level()

func _apply_level() -> void:
	if not is_instance_valid(level_badge):
		return
	var finish := 0
	for i in reinforcement.size():
		reinforcement[i].visible = displayed_level >= FRAME_LEVELS[i]
		if reinforcement[i].visible:
			finish = i + 1
	for i in prestige_hardware.size():
		prestige_hardware[i].visible = displayed_level == i + 8
	level_plate.albedo_color = (Color("#9a652e") if displayed_level == 8
		else (Color("#28667d") if displayed_level == 9 else LEVEL_PAINTS[finish]))
	level_badge.text = "%02d" % (displayed_level + 1)

func _build_level_hardware(navy: Material, steel: Material, brass: Material, pale: Color) -> void:
	# Facing the approach on the outlet side, away from the glass and fill sign.
	var badge := Node3D.new()
	add_child(badge)
	badge.position = Vector3(0.281, 0.924, 0.477)
	badge.rotation.y = 0.21
	level_plate = _material(LEVEL_PAINTS[0], 0.48, 0.18)
	_box(Vector3(0.197, 0.176, 0.023), Vector3.ZERO, navy, 0.0, badge)
	_box(Vector3(0.177, 0.156, 0.012), Vector3(0,0,0.016), level_plate, 0.0, badge)
	_text("БАК", Vector3(0,0.041,0.025), pale, 0.00113, 30, 0.0, badge)
	level_badge = _text("", Vector3(0,-0.021,0.025), pale, 0.00188, 42, 0.0, badge)
	for x in [-0.081, 0.081]:
		for y in [-0.066, 0.066]:
			_round(Vector3(x,y,0.026), 0.007, 0.005, brass, AXIS, badge)
	for _i in FRAME_LEVELS:
		var frame := Node3D.new()
		add_child(frame)
		reinforcement.append(frame)
	# Level 3+: side skid shoes and supporting feet on the old wood frame.
	for side in [-1.0, 1.0]:
		var early := reinforcement[0]
		var mid := reinforcement[1]
		var late := reinforcement[2]
		_box(Vector3(0.102,0.042,0.115), Vector3(side*0.473,0.153,0.437), steel, 0.0, early)
		_box(Vector3(0.048,0.134,0.064), Vector3(side*0.465,0.209,0.398), navy, -side*0.10, early).rotation.z = -side*0.24
		_round(Vector3(side*0.476,0.158,0.496),0.012,0.010,brass,AXIS,early)
		# Level 6+: upright collar straps outside the scale, clamped to existing rings.
		var at := Vector3(side*0.466,0.695,0.182)
		_box(Vector3(0.047,0.725,0.040), at, steel, side*0.82, mid)
		for y in [0.382,0.997]:
			_box(Vector3(0.070,0.047,0.044), Vector3(at.x,y,at.z+0.006), navy, side*0.82, mid)
			_round(Vector3(at.x,y,at.z+0.034),0.010,0.008,brass,AXIS,mid)
		# Level 9+: removable shoulder handles and a visibly braced upper strap.
		var rail := _box(Vector3(0.037,0.30,0.042), Vector3(side*0.421,1.125,0.272), steel, side*0.49, late)
		rail.rotation.z = side*0.67
		for center in [Vector3(side*0.330,1.226,0.291), Vector3(side*0.510,1.016,0.291)]:
			_box(Vector3(0.047,0.050,0.048),center,navy,side*0.3,late)
			_round(center+Vector3(0,0,0.027),0.011,0.008,brass,AXIS,late)


	# At Lv9 and Lv10 different hardware is shown, not stacked.
	var gold := _material(Color("#eac477"), 0.39, 0.56)
	var diamond := _material(Color("#81d6e7"), 0.24, 0.22)
	var frost := _material(Color("#5197b2"), 0.34, 0.32)
	for tier in 2:
		var finish := Node3D.new()
		add_child(finish)
		prestige_hardware.append(finish)
		for side in [-1.0, 1.0]:
			var center := Vector3(side*0.422,1.128,0.294)
			if tier == 0:
				var sleeve := _box(Vector3(0.055,0.174,0.049), center, gold, side*0.5, finish)
				sleeve.rotation.z = side*0.67
			else:
				var seat := _box(Vector3(0.091,0.091,0.057),center,frost,side*0.5,finish)
				seat.rotation.z = PI*0.25
				var facet := _box(Vector3(0.065,0.065,0.061), center+Vector3(0,0,0.021), diamond, side*0.5, finish)
				facet.rotation.z = PI*0.25


func update_fill(units: int, capacity: int) -> void:
	var safe_capacity := maxi(0, capacity)
	var safe_units := clampi(units, 0, safe_capacity)
	if safe_units == last_units and safe_capacity == last_capacity:
		return
	last_units = safe_units
	last_capacity = safe_capacity
	if not is_instance_valid(indicator):
		return
	indicator.visible = safe_units > 0
	var ratio := float(safe_units) / float(maxi(1, safe_capacity))
	indicator.position.y = GLASS_BOTTOM + GLASS_HEIGHT * ratio
	level_label.text = _litres(safe_units)
	capacity_label.text = "из " + _litres(safe_capacity)
	empty_status.text = "ПУСТО" if safe_units == 0 else ("ПОЛНЫЙ" if safe_units == safe_capacity else "")

@warning_ignore("integer_division")
func _litres(ml: int) -> String:
	var whole := ml / 1000
	var remainder := ml % 1000
	if remainder == 0:
		return "%d л" % whole
	var decimal := "%03d" % remainder
	while decimal.ends_with("0"):
		decimal = decimal.left(-1)
	return "%d,%s л" % [whole, decimal]

func _pipe(a: Vector3, b: Vector3, radius: float, material: Material) -> void:
	var span := b - a
	var instance := _round(a.lerp(b, 0.5), radius, span.length(), material)
	instance.quaternion = Quaternion(Vector3.UP, span.normalized())

func _box(size: Vector3, pos: Vector3, material: Material, turn := 0.0, target: Node3D = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := _mesh(mesh, pos, material, target)
	instance.rotation.y = turn
	return instance

func _round(pos: Vector3, radius: float, height: float, material: Material, axis := Vector3.UP, target: Node3D = null) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 20
	var instance := _mesh(mesh, pos, material, target)
	if axis == AXIS:
		instance.rotation.x = PI * 0.5
	return instance

func _mesh(mesh: Mesh, pos: Vector3, material: Material, target: Node3D = null) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	(self if target == null else target).add_child(instance)
	return instance

func _text(word: String, pos: Vector3, color: Color, pixels: float, size: int, turn := 0.0, target: Node3D = null) -> Label3D:
	var label := preload("res://gameplay/boardwalk_print/printed_sign.gd").new()
	label.text = word
	label.font_size = size
	label.pixel_size = pixels
	label.outline_size = 0
	label.modulate = color
	label.position = pos
	label.rotation.y = turn
	(self if target == null else target).add_child(label)
	return label

func _material(color: Color, roughness: float, metal := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metal
	return material
