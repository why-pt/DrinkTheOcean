extends Node3D
## Cosmetic worktop still life; root origin is the centre of its contact patch.
## Suggested placement: workshop kiosk + (0.035, 0.818, -0.212). Front faces -Z.
## No interaction, light, markers or colliders.

const Finish = preload("res://gameplay/workshop_prop_finish.gdshader")

func _ready() -> void:
	var hemp := _finish("#bc9860", 3, Vector3.RIGHT)
	var fleck := _finish("#9c764c", 3, Vector3.RIGHT)
	var brown := _finish("#a66d46", 0, Vector3.RIGHT)
	var slate := _finish("#536d6d", 1, Vector3.RIGHT)
	var zinc := _finish("#bdc6b7", 2, Vector3.RIGHT)
	var warm := _finish("#db9b51", 0, Vector3.UP)
	var palms := _finish("#4b827d", 1, Vector3.UP)
	_rope(Vector3(-0.25, 0.0, 0.01), hemp, fleck)
	_nail_tray(Vector3(-0.045, 0.0, 0.018), brown, zinc)
	_plane(Vector3(0.195, 0.0, -0.004), slate, zinc, warm, palms)

func _rope(p: Vector3, hemp: Material, binding: Material) -> void:
	# Laid coil with a single loose tail; the curved loops are one geometry.
	var points := PackedVector3Array()
	var samples := 105
	for i in samples:
		var ratio := float(i) / float(samples - 1)
		var a := PI * 6.8 * ratio + 0.45
		var r := lerpf(0.022, 0.080, ratio)
		points.append(Vector3(cos(a) * r * 1.16, 0.009 + 0.005 * sin(ratio * PI), sin(a) * r * 0.77))
	var tail := points[points.size() - 1]
	points.append(tail + Vector3(0.018, 0.002, -0.009))
	points.append(tail + Vector3(0.036, 0.000, -0.020))
	points.append(tail + Vector3(0.045, -0.001, -0.044))
	_mesh(_tube(points, 0.0079, 7), p, hemp)
	for x in [-0.059, 0.055]:
		_box(Vector3(0.010, 0.010, 0.037), p + Vector3(x, 0.019, 0.025), binding, -0.18 if x < 0 else 0.13)

func _nail_tray(p: Vector3, timber: Material, steel: Material) -> void:
	_box(Vector3(0.119, 0.012, 0.090), p + Vector3(0, 0.006, 0), timber)
	for x in [-0.052, 0.052]:
		_box(Vector3(0.015, 0.024, 0.090), p + Vector3(x, 0.023, 0), timber)
	for z in [-0.038, 0.038]:
		_box(Vector3(0.100, 0.024, 0.014), p + Vector3(0, 0.023, z), timber)
	for i in 4:
		var a: float = [0.26, 2.45, 1.05, 2.63][i]
		var direction := Vector3(cos(a), 0.0, sin(a))
		var start := p + Vector3(-0.031 + float(i) * 0.014, 0.019 + 0.003 * float(i % 2), -0.010 + 0.007 * float(i % 3))
		_rod(start, start + direction * 0.044, 0.0013, 0.0036, steel)
		_rod(start - direction * 0.006, start, 0.0063, 0.0063, steel)

func _plane(p: Vector3, slate: Material, steel: Material, warm: Material, grips: Material) -> void:
	# Recognizable carpenter's hand plane: sole, diagonally seated iron, horn, rear loop.
	_box(Vector3(0.212, 0.016, 0.086), p + Vector3(0, 0.009, 0), steel)
	_box(Vector3(0.199, 0.026, 0.075), p + Vector3(0, 0.028, 0), slate)
	_box(Vector3(0.030, 0.013, 0.056), p + Vector3(0.001, 0.042, 0), _mat("#283f43", 0.68))
	var blade := _box(Vector3(0.052, 0.009, 0.051), p + Vector3(0.008, 0.054, 0), steel)
	blade.rotation.z = 0.63
	_rod(p + Vector3(0.065, 0.034, 0), p + Vector3(0.068, 0.071, 0), 0.019, 0.015, warm)
	_rod(p + Vector3(0.068, 0.067, 0), p + Vector3(0.068, 0.078, 0), 0.020, 0.019, warm)
	var handle := PackedVector3Array([Vector3(-0.077, 0.033, 0), Vector3(-0.085, 0.061, 0),
		Vector3(-0.079, 0.082, 0), Vector3(-0.063, 0.086, 0), Vector3(-0.045, 0.073, 0),
		Vector3(-0.041, 0.046, 0), Vector3(-0.036, 0.031, 0)])
	_mesh(_tube(handle, 0.011, 8), p, grips)

func _box(size: Vector3, p: Vector3, material: Material, angle := 0.0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := _mesh(mesh, p, material)
	instance.rotation.y = angle
	return instance

func _rod(a: Vector3, b: Vector3, top: float, base: float, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = base
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 10
	var instance := _mesh(mesh, (a + b) * 0.5, material)
	instance.quaternion = Quaternion(Vector3.UP, (b - a).normalized())

func _tube(points: PackedVector3Array, radius: float, sides: int) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for i in points.size():
		var tangent := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var reference := Vector3.UP if absf(tangent.y) < 0.91 else Vector3.FORWARD
		var u := tangent.cross(reference).normalized()
		if not rings.is_empty():
			var previous_u: Vector3 = (rings.back()[0] - points[i - 1]).normalized()
			var projection := previous_u - tangent * previous_u.dot(tangent)
			if projection.length_squared() > 0.001:
				u = projection.normalized()
		var v := tangent.cross(u)
		var ring := PackedVector3Array()
		for j in sides:
			var a := TAU * float(j) / float(sides)
			ring.append(points[i] + radius * (u * cos(a) + v * sin(a)))
		rings.append(ring)
	for i in range(rings.size() - 1):
		for j in sides:
			var k := (j + 1) % sides
			for position_at: Vector3 in [rings[i][j], rings[i + 1][j], rings[i + 1][k], rings[i][j], rings[i + 1][k], rings[i][k]]:
				surface.add_vertex(position_at)
	surface.index()
	surface.generate_normals()
	return surface.commit()

func _mesh(mesh: Mesh, p: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = p
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance

func _finish(hex: String, kind: int, axis: Vector3) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = Finish
	material.set_shader_parameter("pigment", Color(hex))
	material.set_shader_parameter("preset", kind)
	material.set_shader_parameter("grain_axis", axis)
	return material

func _mat(hex: String, roughness: float, metal := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(hex)
	material.roughness = roughness
	material.metallic = metal
	return material
