extends Node3D
## Cosmetic model only. Route points are ordered center lines in this node's local space.
## One built segment joins two consecutive points. No collision or simulation.

var _routes: Array = []
var _route_index := -1
var _built := 0
var _filter_tier := 0
var _pressure := 100
var _gauge: MeshInstance3D
var _outlet_wheel: Node3D
var _wheel_motion: Tween
var _rinse_baseline := false
var _route_art: Node3D
var _filter_art: Node3D
var _materials: Dictionary = {}
const PULSE_HOLD_SECONDS := 0.33
const PULSE_PERIOD_SECONDS := 0.31
var _flow_pulses: Array[MeshInstance3D] = []
var _observed_ready := -1
var _flow_remaining := 0.0
var _flow_phase := 0.0

func _ready() -> void:
	set_process(false)

# Report actual READY buffer snapshots. First sample establishes baseline;
# removals are not flow; reusing the same snapshot never renews the pulse.
func update_flow(ready_ml: int, _served_count: int = -1) -> void:
	var actual := maxi(0, ready_ml)
	var previous := _observed_ready
	_observed_ready = actual
	if previous < 0 or actual <= previous or _pressure <= 0 or _flow_pulses.is_empty():
		return
	if _flow_remaining <= 0.0:
		_flow_phase = 0.0
	_flow_remaining = PULSE_HOLD_SECONDS
	_draw_flow()
	set_process(true)

func reset_flow_observation() -> void:
	_observed_ready = -1
	_stop_flow()

func is_flow_animating() -> bool:
	return _flow_remaining > 0.0 and not _flow_pulses.is_empty()

func _stop_flow() -> void:
	_flow_remaining = 0.0
	_flow_phase = 0.0
	for pulse in _flow_pulses:
		if is_instance_valid(pulse):
			pulse.visible = false
	set_process(false)

func _process(delta: float) -> void:
	_flow_remaining = maxf(0.0, _flow_remaining - delta)
	if _flow_remaining <= 0.0 or not is_visible_in_tree() or _pressure <= 0:
		_stop_flow()
		return
	_flow_phase = fposmod(_flow_phase + delta, PULSE_PERIOD_SECONDS)
	_draw_flow()

func _draw_flow() -> void:
	for i in _flow_pulses.size():
		var pulse := _flow_pulses[i]
		var phase := fposmod(_flow_phase / PULSE_PERIOD_SECONDS - float(i) * 0.14, 1.0)
		var taper := smoothstep(0.0, 0.11, phase) * (1.0 - smoothstep(0.80, 1.0, phase))
		pulse.position.z = lerpf(0.043, -0.043, phase)
		pulse.scale.z = maxf(0.10, taper)
		pulse.visible = taper > 0.12

func configure_routes(routes: Array) -> void:
	_routes.clear()
	for points in routes:
		_routes.append(PackedVector3Array(points))
	_rebuild_route()

func update_route(route: int, built: int, filter_tier: int, wear: int) -> void:
	var installed := maxi(0, built)
	var geometry_changed := route != _route_index or installed != _built
	var filter_changed := filter_tier != _filter_tier
	var played_rinse := _rinse_baseline and not geometry_changed and not filter_changed and wear == 100 and _pressure < wear
	_rinse_baseline = true
	_route_index = route
	_built = installed
	_filter_tier = maxi(0, filter_tier)
	_pressure = clampi(wear, 0, 100)
	if _pressure <= 0:
		_stop_flow()
	if geometry_changed:
		_rebuild_route()
	elif filter_changed:
		_build_filter()
	else:
		_update_pressure_color()
	if played_rinse:
		_play_rinse_turn()

func reset_interaction_motion() -> void:
	_rinse_baseline = false
	if _wheel_motion:
		_wheel_motion.kill()
	if is_instance_valid(_outlet_wheel):
		_outlet_wheel.rotation.y = 0.0

func _play_rinse_turn() -> void:
	if not is_instance_valid(_outlet_wheel):
		return
	if _wheel_motion:
		_wheel_motion.kill()
	_wheel_motion = create_tween().set_trans(Tween.TRANS_CUBIC)
	_wheel_motion.tween_property(_outlet_wheel, "rotation:y", _outlet_wheel.rotation.y + 2.45, 0.26).set_ease(Tween.EASE_OUT)
	_wheel_motion.tween_interval(0.18)
	_wheel_motion.tween_property(_outlet_wheel, "rotation:y", 0.0, 0.27).set_ease(Tween.EASE_IN_OUT)

