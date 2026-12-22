extends Node3D
## Camera-local presentation. Capacity and contents remain owned by Session.
const TradeRules = preload("res://economy/trade_rules.gd")
const Hands = preload("res://gameplay/crew_hands.gd")
var _hands := Hands.new()
var _crew_seat := 0
const REST_POS := Vector3(0.22,-0.22,-0.53)
const REST_ROTATION := Vector3(20,-14,6)
var _camera_anchor := Vector2.ZERO
var _step_phase := 0.0
var _step_blend := 0.0
var _have_anchor := false
const SECTORS := 48
var coconut := Node3D.new()
var bucket := Node3D.new()
var jerrycan := Node3D.new()
var field_tank := Node3D.new()
var jerrycan_fill: MeshInstance3D
var field_tank_fill: MeshInstance3D
var coconut_water: Node3D
var bucket_water: Node3D
var _advanced_tools := {}
var _advanced_fills := {}
var _active_advanced := -1
var _active_kit := 0
var _kit_models := {}
var _kit_gauges := {}
var _kit_surface: Node3D
var _bladder_fill: MeshInstance3D
# A successful local cargo change is the only cue; pressing E against a full
# tank or around empty air will not play an imaginary pickup or pour.
var _contents_key := -1
var _contents_tier := 0
var _contents_kit := 0
var _contents_units := 0
var _contents_ratio := 0.0
var _display_ratio := 0.0
var _action_from_ratio := 0.0
var _action_kind := 0 # +1 scoop, -1 transfer
var _action_time := 0.0
var _action_duration := 0.0


func _ready() -> void:
	position = REST_POS
	rotation_degrees = REST_ROTATION
	_hands.name = "CrewHands"
	add_child(_hands)
	_hands.set_crew_slot(_crew_seat)
	add_child(coconut)
	add_child(bucket)
	add_child(jerrycan)
	add_child(field_tank)
	_make_coconut()
	_make_bucket()
	_make_jerrycan()
	_make_field_tank()
	set_tool_contents(0, 0)

# Translate the entire grip, not the camera or fingers. Only actual planar
# camera travel gives cadence: looking around or jumping in place cannot pump it.
func _process(delta: float) -> void:
	var camera := get_parent() as Camera3D
	if not camera or not is_visible_in_tree() or delta <= 0.0:
		_have_anchor=false
		_step_blend=0.0
		if not is_visible_in_tree():
			_contents_key = -1
			_action_kind = 0
		position=REST_POS
		rotation_degrees=REST_ROTATION
		return
	var current:=Vector2(camera.global_position.x,camera.global_position.z)
	if not _have_anchor:
		_camera_anchor=current
		_have_anchor=true
	var travel:=current.distance_to(_camera_anchor)
	_camera_anchor=current
	if travel>1.0:
		_step_blend=0.0
		travel=0.0
	_step_phase=fposmod(_step_phase+travel*TAU/1.06,TAU)
	_step_blend=lerpf(_step_blend,clampf((travel/delta-.08)/.85,0,1),1.0-exp(-13.0*delta))
	var swing:=sin(_step_phase)
	var bounce:=cos(2.0*_step_phase)
	var active := _action_kind != 0
	var weight := _step_blend * (0.32 if active else 1.0)
	position=REST_POS+weight*Vector3(.010*swing,.006*bounce,.003*bounce)
	rotation_degrees=REST_ROTATION+weight*Vector3(.6*bounce,0,.8*swing)
	if active:
		_action_time = minf(_action_duration,_action_time+minf(delta,0.12))
		_present_action(_action_time/_action_duration)
		if _action_time >= _action_duration:
			_action_kind = 0
			_display_ratio = _contents_ratio
			_paint_contents(_display_ratio)

func _present_action(t: float) -> void:
	# Dress the already-confirmed transfer, never delay the game's stock update.
	# A single continuous vessel transform keeps both pads on their contact areas.
	if _action_kind>0:
		var dip := sin(PI*smoothstep(0.0,0.71,t)) if t<0.71 else 0.0
		var lift := sin(PI*clampf((t-.38)/.62,0.0,1.0))
		position += Vector3(-.011*dip,-.064*dip+.022*lift,-.048*dip)
		rotation_degrees += Vector3(-15.0*dip+9.0*lift,3.8*dip,-4.0*dip)
		_display_ratio = lerpf(_action_from_ratio,_contents_ratio,smoothstep(.22,.62,t))
	else:
		var reach := smoothstep(0.0,.38,t)*(1.0-smoothstep(.56,1.0,t))
		var tip := smoothstep(.10,.43,t)*(1.0-smoothstep(.54,.91,t))
		position += Vector3(-.022*reach,.035*reach,-.065*reach)
		rotation_degrees += Vector3(-43.0*tip,6.0*reach,9.0*tip)
		_display_ratio = lerpf(_action_from_ratio,_contents_ratio,smoothstep(.24,.57,t))
	_paint_contents(_display_ratio)

func hand_action_busy() -> bool:
	return is_visible_in_tree() and _action_kind != 0

