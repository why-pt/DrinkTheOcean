extends Node3D
## Cosmetic one-shot. Position is local to this effect host; no gameplay writes.
## Outcomes: gift, parents, paid, splash. Unknown outcomes do nothing.

const DURATION := 0.79
var _pop: Node3D
var _origin := Vector3.ZERO
var _age := 0.0
var _kind := ""
var _droplets: Array[Node3D] = []
const SPLASH_VELOCITY := [Vector3(-0.49, 0.68, 0.25), Vector3(0.10, 0.83, 0.31), Vector3(0.46, 0.49, 0.38)]

func _ready() -> void:
	set_process(false)

func play(at_pos: Vector3, outcome: String) -> void:
	if outcome not in ["gift", "parents", "paid", "splash"]:
		return
	if is_instance_valid(_pop):
		_pop.hide()
		_pop.queue_free()
	_pop = Node3D.new()
	add_child(_pop)
	_origin = at_pos
	_age = 0.0
	_kind = outcome
	_droplets.clear()
	_pop.position = _origin
	_pop.scale = Vector3.ONE * 0.05
	var brass := _finish("#a6693e")
	var cream := _finish("#fff0b9")
	var aqua := _finish("#57bdbb")
	match outcome:
		"gift":
			_drop(_pop, aqua, cream)
			_sparks(cream)
		"parents":
			_figure(Vector3(-0.064, 0.005, -0.010), 1.0, _finish("#38556a"), cream)
			_figure(Vector3(0.065, -0.012, 0.010), 0.86, _finish("#60b1a3"), cream)
			_sparks(cream)
		"paid":
			var rim := _disc(0.084, 0.026)
			_piece(rim, brass, Vector3.ZERO).rotation.x = PI * 0.5
			var face := _disc(0.072, 0.012)
			var gold := _finish("#ecb958")
			for side in [-1, 1]:
				var plate := _piece(face, gold, Vector3(0, 0, side * 0.016))
				plate.rotation.x = PI * 0.5
				var logo := BoxMesh.new()
				logo.size = Vector3(0.039, 0.043, 0.009)
				_piece(logo, aqua, Vector3(0, 0, side * 0.024)).rotation.z = PI * 0.25
			_sparks(cream)
		"splash":
			for i in 3:
				var pivot := Node3D.new()
				_pop.add_child(pivot)
				pivot.rotation.z = 0.45 - float(i) * 0.40
				pivot.scale = Vector3.ONE * (0.32 - 0.042 * float(i))
				_drop(pivot, aqua, cream)
				_droplets.append(pivot)
	set_process(true)

func _drop(parent: Node3D, aqua: Material, highlight: Material) -> void:
	var body := _sphere(12, 7)
	_piece(body, aqua, Vector3.ZERO, Vector3(0.135, 0.166, 0.115), parent)
	var cone := CylinderMesh.new()
	cone.radial_segments = 10
	cone.top_radius = 0.002
	cone.bottom_radius = 0.052
	cone.height = 0.11
	_piece(cone, aqua, Vector3(0, 0.084, 0), Vector3.ONE, parent)
	_piece(body, highlight, Vector3(-0.027, 0.021, 0.052), Vector3(0.024, 0.043, 0.014), parent)

func _figure(anchor: Vector3, size: float, outfit: Material, head: Material) -> void:
	var shell := _sphere(12, 6)
	var body := _piece(shell, outfit, anchor + Vector3(0, -0.021, 0), Vector3(0.110, 0.123, 0.083) * size)
	body.rotation.z = anchor.x * -2.0
	_piece(shell, head, anchor + Vector3(0, 0.070 * size, 0), Vector3.ONE * (0.083 * size))

func _sparks(cream: Material) -> void:
	var spark := _sphere(5, 3)
	for i in 3:
		var angle := TAU * i / 3.0
		_piece(spark, cream, Vector3(cos(angle) * 0.135, 0.045 + i * 0.019,
			sin(angle) * 0.135), Vector3(0.020, 0.027, 0.020))

func _sphere(segments: int, rings: int) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radial_segments = segments
	mesh.rings = rings
	return mesh

func _process(delta: float) -> void:
	if not is_instance_valid(_pop):
		set_process(false)
		return
	_age += delta
	var duration := 0.56 if _kind == "splash" else DURATION
	var t := clampf(_age / duration, 0, 1)
	if t >= 1.0:
		_pop.queue_free()
		_pop = null
		set_process(false)
		return
	if _kind == "splash":
		_pop.scale = Vector3.ONE
		for i in _droplets.size():
			var droplet := _droplets[i]
			droplet.position = SPLASH_VELOCITY[i] * t + Vector3(0, -0.72 * t * t, 0)
			var size := (0.32 - 0.042 * float(i)) * (1.0 - smoothstep(0.62, 1.0, t))
			droplet.scale = Vector3.ONE * maxf(0.002, size)
		return
	var eased := 1.0 - pow(1.0 - t, 3.0)
	var spin := TAU * t
	_pop.position = _origin + Vector3(sin(spin) * 0.08 * (1.0 - t),
		0.27 * eased + sin(PI * t) * 0.085, -0.22 * eased)
	_pop.rotation.y = TAU * 0.74 * eased
	var appearance := smoothstep(0.0, 0.21, t) * (1.0 - smoothstep(0.60, 1.0, t))
	_pop.scale = Vector3.ONE * maxf(0.015, appearance)

func _disc(radius: float, thickness: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = thickness
	mesh.radial_segments = 24
	mesh.rings = 0
	return mesh

func _finish(color: String) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = Color(color)
	finish.roughness = 0.53
	return finish

func _piece(mesh: Mesh, finish: Material, position_at: Vector3, sizing := Vector3.ONE, parent: Node3D = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = finish
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else _pop).add_child(node)
	node.position = position_at
	node.scale = sizing
	return node