func _clear_art(branch: Node3D) -> void:
	if is_instance_valid(branch):
		remove_child(branch)
		branch.queue_free()

func _rebuild_route() -> void:
	reset_flow_observation()
	_flow_pulses.clear()
	_clear_art(_filter_art)
	_filter_art = null
	_gauge = null
	if _wheel_motion:
		_wheel_motion.kill()
	_outlet_wheel = null
	_clear_art(_route_art)
	_route_art = null
	if _route_index < 0 or _route_index >= _routes.size():
		return
	var points: PackedVector3Array = _routes[_route_index]
	var count := mini(_built, points.size() - 1)
	if points.size() < 2:
		return
	_route_art = Node3D.new()
	_route_art.name = "InstalledPipe"
	add_child(_route_art)
	var complete := count == points.size() - 1
	for i in range(count):
		var a := points[i]
		var b := points[i + 1]
		var delta := b - a
		if delta.length_squared() < 0.0001:
			continue
		var axis := delta.normalized()
		var mid := a.lerp(b, 0.5)
		_cylinder(_route_art, mid, axis, 0.066, delta.length() + 0.012, _mat(&"pipe", Color("4a8581"), 0.31))
		_cylinder(_route_art, mid, axis, 0.084, 0.105, _mat(&"bracket", Color("314b50"), 0.12))
		_box(_route_art, mid - Vector3.UP * 0.111, Vector3(0.17, 0.068, 0.15), _mat(&"foot", Color("6b4d35"), 0.0))
		_cylinder(_route_art, b - axis * 0.024, axis, 0.086, 0.076, _mat(&"collar", Color("b79258"), 0.46))
		_box(_route_art, b + Vector3.UP * 0.047, Vector3(0.06, 0.040, 0.060), _mat(&"bracket", Color("314b50"), 0.12))
		var joint := SphereMesh.new()
		joint.radius = 0.068
		joint.height = 0.136
		joint.radial_segments = 12
		joint.rings = 6
		_place(_route_art, joint, b, _mat(&"pipe", Color("4a8581"), 0.31))
		if i == 0:
			_build_terminal(a + axis * 0.058, axis, false)
		if i == points.size() - 2:
			_build_terminal(b - axis * 0.076, axis, true)
		if complete and delta.length() >= 0.38:
			var view_at := a.lerp(b, 0.28 if i == count - 1 else 0.71)
			_build_sight_glass(view_at, axis, i)
	if count < points.size() - 1:
		var end := points[count + 1]
		var socket_axis := (end - points[count]).normalized()
		if not socket_axis.is_zero_approx():
			# One restrained marker: the next connection, not imaginary installed pipe.
			var collar := TorusMesh.new()
			collar.inner_radius = 0.051
			collar.outer_radius = 0.097
			collar.rings = 12
			collar.ring_segments = 8
			var socket := _place(_route_art, collar, end, _mat(&"socket", Color("7acbb1"), 0.12))
			socket.quaternion = Quaternion(Vector3.UP, socket_axis)
			if count == 0:
				_box(_route_art, end - Vector3.UP * 0.111, Vector3(0.17, 0.068, 0.15), _mat(&"foot", Color("6b4d35"), 0.0))
	_build_filter()

func _build_terminal(at: Vector3, axis: Vector3, is_outlet: bool) -> void:
	var node := Node3D.new()
	node.name = &"OutletCoupling" if is_outlet else &"IntakeCoupling"
	node.position = at
	_route_art.add_child(node)
	var zinc := _mat(&"coupling_zinc", Color("#504f45"), 0.34)
	var badge := _mat(&"outlet_amber", Color("#c08a4d"), 0.32) if is_outlet else _mat(&"intake_celadon", Color("#6aab99"), 0.24)
	_cylinder(node, Vector3.ZERO, axis, 0.088, 0.114, zinc)
	_cylinder(node, -axis * 0.032, axis, 0.091, 0.020, badge)
	if is_outlet:
		_cylinder(node, axis * 0.035, axis, 0.091, 0.018, badge)
		# Operator-facing arm: the coupling endpoint sits just behind the booth
		# face, so move the wheel to its visible end, not under a counter plank.
		var service_end := Vector3(0.255, 0.0, 0.377)
		_cylinder(node, service_end * 0.5, service_end.normalized(), 0.034, service_end.length() + 0.02, zinc)
		_cylinder(node, service_end + Vector3.UP * 0.074, Vector3.UP, 0.036, 0.147, zinc)
		_cylinder(node, service_end + Vector3.UP * 0.126, Vector3.UP, 0.021, 0.10, badge)
		_outlet_wheel = Node3D.new()
		_outlet_wheel.name = &"RinseValveWheel"
		_outlet_wheel.position = service_end + Vector3.UP * 0.183
		node.add_child(_outlet_wheel)
		var rim := TorusMesh.new()
		rim.inner_radius = 0.065
		rim.outer_radius = 0.085
		rim.rings = 20
		rim.ring_segments = 8
		_place(_outlet_wheel, rim, Vector3.ZERO, badge)
		for j in 3:
			var spin := TAU * float(j) / 3.0
			var beam := BoxMesh.new()
			beam.size = Vector3(0.014, 0.015, 0.071)
			var bar := _place(_outlet_wheel, beam, Vector3(0, 0, 0.037).rotated(Vector3.UP, spin), badge)
			bar.rotation.y = spin
		_cylinder(_outlet_wheel, Vector3.ZERO, Vector3.UP, 0.027, 0.025, zinc)
		_box(_outlet_wheel, Vector3(0,0.008,0.071), Vector3(0.016,0.012,0.016), _mat(&"wheel_mark",Color("#f8e1ae"),0.08))
	else:
		_box(node, Vector3.UP * 0.080, Vector3(0.031, 0.019, 0.038), badge)

