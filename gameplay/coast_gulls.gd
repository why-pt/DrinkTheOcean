extends Node3D


var _birds: Array[Node3D] = []
var _left: Array[Node3D] = []
var _right: Array[Node3D] = []
var washer_flight := 0.0
var _time: = 0.0
var _world_seconds: = -1.0

func follow_world_clock(ms: float) -> void :
	_world_seconds = fposmod(ms / 60000.0, 48.0)
var _white: = _color("#f8ecd5")
var _wing: = _color("#c8d6dc")
var _tip: = _color("#435561")
var _beak: = _color("#daa241")

func _ready() -> void :
	for index in 3:
		var bird: = Node3D.new()
		add_child(bird)
		_birds.append(bird)
		bird.scale *= [1.0, 0.84, 0.77][index]
		_ellipsoid(bird, Vector3(0, 0, 0), Vector3(0.19, 0.19, 0.41), _white)
		_ellipsoid(bird, Vector3(0, 0.064, 0.158), Vector3(0.14, 0.15, 0.15), _white)
		_ellipsoid(bird, Vector3(0, 0.041, 0.265), Vector3(0.071, 0.053, 0.105), _beak)
		_ellipsoid(bird, Vector3(0, 0.015, -0.216), Vector3(0.13, 0.062, 0.19), _wing)
		for side: int in [-1, 1]:
			_ellipsoid(bird, Vector3(side * 0.061, 0.079, 0.201), Vector3.ONE * 0.032, _tip)
			var hinge: = Node3D.new()
			hinge.position = Vector3(side * 0.073, 0.037, -0.02)
			bird.add_child(hinge)
			_wing_mesh(hinge, side)
			if side < 0:
				_left.append(hinge)
			else:
				_right.append(hinge)
	_process(0.0)

func _process(delta: float) -> void :
	_time = _world_seconds if _world_seconds >= 0.0 else fmod(_time + delta, 48.0)
	for i in _birds.size():
		var cycle: = fposmod(_time + 16.0 * i, 48.0)
		var path: = _flight(cycle)
		var dt: = 0.04
		var next: = _flight(fposmod(cycle + dt, 48.0))
		if i == 0 and washer_flight > 0.0:
			# One existing gull detours towards the outside lip of the stall.
			path = _wash_flight(path,washer_flight)
			next = _wash_flight(next,maxf(0.0,washer_flight-dt))
		var bird: = _birds[i]
		bird.position = path
		var velocity: = next - path
		var resting: = cycle >= 35.0 and cycle < 42.0 and not (i == 0 and washer_flight > 0.0)
		if resting or velocity.length_squared() < 1e-05:
			bird.rotation = Vector3(0.02, 0.52, 0.0)
		else:
			bird.rotation = Vector3( - atan2(velocity.y, Vector2(velocity.x, velocity.z).length()) * 0.7, 
				atan2(velocity.x, velocity.z), sin(cycle * TAU / 24.0) * 0.3)
		var stroke: = sin(cycle * TAU * 2.45) * 0.48
		var glide: = smoothstep(0.2, 0.78, sin(cycle * TAU / 6.0) * 0.5 + 0.5)
		var tuck: = 0.0
		if cycle >= 34.0 and cycle < 43.0 and not (i == 0 and washer_flight > 0.0):
			tuck = smoothstep(34.0, 35.0, cycle) * (1.0 - smoothstep(42.0, 43.0, cycle))
		var opening: = lerpf(stroke * (1.0 - glide), -1.32, tuck)
		_left[i].rotation.z = - opening
		_right[i].rotation.z = opening
		_left[i].rotation.y = -0.51 * tuck
		_right[i].rotation.y = 0.51 * tuck

func sound_position(index: int) -> Vector3:
	if _birds.is_empty(): return Vector3.INF
	return _birds[posmod(index, _birds.size())].global_position

func _wash_flight(ordinary: Vector3, left: float) -> Vector3:
	const Base = preload("res://gameplay/trade_base_layout.gd")
	const Land = preload("res://gameplay/open_map.gd")
	var t:=clampf(1.0-left/5.0,0.0,1.0)
	var contact:=Base.CHECKOUT_FRAME
	var swoop:=Vector3(contact.x-.3+(t-.5)*8.0,Land.ground_y(contact)+2.35+absf(t-.5)*1.8,contact.y+1.0)
	return ordinary.lerp(swoop,smoothstep(0,.35,t)*(1.0-smoothstep(.64,1,t)))

func _flight(t: float) -> Vector3:
	var perch: = Vector3(4.43, 0.758, -6.44)
	var phase: = t * TAU / 24.0
	var cruise: = Vector3(3.1 + sin(phase) * 5.2, 2.45 + cos(phase * 2.0) * 0.42, -7.0 + cos(phase) * 4.1)
	if t >= 30.0 and t <= 35.0:
		return cruise.lerp(perch, smoothstep(30.0, 35.0, t))
	if t > 35.0 and t < 42.0:
		return perch + Vector3.UP * sin(t * TAU * 0.7) * 0.007
	if t >= 42.0 and t < 47.0:
		return perch.lerp(cruise, smoothstep(42.0, 47.0, t))
	return cruise

func _wing_mesh(parent: Node3D, side: int) -> void :
	var leading: = Vector3(side * 0.29, 0.012, 0.058)
	var bend: = Vector3(side * 0.3, -0.018, -0.082)
	var root_back: = Vector3(0, -0.02, -0.127)
	var outer: = Vector3(side * 0.51, -0.027, -0.123)
	var feather: = Vector3(side * 0.39, -0.026, -0.147)
	_sheet(parent, [Vector3(0, 0, 0.091), leading, root_back, leading, bend, root_back], _wing)
	_sheet(parent, [leading, outer, bend, bend, outer, feather], _tip)

func _sheet(parent: Node3D, points: Array[Vector3], material: Material) -> void :
	var geometry: = SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	geometry.set_smooth_group(-1)
	for point in points:
		geometry.add_vertex(point)
	geometry.generate_normals()
	_display(parent, geometry.commit(), material)

func _ellipsoid(parent: Node3D, at: Vector3, dimensions: Vector3, material: Material) -> void :
	var mesh: = SphereMesh.new()
	mesh.radial_segments = 8
	mesh.rings = 4
	var node: = _display(parent, mesh, material)
	node.position = at
	node.scale = dimensions

func _display(parent: Node3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	var part: = MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func _color(hex_color: String) -> StandardMaterial3D:
	var material: = StandardMaterial3D.new()
	material.albedo_color = Color(hex_color)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.82
	return material
