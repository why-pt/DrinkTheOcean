extends Node3D
## Cosmetic seabed discoveries. World coordinates are relative to the island.

const OpenMap = preload("res://gameplay/open_map.gd")
const THRESHOLDS: Array[int] = [10, 30, 60, 90]
var _sites: Array[Node3D] = []
var _visible_count := -1

func _ready() -> void:
	_shells(_coastal_site(Vector2(9.3, 17.4)))
	_pool(_coastal_site(Vector2(-17.8, -6.8)))
	_coral(_coastal_site(Vector2(-0.2, -5.40)))
	_crate(_coastal_site(Vector2(14.2, -10.0)))
	update_reveal(0, 1)

func update_reveal(completed_ml: int, quota_ml: int) -> void:
	if _sites.size() != THRESHOLDS.size():
		return
	var count := 0
	if quota_ml > 0:
		for threshold in THRESHOLDS:
			if clampi(completed_ml, 0, quota_ml) * 100 >= quota_ml * threshold:
				count += 1
	if count == _visible_count:
		return
	_visible_count = count
	for i in _sites.size():
		_sites[i].visible = i < count

func _coastal_site(at: Vector2) -> Node3D:
	return _site(Vector3(at.x, OpenMap.ground_y(at), at.y))

func _site(at: Vector3) -> Node3D:
	var site := Node3D.new()
	add_child(site)
	site.position = at
	_sites.append(site)
	return site

func _shells(parent: Node3D) -> void:
	var ivory := _finish("#fff0cf", 0.72)
	var peach := _finish("#f1a793", 0.67)
	var shadow := _finish("#bf7d72", 0.76)
	for i in 3:
		var shell := Node3D.new()
		parent.add_child(shell)
		# Seat each shell in the real sand, rather than on a separate flat-color pad.
		var offset: Vector2 = [Vector2(-0.15, 0.04), Vector2(0.12, -0.085), Vector2(0.10, 0.115)][i]
		var anchor := Vector2(parent.position.x, parent.position.z) + offset
		var surface := OpenMap.ground_y(anchor)
		shell.position = Vector3(offset.x, surface - parent.position.y - 0.003, offset.y)
		shell.rotation.y = [0.34, -0.72, 0.82][i]
		shell.scale *= [1.0, 0.80, 0.62][i]
		_ellipsoid(shell, Vector3(0, 0.014, 0.019), Vector3(0.135, 0.040, 0.116), peach if i == 1 else ivory, 10)
		for rib in range(-2, 3):
			var ridge := _ellipsoid(shell, Vector3(rib * 0.023, 0.027, 0.022), Vector3(0.014, 0.019, 0.099), shadow if i == 1 else peach, 6)
			ridge.rotation.y = -0.15 * rib
		_ellipsoid(shell, Vector3(0, 0.015, -0.034), Vector3(0.049, 0.025, 0.031), ivory, 8)

func _pool(parent: Node3D) -> void:
	var slate := _finish("#64797a", 0.91)
	var moss := _finish("#92a17d", 0.94)
	var water := _finish("#39999e", 0.24, 0.11)
	_ellipsoid(parent, Vector3(0, 0.028, 0), Vector3(0.88, 0.051, 0.51), water, 16)
	_ellipsoid(parent, Vector3(-0.07, 0.055, 0.02), Vector3(0.57, 0.012, 0.23), _finish("#74c9bf", 0.29), 14)
	for i in 9:
		var a := i * TAU / 9.0
		var stone := _ellipsoid(parent, Vector3(sin(a) * 0.43, 0.052 + (i % 3) * 0.017, cos(a) * 0.26),
			Vector3(0.27, 0.13 + (i % 4) * 0.027, 0.21), moss if i % 3 == 2 else slate, 7)
		stone.rotation.y = a * 1.77

func _coral(parent: Node3D) -> void:
	var blue := _finish("#587c81", 0.87)
	var coral := _finish("#df817a", 0.83)
	var tip := _finish("#ffc9a6", 0.82)
	_ellipsoid(parent, Vector3.ZERO, Vector3(0.57, 0.11, 0.38), blue, 8)
	for i in 4:
		var foot := Vector3((i - 1.5) * 0.10, 0.04, (i % 2 - 0.5) * 0.13)
		var fork := foot + Vector3((i - 1.5) * 0.04, 0.16 + (i % 3) * 0.047, 0.010)
		_branch(parent, foot, fork, 0.037, 0.024, coral)
		for side in [-1, 1]:
			var end := fork + Vector3(side * 0.057, 0.087 - (i % 2) * 0.017, side * 0.032)
			_branch(parent, fork - Vector3(0, 0.026, 0), end, 0.019, 0.010, coral)
			_ellipsoid(parent, end, Vector3(0.032, 0.045, 0.030), tip, 7)

func _crate(parent: Node3D) -> void:
	var old_wood := _finish("#917454", 0.88)
	var weathered := _finish("#b1946c", 0.91)
	var iron := _finish("#596969", 0.62, 0.25)
	var base := Node3D.new()
	parent.add_child(base)
	base.position.y = 0.098
	base.rotation = Vector3(0.14, 0.48, -0.19)
	_box(base, Vector3.ZERO, Vector3(0.38, 0.24, 0.28), old_wood)
	for xi: int in [-1, 1]:
		_box(base, Vector3(xi * 0.123, 0.012, 0.149), Vector3(0.050, 0.260, 0.028), iron)
		_box(base, Vector3(xi * 0.123, 0.134, 0), Vector3(0.050, 0.028, 0.30), iron)
	for j in 3:
		_box(base, Vector3(0, -0.075 + j * 0.073, 0.145), Vector3(0.37, 0.060, 0.018), weathered)
		_box(base, Vector3(0, 0.122, -0.091 + j * 0.088), Vector3(0.37, 0.014, 0.076), weathered)
	var seal := _finish("#588f8c", 0.89)
	_box(base, Vector3(0.012, 0.040, 0.158), Vector3(0.058, 0.055, 0.01), seal)
	_ellipsoid(parent, Vector3(0.22, 0.008, 0.12), Vector3(0.24, 0.052, 0.13), _finish("#4d7271", 0.88), 7)

func _finish(color: String, rough: float, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color)
	material.roughness = rough
	material.metallic = metallic
	return material

func _box(parent: Node3D, at: Vector3, dimensions: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	_place(parent, mesh, at, material)

func _ellipsoid(parent: Node3D, at: Vector3, dimensions: Vector3, material: Material, sides: int) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = sides
	mesh.rings = 5
	var instance := _place(parent, mesh, at, material)
	instance.scale = dimensions
	return instance

func _branch(parent: Node3D, from: Vector3, to: Vector3, bottom: float, top: float, material: Material) -> void:
	var direction := to - from
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 7
	mesh.rings = 0
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = direction.length()
	var instance := _place(parent, mesh, (from + to) * 0.5, material)
	var up := direction.normalized()
	var front := Vector3.RIGHT.cross(up).normalized()
	instance.basis = Basis(up.cross(front), up, front)

func _place(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	parent.add_child(instance)
	instance.position = at
	return instance
