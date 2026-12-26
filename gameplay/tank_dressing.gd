extends Node3D
## Decorative tank fixture. Gauge uses authoritative fill, never owns water or interaction.
const Balance = preload("res://economy/balance.gd")
const FillTrough = preload("res://gameplay/fill_trough.gd")
const Harbour19 = preload("res://gameplay/harbour19_art.gd")
const PARTS19 := ["Static","ProtectedDrainThroat","ProtectedFillTrough","FillCapHinge","FillFloat_SAMPLE","FillWitness_SAMPLE"]
const MODS19 := ["Rank03_AnchorShoes","Rank06_CollarTies","Rank09_ShoulderHandles","Finish09_GiltSleeves","Finish10_SeaGlass"]
var _tank19: Node3D
var _grade19: Node3D
var _water19: MeshInstance3D
var _grade_face19: StandardMaterial3D
var _lod19: Array[Dictionary] = []
var _lod_index19 := 0
var _lod_tick19 := 0.0

func prepare_station19() -> bool:
	# Validate the actual artist datums before replacing any existing shell.
	var sockets := {"SOCKET_Base":Vector3.ZERO,"SOCKET_GlassBottom":Vector3(0,.265,.539),
		"SOCKET_GlassTop":Vector3(0,1.195,.539),"SOCKET_Mouth":FillTrough.mouth(Vector3.ZERO),
		"SOCKET_Outlet":Vector3(.23,.199,.64),"SOCKET_Approach":Vector3(.83,0,.36)}
	_tank19=Harbour19.model("WaterCistern_LOD0.glb",PARTS19+["CapacityDisplay_SAMPLE"],sockets)
	if not _tank19: return false
	_grade19=Harbour19.model("TankFittings.gltf",MODS19)
	if not _grade19:
		_tank19.free()
		_tank19=null
		return false
	# Keep a single set of sockets, transforms and animated state. LOD only swaps render meshes.
	for index in 3:
		var art := _tank19 if index==0 else Harbour19.model("WaterCistern_LOD%d.glb"%index,PARTS19,sockets)
		if not art: break # Near mesh is always usable when an optional distant asset is missing.
		var meshes := {}
		for key in PARTS19:
			meshes[key]=(art.find_child(key,true,false) as MeshInstance3D).mesh
		_lod19.append(meshes)
		if index>0: art.free()
	return true

func mount_water19(anchor:MeshInstance3D) -> void:
	# The .18 parent uses a centred unit-height gauge. Authored liquid is bottom-
	# pivoted and 10% high. Convert to that contract without scaling the float.
	_water19=_tank19.find_child("FillWitness_SAMPLE",true,false) as MeshInstance3D
	_water19.owner=null
	_water19.reparent(anchor,false)
	_water19.position=Vector3(0,-.465,0)
	_water19.scale.y=10.

func _process(delta:float) -> void:
	if not _tank19 or not is_visible_in_tree() or _lod19.size()<2: return
	_lod_tick19-=delta
	if _lod_tick19>0.:return
	_lod_tick19=.3
	var cam:=get_viewport().get_camera_3d()
	if not cam:return
	var dist:=global_position.distance_to(cam.global_position)
	var next:=_lod_index19
	if dist<10.: next=0
	elif dist>13. and dist<30.: next=1
	elif dist>34.: next=2
	_set_lod19(mini(next,_lod19.size()-1))

func _set_lod19(index:int) -> void:
	if index==_lod_index19:return
	for key in PARTS19:
		var part := _water19 if key=="FillWitness_SAMPLE" else _tank19.find_child(key,true,false) as MeshInstance3D
		if part: part.mesh=_lod19[index][key]
	_lod_index19=index