func set_crew_slot(seat: int) -> void:
	_crew_seat = clampi(seat, 0, 1)
	if _hands.is_inside_tree():
		_hands.set_crew_slot(_crew_seat)

func _make_coconut() -> void:
	var husk := _material(Color("#8d5433"), 0.94)
	var flesh := _material(Color("#ffe8bc"), 0.84)
	var bark := _material(Color("#573223"), 0.87)
	var inner := _material(Color("#d0ae7c"), 0.89)
	var shape := PackedVector2Array([Vector2(0.001, -0.057), Vector2(0.045, -0.055), Vector2(0.074, -0.044), Vector2(0.093, -0.019), Vector2(0.101, 0.010), Vector2(0.098, 0.040), Vector2(0.086, 0.059)])
	_profile(coconut, shape, husk, true)
	_profile(coconut, PackedVector2Array([Vector2(0.086, 0.059), Vector2(0.084, 0.064), Vector2(0.080, 0.066)]), bark, true)
	_profile(coconut, PackedVector2Array([Vector2(0.080, 0.066), Vector2(0.067, 0.067), Vector2(0.060, 0.062)]), flesh, true)
	_profile(coconut, PackedVector2Array([Vector2(0.060, 0.062), Vector2(0.056, 0.043), Vector2(0.041, 0.016), Vector2(0.001, 0.009)]), inner, true)
	var fibres := [_material(Color("#b07849"), 0.94), _material(Color("#6d422c"), 0.96), _material(Color("#a3643a"), 0.93)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 526
	for i in 35:
		var angle := TAU * float(i) / 35.0 + rng.randf_range(-0.06, 0.06)
		var points := PackedVector3Array()
		var start := rng.randi_range(1, 3)
		var finish := rng.randi_range(4, 6)
		var twist := rng.randf_range(-0.22, 0.22)
		for j in range(start, finish + 1):
			var a := angle + twist * float(j)
			points.append(_radial(a, shape[j].x * _irregularity(a) + 0.0007, shape[j].y))
		_tube(coconut, points, rng.randf_range(0.00055, 0.00115), fibres[i % fibres.size()], 5)
	coconut_water = _water_surface(coconut)
	coconut_water.position.y = 0.052
	coconut_water.scale = Vector3(0.058, 1.0, 0.058)
	# Real coconut proportions are slightly wider than they are deep.
	coconut.scale.z = 0.91

func _make_bucket() -> void:
	var zinc := _material(Color("#91acac"), 0.43, 0.43)
	var edge := _material(Color("#ccdbd6"), 0.30, 0.34)
	var inside := _material(Color("#667c7d"), 0.56, 0.25)
	var wire := _material(Color("#82989b"), 0.35, 0.52)
	var grip := _material(Color("#5a4b39"), 0.85)
	_profile(bucket, PackedVector2Array([Vector2(0.001, -0.063), Vector2(0.078, -0.063), Vector2(0.080, -0.054), Vector2(0.106, 0.079), Vector2(0.108, 0.083)]), zinc)
	_profile(bucket, PackedVector2Array([Vector2(0.108, 0.083), Vector2(0.111, 0.087), Vector2(0.108, 0.092), Vector2(0.103, 0.093), Vector2(0.099, 0.089), Vector2(0.099, 0.083)]), edge)
	_profile(bucket, PackedVector2Array([Vector2(0.099, 0.083), Vector2(0.075, -0.049), Vector2(0.072, -0.054), Vector2(0.001, -0.054)]), inside)
	_profile(bucket, PackedVector2Array([Vector2(0.078, -0.061), Vector2(0.084, -0.059), Vector2(0.085, -0.052), Vector2(0.081, -0.048)]), edge)
	_profile(bucket, PackedVector2Array([Vector2(0.086, -0.024), Vector2(0.089, -0.020), Vector2(0.089, -0.016), Vector2(0.088, -0.014)]), zinc)
	var points := PackedVector3Array()
	var sleeve := PackedVector3Array()
	for i in 35:
		var a := PI * float(i) / 34.0
		var point := Vector3(cos(a) * 0.111, 0.055 + sin(a) * 0.103, -0.055 * sin(a))
		if i >= 13 and i <= 21:
			# True horizontal wooden sleeve with the same centre as the closed grip.
			point.y = Hands.BAIL_CENTER.y
			point.z = Hands.BAIL_CENTER.z
			sleeve.append(point)
		points.append(point)
	_tube(bucket, points, 0.0026, wire, 9)
	_tube(bucket, sleeve, 0.0052, grip, 10)
	for side in [-1, 1]:
		var stud := SphereMesh.new()
		stud.radius = 0.009
		stud.height = 0.018
		var mount := _render(bucket, stud, edge)
		mount.position = Vector3(0.104 * side, 0.055, 0.0)
		mount.scale = Vector3(0.5, 1.0, 0.85)
	bucket_water = _water_surface(bucket)

func _water_surface(parent: Node3D) -> Node3D:
	var surface := Node3D.new()
	parent.add_child(surface)
	var teal := _material(Color(0.21, 0.69, 0.66, 0.77), 0.16)
	teal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	teal.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	var glint := _material(Color(0.67, 1.0, 0.92, 0.48), 0.35)
	glint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_profile(surface, PackedVector2Array([Vector2(1.0, 0.0011), Vector2(0.965, 0.0), Vector2(0.0, 0.0)]), teal)
	for arc in [Vector3(0.80, 0.26, 0.96), Vector3(0.89, 2.98, 3.62), Vector3(0.56, 0.48, 0.80)]:
		var points := PackedVector3Array()
		for i in 11:
			points.append(_radial(lerpf(arc.y, arc.z, float(i) / 10.0), arc.x, 0.0007))
		_tube(surface, points, 0.0008, glint, 5)
	return surface

func set_contents(is_bucket: bool, units: int) -> void:
	set_tool_contents(1 if is_bucket else 0, units)

func set_tool_contents(tier: int, units: int, kit: int = 0, capacity_ml: int = 0) -> void:
	if not is_instance_valid(coconut_water):
		return
	var current := clampi(tier, 0, TradeRules.TOOL_CAPACITIES_ML.size() - 1)
	var selected := kit if kit >= 1 and kit <= 3 else 0
	_hands.set_grip(current, selected)
	var volume := capacity_ml if capacity_ml > 0 else int(TradeRules.TOOL_CAPACITIES_ML[current])
	var ratio := clampf(float(units) / float(volume), 0.0, 1.0)
	var key := current+16*selected
	if _contents_key==key and units!=_contents_units and is_visible_in_tree():
		_action_kind = 1 if units>_contents_units else -1
		_action_time = 0.0
		_action_duration = 0.74 if _action_kind>0 else 0.86
		_action_from_ratio = _display_ratio
	elif _contents_key!=key:
		_action_kind = 0
		_action_time = 0.0
	_contents_key = key
	_contents_tier = current
	_contents_kit = selected
	_contents_units = units
	_contents_ratio = ratio
	if _action_kind==0:
		_display_ratio = ratio
	coconut.visible = current == 0 and selected == 0
	bucket.visible = current == 1 and selected == 0
	jerrycan.visible = current == 2 and selected == 0
	field_tank.visible = current == 3 and selected == 0
	var next_advanced := current if current >= 4 and selected == 0 else -1
	if next_advanced != _active_advanced:
		if _advanced_tools.has(_active_advanced):
			_advanced_tools[_active_advanced].hide()
		_active_advanced = next_advanced
		if _active_advanced >= 4:
			if not _advanced_tools.has(current):
				_make_advanced_tool(current)
			_advanced_tools[current].show()
	_paint_contents(_display_ratio)

func _paint_contents(ratio: float) -> void:
	_set_kit(_contents_kit,ratio)
	coconut_water.visible = ratio>0.0001
	bucket_water.visible = ratio>0.0001
	bucket_water.position.y = lerpf(-0.045,0.079,ratio)
	var rim_radius := lerpf(0.076,0.098,ratio)
	bucket_water.scale = Vector3(rim_radius,1.0,rim_radius)
	if _contents_tier==2:
		_show_fill(jerrycan_fill,ratio,-0.085,0.127)
	elif _contents_tier==3:
		_show_fill(field_tank_fill,ratio,-0.113,0.140)
	if _active_advanced>=4:
		_show_fill(_advanced_fills[_active_advanced],ratio,-0.083,0.107)

func _set_kit(kit: int, ratio: float) -> void:
	if _active_kit != kit:
		if _kit_models.has(_active_kit):
			_kit_models[_active_kit].hide()
		_active_kit = kit
		if kit > 0:
			if not _kit_models.has(kit):
				_make_kit(kit)
			_kit_models[kit].show()
	if kit <= 0:
		return
	var gauge: Dictionary = _kit_gauges[kit]
	_show_fill(gauge.bar, ratio, gauge.floor, gauge.range)
	if kit == 1:
		_kit_surface.visible = ratio > 0.0
		_kit_surface.position.y = lerpf(-0.049,0.036,ratio)
		var radius := lerpf(0.048,0.084,ratio)
		_kit_surface.scale = Vector3(radius,1.0,radius)
	elif kit == 3:
		_show_fill(_bladder_fill, ratio, -0.084, 0.157)

func _make_kit(kit: int) -> void:
	var model := Node3D.new()
	model.name = ["Unused", "GraduatedDipper", "IntakeHose", "RolltopBladder"][kit]
	model.position = Vector3(0,-0.029,-0.015)
	add_child(model)
	_kit_models[kit] = model
	var dark := _material(Color("#324954"),0.74)
	var steel := _material(Color("#a5bfbe"),0.36,0.45)
	var tint := _material(Color("#526e75"),0.53,0.32)
	var amber := _material(Color("#e79a50"),0.56)
	if kit == 1:
		_dipper(model,dark,steel,tint)
	elif kit == 2:
		_intake_hose(model,dark,steel,tint,amber)
	else:
		_bladder(model,dark,steel,tint,amber)

func _kit_gauge(id: int, model: Node3D, x: float, y: float, z: float, h: float, w: float) -> void:
	_kit_gauges[id] = {"bar": _make_gauge(model,x,y,z,h,w), "floor": y, "range": h}

func _dipper(model: Node3D,dark: Material,steel: Material,tint: Material) -> void:
	var bowl := Node3D.new()
	model.add_child(bowl)
	bowl.position.x = -0.041
	bowl.scale.z = 0.84
	_profile(bowl,PackedVector2Array([Vector2(0,-0.064),Vector2(.041,-.063),Vector2(.059,-.048),
		Vector2(.079,-.014),Vector2(.088,.031),Vector2(.091,.042)]),steel)
	_profile(bowl,PackedVector2Array([Vector2(.091,.042),Vector2(.091,.046),Vector2(.087,.049),
		Vector2(.083,.047),Vector2(.082,.043)]),_material(Color("#d0dcda"),0.31,0.31))
	_profile(bowl,PackedVector2Array([Vector2(.082,.043),Vector2(.079,.025),Vector2(.071,-.011),
		Vector2(.052,-.043),Vector2(.039,-.055),Vector2(0,-.055)]),tint)
	_profile(bowl,PackedVector2Array([Vector2(.059,-.046),Vector2(.064,-.037),Vector2(.066,-.032)]),steel)
	_kit_surface = _water_surface(bowl)
	var handle := PackedVector3Array([Vector3(0.034,0.027,-0.014),Vector3(0.058,0.051,-0.026),
		Vector3(0.092,0.061,-0.040),Vector3(0.127,0.076,-0.055),Vector3(0.165,0.080,-0.069)])
	_tube(model,handle,0.0092,steel,10)
	_chamfer_shell(model,Vector3(0.131,0.074,-0.053),Vector3(0.078,0.024,0.034),0.008,dark)
	for i in 4:
		var y := -0.033+i*0.018
		var point := Vector3(-0.047,y,-lerpf(0.045,0.067,float(i)/3.0))
		_box_part(model,point,Vector3(0.030 if i % 2 == 0 else 0.019,0.0026,0.003),steel)
	var scale := Node3D.new()
	model.add_child(scale)
	scale.position = Vector3(-0.047,0.007,0.072)
	scale.rotation.x = deg_to_rad(-25.0)
	_kit_gauge(1,scale,0,-0.041,0.009,0.075,0.016)

func _intake_hose(model: Node3D,dark: Material,steel: Material,tint: Material,amber: Material) -> void:
	_chamfer_shell(model,Vector3(0.039,-0.041,-0.020),Vector3(0.171,0.112,0.118),0.020,tint)
	_chamfer_shell(model,Vector3(0.033,-0.092,-0.014),Vector3(0.202,0.022,0.134),0.008,dark)
	_chamfer_shell(model,Vector3(0.061,0.026,-0.024),Vector3(0.119,0.037,0.069),0.012,steel)
	for x in [0.022,0.096]:
		_box_part(model,Vector3(x,-0.045,0.044),Vector3(0.021,0.075,0.012),dark)
	var highlights := _material(Color("#ffbe6d"),0.46)
	var coil := PackedVector3Array()
	for i in 73:
		var t := float(i)/72.0
		var a := lerpf(1.0,1.0+TAU*1.73,t)
		var radius := lerpf(0.079,0.053,t)
		coil.append(Vector3(-0.041+cos(a)*radius,0.002+sin(a)*radius,0.019+t*0.027))
	_tube(model,coil,0.0105,amber,11)
	for j in [7,20,33,45,57,68]:
		var binding := PackedVector3Array()
		for k in range(j,j+2):
			binding.append(coil[k])
		_tube(model,binding,0.0111,highlights,9)
	var inlet := PackedVector3Array([coil[0],Vector3(0.049,0.080,0.026),Vector3(0.102,0.064,0.035),
		Vector3(0.125,0.028,0.032),Vector3(0.128,0.003,0.029)])
	_tube(model,inlet,0.012,amber,10)
	_cyl_part(model,Vector3(0.129,0.006,0.03),0.018,0.034,dark)
	_cyl_part(model,Vector3(0.128,-0.012,0.03),0.019,0.010,steel)
	var nozzle := PackedVector3Array([coil[72],Vector3(-0.097,-0.055,0.06),Vector3(-0.134,-0.067,0.068)])
	_tube(model,nozzle,0.009,amber,10)
	_box_part(model,Vector3(-0.133,-0.065,0.068),Vector3(0.038,0.025,0.033),dark).rotation.z = 0.28
	_kit_gauge(2,model,0.079,-0.082,0.054,0.092,0.023)

func _bladder(model: Node3D,dark: Material,steel: Material,tint: Material,amber: Material) -> void:
	var thermoplastic := _material(Color(0.60,0.79,0.73,0.42),0.25,0.08)
	thermoplastic.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var textile := _material(Color("#698680"),0.82)
	var badge := _material(Color("#ddcda0"),0.75)
	var water := _material(Color("#4bafa9"),0.29,0.05)
	_chamfer_shell(model,Vector3(0,-0.006,0),Vector3(0.213,0.184,0.114),0.047,thermoplastic)
	_chamfer_shell(model,Vector3(0,-0.091,0),Vector3(0.199,0.025,0.097),0.008,tint)
	# Dry rolltop seam, shoulder retention strips and a distinct side outlet.
	_chamfer_shell(model,Vector3(0,0.087,-0.008),Vector3(0.214,0.036,0.073),0.014,textile)
	_chamfer_shell(model,Vector3(0,0.109,-0.011),Vector3(0.200,0.026,0.065),0.011,tint)
	for x in [-0.079,0.076]:
		_box_line(model,Vector3(x,-0.080,0.048),Vector3(x*1.04,0.052,0.057),0.013,0.008,textile)
		_chamfer_shell(model,Vector3(x,0.036,0.065),Vector3(0.025,0.020,0.012),0.004,dark)
		_box_part(model,Vector3(x,0.033,0.072),Vector3(0.014,0.003,0.005),steel)
	_tube(model,PackedVector3Array([Vector3(-0.051,0.112,-0.006),Vector3(-0.044,0.143,-0.010),
		Vector3(0.047,0.143,-0.010),Vector3(0.051,0.114,-0.006)]),0.0085,dark,8)
	_cyl_part(model,Vector3(0.083,0.112,-0.015),0.022,0.031,amber)
	_cyl_part(model,Vector3(0.083,0.132,-0.015),0.024,0.012,steel)
	_box_part(model,Vector3(-0.027,0.080,0.036),Vector3(0.053,0.020,0.009),badge)
	var fill_piece := Node3D.new()
	model.add_child(fill_piece)
	_chamfer_shell(fill_piece,Vector3.ZERO,Vector3(0.158,0.157,0.077),0.035,water)
	_bladder_fill = fill_piece.get_child(0) as MeshInstance3D
	_kit_gauge(3,model,0.030,-0.076,0.068,0.129,0.019)

func _make_advanced_tool(tier: int) -> void:
	var model := Node3D.new()
	model.name = "VesselLevel%d" % (tier + 1)
	model.position = Vector3(0, -0.025, 0)
	add_child(model)
	_advanced_tools[tier] = model
	var dark := _material(Color("#29404a"), 0.74)
	var steel := _material(Color("#abbbb6"), 0.41, 0.35)
	var amber := _material(Color("#e49b53"), 0.66)
	var cream := _material(Color("#e9d8a6"), 0.70)
	match tier:
		4: # Rubber boot, finally corked.
			var rubber := _material(Color("#547056"), 0.80)
			_chamfer_shell(model, Vector3(-0.027, -0.004, 0), Vector3(0.127, 0.208, 0.103), 0.024, rubber)
			_chamfer_shell(model, Vector3(0.024, -0.077, 0), Vector3(0.219, 0.084, 0.114), 0.029, rubber)
			_chamfer_shell(model, Vector3(0.025, -0.122, 0), Vector3(0.223, 0.024, 0.118), 0.006, dark)
			_chamfer_shell(model, Vector3(-0.028, 0.096, 0), Vector3(0.145, 0.019, 0.113), 0.016, dark)
			_chamfer_shell(model, Vector3(0.100, -0.046, 0.025), Vector3(0.032, 0.035, 0.032), 0.007, amber)
			_mounted_grip(model,Vector3(.012,.116,.045),.068,.041,dark)
		5: # Brass samovar with handles and actual tap silhouette.
			var brass := _material(Color("#bc8249"), 0.49, 0.28)
			_profile(model, PackedVector2Array([Vector2(0.001,-0.109), Vector2(0.062,-0.109),
				Vector2(0.078,-0.080),Vector2(0.105,-0.042),Vector2(0.103,0.036),
				Vector2(0.078,0.074),Vector2(0.066,0.083),Vector2(0.001,0.092)]), brass)
			_cyl_part(model,Vector3(0,0.101,0),0.042,0.030,steel)
			_cyl_part(model,Vector3(0,0.121,0),0.023,0.024,dark)
			for side in [-1,1]:
				var x := float(side)
				_tube(model,PackedVector3Array([Vector3(0.081*x,0.056,0),Vector3(0.125*x,0.047,0.003),
					Vector3(0.132*x,0.010,0.010),Vector3(0.104*x,-0.026,0.020)]),0.009,dark,8)
			_tube(model,PackedVector3Array([Vector3(-0.034,-0.039,0.097),Vector3(-0.034,-0.039,0.126),
				Vector3(-0.034,-0.064,0.128)]),0.008,steel,8)
		6: # Wheeled horizontal oak cask.
			var cask := Node3D.new()
			model.add_child(cask)
			cask.position.y = -0.014
			cask.rotation.z = PI / 2.0
			var oak := _material(Color("#a77c51"), 0.84)
			_profile(cask,PackedVector2Array([Vector2(0.001,-0.114),Vector2(0.080,-0.114),
				Vector2(0.093,-0.079),Vector2(0.101,0.0),Vector2(0.093,0.079),
				Vector2(0.080,0.114),Vector2(0.001,0.114)]),oak)
			for h: float in [-0.074,0.074]:
				_profile(cask,PackedVector2Array([Vector2(0.095,h-0.010),Vector2(0.097,h-0.008),
					Vector2(0.097,h+0.008),Vector2(0.095,h+0.01)]),steel)
			for x: float in [-0.094,0.094]:
				_wheel(model,Vector3(x,-0.113,0.052),0.027,dark,steel)
			_cyl_part(model,Vector3(-0.034,0.090,0),0.025,0.029,amber)
			_mounted_grip(model,Vector3(.035,.105,.045),.074,.042,dark)
		7: # Boxy bus reservoir with transit stripe.
			_chamfer_shell(model,Vector3(0,-0.013,0),Vector3(0.245,0.192,0.134),0.025,cream)
			_chamfer_shell(model,Vector3(0,0.005,0.069),Vector3(0.230,0.041,0.008),0.007,amber)
			for x: float in [-0.088,0.088]:
				_box_part(model,Vector3(x,-0.109,0),Vector3(0.039,0.027,0.116),dark)
				_box_part(model,Vector3(x,-0.046,0.071),Vector3(0.026,0.088,0.011),steel)
			_cyl_part(model,Vector3(0.078,0.088,0.005),0.028,0.028,dark)
			_tube(model,PackedVector3Array([Vector3(-0.113,0.069,0),Vector3(-0.122,0.114,0.002),
				Vector3(-0.076,0.114,0.002),Vector3(-0.066,0.070,0)]),0.007,steel,8)
			_mounted_grip(model,Vector3(.001,.142,.037),.081,.061,steel)
		8: # Dual red pressure cylinders in a backpack harness.
			var red := _material(Color("#9c4c43"), 0.61)
			var brass := _material(Color("#deb96c"), 0.36, 0.52)
			for x: float in [-0.067,0.067]:
				_cyl_part(model,Vector3(x,-0.014,0),0.060,0.204,red)
				_cyl_part(model,Vector3(x,0.095,0),0.034,0.025,brass)
				_cyl_part(model,Vector3(x,-0.071,0),0.063,0.023,brass)
				_box_part(model,Vector3(x,-0.030,0.059),Vector3(0.016,0.175,0.008),dark)
			for y: float in [-0.078,0.030]:
				_chamfer_shell(model,Vector3(0,y,-0.022),Vector3(0.241,0.024,0.136),0.008,dark)
			_tube(model,PackedVector3Array([Vector3(-0.066,0.108,0),Vector3(-0.044,0.129,0.009),
				Vector3(0.041,0.129,0.009),Vector3(0.067,0.108,0)]),0.009,amber,8)
		_: # Pocket water truck, carried from under the chassis.
			var blue := _material(Color("#529ba9"), 0.56)
			var crystal := _material(Color("#94deeb"), 0.36, 0.26)
			_chamfer_shell(model,Vector3(0,-0.082,0),Vector3(0.254,0.036,0.126),0.009,dark)
			_chamfer_shell(model,Vector3(-0.095,-0.024,0.003),Vector3(0.071,0.089,0.112),0.013,cream)
			_chamfer_shell(model,Vector3(-0.095,-0.013,0.061),Vector3(0.040,0.041,0.006),0.008,blue)
			var tank := Node3D.new()
			model.add_child(tank)
			tank.position = Vector3(0.032,-0.009,0)
			tank.rotation.z = PI / 2.0
			var faceted := CylinderMesh.new()
			faceted.top_radius = 0.056
			faceted.bottom_radius = 0.056
			faceted.height = 0.148
			faceted.radial_segments = 8
			_render(tank, faceted, crystal)
			for y: float in [-0.047,0.047]:
				_cyl_part(tank,Vector3(0,y,0),0.059,0.012,steel)
			_cyl_part(model,Vector3(0.033,0.055,0),0.023,0.017,amber)
			for x: float in [-0.087,0.083]:
				for z: float in [-0.060,0.060]:
					_wheel(model,Vector3(x,-0.105,z),0.028,dark,steel)
			_mounted_grip(model,Vector3(.057,.091,.049),.078,.065,dark)
	_advanced_fills[tier] = _make_gauge(model, 0.055, -0.083, 0.110, 0.107, 0.013)

func _mounted_grip(model: Node3D, centre: Vector3, width: float, lift: float, finish: Material) -> void:
	var left := centre-Vector3(width*.5,0,0)
	var right := centre+Vector3(width*.5,0,0)
	_tube(model,PackedVector3Array([left+Vector3(-.007,-lift,-.021),left-Vector3(.006,.011,0),
		left,right,right+Vector3(.006,-.011,0),right+Vector3(.007,-lift,-.021)]),.0095,finish,10)

func _wheel(model: Node3D, at: Vector3, radius: float, rubber: Material, rim: Material) -> void:
	var hub := Node3D.new()
	model.add_child(hub)
	hub.position = at
	hub.rotation.x = PI / 2.0
	_cyl_part(hub, Vector3.ZERO, radius, 0.019, rubber)
	_cyl_part(hub, Vector3(0,0.012,0), radius * 0.55, 0.009, rim)


func _show_fill(bar: MeshInstance3D, ratio: float, base: float, height: float) -> void:
	bar.visible = ratio > 0.0
	bar.scale.y = maxf(ratio, 0.001)
	bar.position.y = base + height * ratio * 0.5

func _make_jerrycan() -> void:
	var main := _material(Color("#368383"), 0.58)
	var bright := _material(Color("#54ada6"), 0.52)
	var dark := _material(Color("#235663"), 0.68)
	var cap := _material(Color("#d87d3d"), 0.57)
	var amber := _material(Color("#f4b863"), 0.53)
	jerrycan.position.y = -0.040
	_chamfer_shell(jerrycan, Vector3(0, -0.008, 0), Vector3(0.231, 0.211, 0.113), 0.024, main)
	_chamfer_shell(jerrycan, Vector3(-0.012, -0.007, 0.060), Vector3(0.160, 0.156, 0.009), 0.019, bright)
	for points in [[Vector2(-0.063, -0.051), Vector2(0.035, 0.043)], [Vector2(-0.063, 0.043), Vector2(0.035, -0.051)]]:
		_box_line(jerrycan, Vector3(points[0].x, points[0].y, 0.065), Vector3(points[1].x, points[1].y, 0.065), 0.010, 0.006, dark)
	_box_part(jerrycan, Vector3(-0.066, 0.111, 0), Vector3(0.020, 0.042, 0.045), main)
	_box_part(jerrycan, Vector3(0.012, 0.111, 0), Vector3(0.019, 0.042, 0.045), main)
	_chamfer_shell(jerrycan, Vector3(-0.028, 0.132, 0), Vector3(0.108, 0.024, 0.054), 0.006, bright)
	_cyl_part(jerrycan, Vector3(0.076, 0.100, 0), 0.029, 0.024, dark)
	_cyl_part(jerrycan, Vector3(0.076, 0.116, 0), 0.034, 0.022, cap)
	for i in 7:
		var theta := TAU * float(i) / 7.0
		var point := Vector3(0.076 + 0.033*cos(theta), 0.117, 0.033*sin(theta))
		_box_part(jerrycan, point, Vector3(0.005, 0.015, 0.005), amber)
	jerrycan_fill = _make_gauge(jerrycan, 0.078, -0.085, 0.068, 0.127, 0.016)

func _make_field_tank() -> void:
	var orange := _material(Color("#c37c44"), 0.62)
	var amber := _material(Color("#e1a85d"), 0.55)
	var dark := _material(Color("#304852"), 0.79)
	var canvas := _material(Color("#827454"), 0.88)
	var pins := _material(Color("#ded3a6"), 0.40, 0.22)
	field_tank.position.y = -0.024
	_chamfer_shell(field_tank, Vector3(0, -0.015, 0), Vector3(0.242, 0.244, 0.131), 0.036, orange)
	for h: float in [-0.105, 0.057]:
		_chamfer_shell(field_tank, Vector3(0, h, 0), Vector3(0.238, 0.026, 0.140), 0.010, amber)
	for side: int in [-1, 1]:
		var x := float(side)*0.084
		_box_part(field_tank, Vector3(x, -0.012, 0.075), Vector3(0.025, 0.195, 0.010), dark)
		_box_part(field_tank, Vector3(x, -0.030, 0.081), Vector3(0.014, 0.096, 0.007), canvas)
		_box_part(field_tank, Vector3(x, 0.035, 0.082), Vector3(0.024, 0.015, 0.008), pins)
		var rear := PackedVector3Array([Vector3(x, 0.070, -0.045), Vector3(x*1.14, 0.032, -0.079), Vector3(x*1.13, -0.051, -0.089), Vector3(x, -0.099, -0.061)])
		_tube(field_tank, rear, 0.009, dark, 6)
	var handle := PackedVector3Array([Vector3(-0.045, 0.078, 0), Vector3(-0.034, 0.130, 0),
		Vector3(0.024, 0.130, 0), Vector3(0.041, 0.080, 0)])
	_tube(field_tank, handle, 0.010, dark, 8)
	_cyl_part(field_tank, Vector3(0.068, 0.092, 0.003), 0.026, 0.020, dark)
	_cyl_part(field_tank, Vector3(0.068, 0.106, 0.003), 0.027, 0.012, pins)
	var hose := PackedVector3Array([Vector3(-0.104, -0.071, 0.039), Vector3(-0.123, -0.042, 0.040),
		Vector3(-0.126, 0.006, 0.042), Vector3(-0.115, 0.053, 0.045), Vector3(-0.087, 0.075, 0.047)])
	_tube(field_tank, hose, 0.009, dark, 8)
	field_tank_fill = _make_gauge(field_tank, 0.020, -0.113, 0.079, 0.140, 0.023)

func _make_gauge(parent: Node3D, x: float, base: float, z: float, high: float, width: float) -> MeshInstance3D:
	var frame := _material(Color("#2e4a53"), 0.45)
	var glow := _material(Color("#69dbc4"), 0.28)
	var tick := _material(Color("#e4d7aa"), 0.72)
	_box_part(parent, Vector3(x, base + high * 0.5, z), Vector3(width + 0.007, high + 0.010, 0.007), frame)
	for i in 5:
		_box_part(parent, Vector3(x + width * 0.72, base + high * float(i) * 0.25, z + 0.003),
			Vector3(0.007, 0.0018, 0.004), tick)
	return _box_part(parent, Vector3(x, base + high * 0.5, z + 0.004), Vector3(width, high, 0.004), glow)

func _box_part(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var part := _render(parent, box, material)
	part.position = at
	return part

func _box_line(parent: Node3D, from: Vector3, to: Vector3, width: float, depth: float, material: Material) -> void:
	var vector := to - from
	var part := _box_part(parent, (from+to)*0.5, Vector3(vector.length(), width, depth), material)
	part.rotation.z = atan2(vector.y, vector.x)

func _cyl_part(parent: Node3D, at: Vector3, radius: float, height: float, material: Material) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 24
	cylinder.rings = 1
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius * 0.98
	cylinder.height = height
	var part := _render(parent, cylinder, material)
	part.position = at

func _chamfer_shell(parent: Node3D, at: Vector3, size: Vector3, rounding: float, material: Material) -> void:
	var w := size.x * 0.5
	var h := size.y * 0.5
	var d := size.z * 0.5
	var corner := minf(rounding, minf(w, h) * 0.7)
	var bevel := minf(0.008, minf(d, corner) * 0.55)
	var outline := PackedVector2Array([Vector2(-w+corner, -h),Vector2(w-corner,-h),Vector2(w,-h+corner),
		Vector2(w,h-corner),Vector2(w-corner,h),Vector2(-w+corner,h),Vector2(-w,h-corner),Vector2(-w,-h+corner)])
	var rings: Array[PackedVector3Array] = []
	for z: float in [-d, -d+bevel, d-bevel, d]:
		var shrink := 1.0 - bevel / maxf(w, h) if absf(z) == d else 1.0
		var section := PackedVector3Array()
		for q in outline:
			section.append(at + Vector3(q.x*shrink, q.y*shrink, z))
		rings.append(section)
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	out.set_smooth_group(-1)
	for i in outline.size():
		var j := (i+1) % outline.size()
		for k in range(rings.size()-1):
			_quad(out, rings[k][j], rings[k][i], rings[k+1][i], rings[k+1][j])
		for point: Vector3 in [at+Vector3(0,0,-d),rings[0][i],rings[0][j],
			at+Vector3(0,0,d),rings[3][j],rings[3][i]]:
			out.add_vertex(point)
	out.generate_normals()
	_render(parent, out.commit(), material)

func _profile(parent: Node3D, section: PackedVector2Array, material: Material, uneven := false) -> void:
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(section.size() - 1):
		for i in SECTORS:
			var a := TAU * float(i) / float(SECTORS)
			var b := TAU * float((i + 1) % SECTORS) / float(SECTORS)
			var ra := _irregularity(a) if uneven else 1.0
			var rb := _irregularity(b) if uneven else 1.0
			var lower_a := _radial(a, section[j].x * ra, section[j].y)
			var lower_b := _radial(b, section[j].x * rb, section[j].y)
			var upper_a := _radial(a, section[j + 1].x * ra, section[j + 1].y)
			var upper_b := _radial(b, section[j + 1].x * rb, section[j + 1].y)
			_quad(out, lower_a, lower_b, upper_b, upper_a)
	out.index()
	out.generate_normals()
	_render(parent, out.commit(), material)

func _tube(parent: Node3D, points: PackedVector3Array, radius: float, material: Material, sides: int) -> void:
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for i in points.size():
		var tangent := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var u := tangent.cross(Vector3.UP if absf(tangent.y) < 0.88 else Vector3.FORWARD).normalized()
		if not rings.is_empty():
			var previous_u: Vector3 = (rings.back()[0] - points[i - 1]).normalized()
			var projected: Vector3 = previous_u - tangent * previous_u.dot(tangent)
			if projected.length_squared() > 0.0001:
				u = projected.normalized()
		var v := tangent.cross(u)
		var ring := PackedVector3Array()
		for j in sides:
			var a := TAU * float(j) / float(sides)
			ring.append(points[i] + radius * (u * cos(a) + v * sin(a)))
		rings.append(ring)
	for i in range(rings.size() - 1):
		for j in sides:
			var k := (j + 1) % sides
			_quad(out, rings[i][j], rings[i + 1][j], rings[i + 1][k], rings[i][k])
	out.index()
	out.generate_normals()
	_render(parent, out.commit(), material)

func _quad(out: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for point: Vector3 in [a, b, c, a, c, d]:
		out.add_vertex(point)

func _radial(angle: float, radius: float, y: float) -> Vector3:
	return Vector3(cos(angle) * radius, y, sin(angle) * radius)

func _irregularity(angle: float) -> float:
	return 1.0 + 0.025 * sin(angle * 3.0) + 0.011 * cos(angle * 9.0)

func _render(parent: Node3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance

func _material(color: Color, roughness: float, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material