func _build_sight_glass(at: Vector3, axis: Vector3, segment: int) -> void:
	var well := Node3D.new()
	well.name = "SightGlass%d" % (segment + 1)
	well.position = at
	var local_up := Vector3.FORWARD if absf(axis.dot(Vector3.UP)) > 0.94 else Vector3.UP
	well.basis = Basis.looking_at(axis, local_up)
	_route_art.add_child(well)
	var bronze := _mat(&"window_rim", Color("#846942"), 0.30)
	var pad := _mat(&"window_seal", Color("#243e46"), 0.08)
	var glass := _mat(&"window_glass", Color("#426b6a"), 0.14)
	_box(well, Vector3(0, 0.067, 0), Vector3(0.071, 0.014, 0.163), bronze)
	_box(well, Vector3(0, 0.076, 0), Vector3(0.052, 0.009, 0.145), pad)
	_box(well, Vector3(0, 0.082, 0), Vector3(0.037, 0.005, 0.132), glass)
	for side: int in [-1, 1]:
		_box(well, Vector3(float(side)*0.024, 0.083, 0), Vector3(0.006, 0.003, 0.134), bronze)
	var slug := BoxMesh.new()
	slug.size = Vector3(0.026, 0.004, 0.041)
	var pulse := _place(well, slug, Vector3(0, 0.086, 0), _mat(&"visible_water", Color("#82d1bd"), 0.04))
	pulse.name = &"WaterPulse"
	pulse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pulse.visible = false
	_flow_pulses.append(pulse)

func _build_filter() -> void:
	_clear_art(_filter_art)
	_filter_art = null
	_gauge = null
	if not is_instance_valid(_route_art) or _filter_tier < 1:
		return
	var points: PackedVector3Array = _routes[_route_index]
	if _built < points.size() - 1:
		return
	var a := points[points.size() - 2]
	var b := points[points.size() - 1]
	var at := a.lerp(b, 0.65)
	_filter_art = Node3D.new()
	_filter_art.name = "FilterHousing"
	add_child(_filter_art)
	var shell := _mat(&"filter", Color("e6be78"), 0.33)
	var rubber := _mat(&"bracket", Color("314b50"), 0.12)
	_cylinder(_filter_art, at + Vector3.UP * 0.084, Vector3.UP, 0.073, 0.162, rubber)
	_cylinder(_filter_art, at + Vector3.UP * 0.184, Vector3.UP, 0.122, 0.217, shell)
	_cylinder(_filter_art, at + Vector3.UP * 0.307, Vector3.UP, 0.139, 0.046, rubber)
	_cylinder(_filter_art, at + Vector3.UP * 0.337, Vector3.UP, 0.090, 0.023, shell)
	_gauge = _cylinder(_filter_art, at + Vector3.UP * 0.354, Vector3.UP, 0.042, 0.026, rubber)
	_update_pressure_color()
	if _filter_tier > 1:
		_cylinder(_filter_art, at + Vector3.UP * 0.206, Vector3.UP, 0.124, 0.071, _mat(&"pipe", Color("4a8581"), 0.31))
		for x in [-0.066, 0.066]:
			_cylinder(_filter_art, at + Vector3(x, 0.354, 0.0), Vector3.UP, 0.020, 0.021, rubber)
	if _filter_tier >= 3:
		_advanced_filter_finish(at, (b - a).normalized(), rubber)
	_filter_plate(at, b - a)