func _bind_station19() -> void:
	_tank19.name="CalibratedCistern"
	add_child(_tank19)
	_grade19.name="RankFittings"
	add_child(_grade19)
	# Static studio photo labels/sample litres are never drawn in gameplay.
	_tank19.find_child("CapacityDisplay_SAMPLE",true,false).hide()
	indicator=_tank19.find_child("FillFloat_SAMPLE",true,false) as MeshInstance3D
	_cap_hinge=_tank19.find_child("FillCapHinge",true,false) as Node3D
	for i in 3: reinforcement.append(_grade19.find_child(MODS19[i],true,false))
	for i in [3,4]: prestige_hardware.append(_grade19.find_child(MODS19[i],true,false))
	var board:=Node3D.new()
	board.name="AuthoritativeWaterReadout"
	board.position=Vector3(-.313,.985,.438)
	board.rotation.y=-.45
	add_child(board)
	var ink:=Color("#fff0c8")
	var base:=_material(Color("#365453"),.65,.12)
	_box(Vector3(.296,.223,.022),Vector3.ZERO,base,0.,board)
	Harbour19.face(board,Vector3(0,0,.012),Vector2(.287,.210),load("res://assets/harbour19/LiveStatusEnamel.png"))
	level_label=_text("",Vector3(0,-.037,.018),ink,.0012,28,0.,board)
	capacity_label=_text("",Vector3(0,-.066,.018),ink,.00085,25,0.,board)
	empty_status=_text("",Vector3(0,-.092,.018),ink,.00058,22,0.,board)
	var grade:=Node3D.new()
	grade.position=Vector3(.281,.924,.477)
	grade.rotation.y=.21
	add_child(grade)
	_box(Vector3(.192,.116,.018),Vector3.ZERO,base,0.,grade)
	_grade_face19=Harbour19.face(grade,Vector3(0,0,.010),Vector2(.183,.110),load("res://assets/harbour19/GradePlateArtwork.png"))
	_grade_face19.uv1_scale=Vector3(.25,1./3.,1.)
	level_badge=Label3D.new() # Accessible data. The authored enamel draws the same rank.
	level_badge.visible=false
	grade.add_child(level_badge)
	_apply_level()
	var amt:=maxi(0,last_units)
	var capacity:=maxi(0,last_capacity)
	last_units=-1
	update_fill(amt,capacity)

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
	if _tank19:
		_bind_station19()
		return
	set_process(false)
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

	FillTrough.trough(self,steel,navy)
	# Small print belongs to the actual lip, and stays within the former
	# collision envelope. Original upper hatch still serves as a vent.
	var label_pos:=FillTrough.AXIS*(FillTrough.OUTER+.006)+Vector3.UP*1.087
	_text("ЗАЛИВ",label_pos,Color("#213b41"),.0010,26,atan2(FillTrough.AXIS.x,FillTrough.AXIS.z))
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
	if _grade_face19:
		_grade_face19.uv1_offset = Vector3(float(displayed_level%4)*.25,floorf(float(displayed_level)/4.)/3.,0)
		level_badge.text = "%02d" % (displayed_level+1)
		return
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
		var relocate:=deg_to_rad(64.) if side>0. else 0.
		var at := Vector3(side*0.466,0.695,0.182)
		_box(Vector3(0.047,0.725,0.040), at.rotated(Vector3.UP,relocate), steel, side*0.82+relocate, mid)
		for y in [0.382,0.997]:
			_box(Vector3(0.070,0.047,0.044), Vector3(at.x,y,at.z+0.006).rotated(Vector3.UP,relocate), navy, side*0.82+relocate, mid)
			_round(Vector3(at.x,y,at.z+0.034).rotated(Vector3.UP,relocate),0.010,0.008,brass,AXIS,mid).rotation.y+=relocate
		# Level 9+: removable shoulder handles and a visibly braced upper strap.
		# Right shoulder reinforcement now sits just outside the recessed sector.
		var rail := _box(Vector3(0.037,0.30,0.042), Vector3(side*0.421,1.125,0.272).rotated(Vector3.UP,relocate), steel, side*0.49+relocate, late)
		rail.rotation.z = side*0.67
		for center in [Vector3(side*0.330,1.226,0.291), Vector3(side*0.510,1.016,0.291)]:
			_box(Vector3(0.047,0.050,0.048),center.rotated(Vector3.UP,relocate),navy,side*0.3+relocate,late)
			_round((center+Vector3(0,0,0.027)).rotated(Vector3.UP,relocate),0.011,0.008,brass,AXIS,late).rotation.y+=relocate


	# At Lv9 and Lv10 different hardware is shown, not stacked.
	var gold := _material(Color("#eac477"), 0.39, 0.56)
	var diamond := _material(Color("#81d6e7"), 0.24, 0.22)
	var frost := _material(Color("#5197b2"), 0.34, 0.32)
	for tier in 2:
		var finish := Node3D.new()
		add_child(finish)
		prestige_hardware.append(finish)
		for side in [-1.0, 1.0]:
			var relocate:=deg_to_rad(64.) if side>0. else 0.
			var center := Vector3(side*0.422,1.128,0.294).rotated(Vector3.UP,relocate)
			if tier == 0:
				var sleeve := _box(Vector3(0.055,0.174,0.049), center, gold, side*0.5+relocate, finish)
				sleeve.rotation.z = side*0.67
			else:
				var seat := _box(Vector3(0.091,0.091,0.057),center,frost,side*0.5+relocate,finish)
				seat.rotation.z = PI*0.25
				var facet := _box(Vector3(0.065,0.065,0.061), center+Vector3(0,0,0.021).rotated(Vector3.UP,relocate), diamond, side*0.5+relocate, finish)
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