# New stages gain physical cartridge bands and a secondary module; a label
# specifies the installed level without copying any simulation logic here.
func _advanced_filter_finish(at: Vector3, along: Vector3, rubber: Material) -> void:
	var colors := [Color("#cab477"), Color("#b88357"), Color("#91b0a7"), Color("#67988c"),
		Color("#788fa8"), Color("#8fabbb"), Color("#ddad57"), Color("#92e1ee")]
	var finish := _mat(StringName("filter_stage_%d" % _filter_tier),
		colors[clampi(_filter_tier - 3, 0, colors.size() - 1)], 0.20)
	var count := 1 + (_filter_tier - 3) % 4
	for i in count:
		var y := 0.139 + float(i) * 0.043
		_cylinder(_filter_art, at + Vector3.UP * y, Vector3.UP, 0.1265, 0.020, finish)
	if _filter_tier >= 7:
		var branch := _branch_position(at, along)
		_cylinder(_filter_art, branch + Vector3.UP * 0.14, Vector3.UP, 0.071, 0.225, finish)
		_cylinder(_filter_art, branch + Vector3.UP * 0.253, Vector3.UP, 0.082, 0.025, rubber)
		_cylinder(_filter_art, at.lerp(branch, 0.5) + Vector3.UP * 0.212, along, 0.025, 0.17, rubber)
	if _filter_tier >= 9:
		var cap := CylinderMesh.new()
		cap.top_radius = 0.044
		cap.bottom_radius = 0.073
		cap.height = 0.033
		cap.radial_segments = 6 if _filter_tier == 10 else 16
		_place(_filter_art, cap, _branch_position(at, along) + Vector3.UP * 0.278, finish)

func _branch_position(at: Vector3, along: Vector3) -> Vector3:
	return at + along * 0.21

func _filter_plate(at: Vector3, along: Vector3) -> void:
	# The badge is kiln-printed on its own face. No floating glyphs or
	# coplanar backing face: the mount ends 2.5 mm behind the enamel.
	# Face across the pipe so the secondary stage-7 cartridge cannot hide the badge.
	var facing := Vector3(-along.z, 0.0, along.x).normalized()
	if facing.length_squared() < 0.5:
		facing = Vector3.BACK
	if facing.z < 0:
		facing = -facing
	var mount := Node3D.new()
	mount.name = &"PlateMount"
	mount.position = at
	mount.rotation.y = atan2(facing.x, facing.z)
	_filter_art.add_child(mount)
	_box(mount, Vector3(0, 0.258, 0.125), Vector3(0.113, 0.058, 0.019),
		_mat(&"badge_mount", Color("#574e42"), 0.20))
	var face := QuadMesh.new()
	face.size = Vector2(0.111, 0.0555)
	var ink := _mat(StringName("printed_filter_%d" % _filter_tier), Color.WHITE, 0.04)
	ink.albedo_texture = preload("res://gameplay/filter_badges.png")
	ink.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var cell := clampi(_filter_tier - 1, 0, 9)
	ink.uv1_scale = Vector3(255.0 / 1280.0, 127.0 / 256.0, 1)
	ink.uv1_offset = Vector3((float(cell % 5) * 256.0 + 0.5) / 1280.0,
		(floorf(float(cell) / 5.0) * 128.0 + 0.5) / 256.0, 0)
	var badge := _place(mount, face, Vector3(0, 0.258, 0.137), ink)
	badge.name = &"PrintedFilterPlate"


func _update_pressure_color() -> void:
	if not is_instance_valid(_gauge):
		return
	var finish := _mat(&"gauge_low", Color("da7258"), 0.06)
	if _pressure >= 60:
		finish = _mat(&"gauge_ok", Color("92c7b5"), 0.06)
	elif _pressure >= 25:
		finish = _mat(&"gauge_mid", Color("e9bc67"), 0.06)
	_gauge.material_override = finish

func _mat(key: StringName, color: Color, metallic: float) -> StandardMaterial3D:
	if _materials.has(key):
		return _materials[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = 0.62
	_materials[key] = mat
	return mat

func _place(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = material
	parent.add_child(part)
	return part

func _cylinder(parent: Node3D, at: Vector3, axis: Vector3, radius: float, length: float, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 12
	mesh.rings = 1
	var part := _place(parent, mesh, at, material)
	part.quaternion = Quaternion(Vector3.UP, axis.normalized())
	return part

func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_place(parent, mesh, at, material)
