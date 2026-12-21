extends RefCounted
## Northern navigational silhouettes. This layer is static scenery, never creates collision.

const RIDGE_CENTER := Vector2(-26.8, 50.8)
const CAPE_CENTER := Vector2(-4.8, 102.8)

static func populate(parent: Node3D, terrain_height: Callable) -> void:
	if not terrain_height.is_valid() or parent.has_node("NorthernWaymarks"):
		return
	var root := Node3D.new()
	root.name = "NorthernWaymarks"
	parent.add_child(root)
	var oak := _mat("#77563e")
	var dark := _mat("#4d4136")
	var silver := _mat("#879597", 0.39)
	var stone := _mat("#8b8d82")
	var stone_light := _mat("#a9a697")
	var teal := _mat("#406d77", 0.13)
	var cream := _mat("#dcc99f")
	var coral := _mat("#b85947")
	_ridge(root, terrain_height, oak, dark, silver, stone, stone_light, cream, coral)
	_cape(root, terrain_height, oak, dark, silver, stone, stone_light, cream, teal)

static func _ridge(root: Node3D, height: Callable, oak: Material, dark: Material, metal: Material,
		stone: Material, stone_light: Material, cream: Material, coral: Material) -> void:
	var station := Node3D.new()
	station.name = "RidgeWindsock"
	root.add_child(station)
	var origin := _ground(RIDGE_CENTER, height)
	station.position = origin
	var feet: Array[Vector3] = []
	var crowns: Array[Vector3] = []
	for corner: Vector2 in [Vector2(-1.11,-0.83), Vector2(1.11,-0.83), Vector2(1.11,0.83), Vector2(-1.11,0.83)]:
		var foot := _ground(RIDGE_CENTER + corner, height) - origin
		var crown := Vector3(corner.x * 0.29, 2.85, corner.y * 0.36)
		feet.append(foot)
		crowns.append(crown)
		_cylinder(station, foot + Vector3.UP * 0.085, 0.206, 0.235, 0.238, stone, 7)
		_cylinder(station, foot + Vector3.UP * 0.192, 0.174, 0.203, 0.050, stone_light, 7)
		_bar(station, foot + Vector3.UP * 0.20, crown, 0.126, oak)
		_bar(station, foot + Vector3.UP * 0.195, foot.lerp(crown, 0.19), 0.141, metal)
	for i in feet.size():
		var j := (i + 1) % feet.size()
		_bar(station, feet[i].lerp(crowns[i], 0.22), feet[j].lerp(crowns[j], 0.63), 0.071, dark)
		_bar(station, feet[j].lerp(crowns[j], 0.22), feet[i].lerp(crowns[i], 0.63), 0.071, oak)
		_bar(station, crowns[i].lerp(feet[i], 0.12), crowns[j].lerp(feet[j], 0.12), 0.084, oak)
	_box(station, Vector3(0, 2.82, 0), Vector3(0.866, 0.111, 0.795), dark)
	_cylinder(station, Vector3.UP * 3.401, 0.056, 0.079, 1.174, metal, 12)
	_cylinder(station, Vector3.UP * 3.996, 0.086, 0.086, 0.049, dark, 12)
	# Collar and trailing cloth read from the approach and the ridge crest.
	var sock := Node3D.new()
	station.add_child(sock)
	sock.position = Vector3(0.025, 4.015, 0.006)
	sock.rotation.y = -0.36
	var collar := TorusMesh.new()
	collar.inner_radius = 0.217
	collar.outer_radius = 0.248
	collar.rings = 12
	collar.ring_segments = 24
	var rim := _place(sock, Vector3.ZERO, collar, metal)
	rim.rotation.z = PI * 0.5
	var fabric_red := coral.duplicate() as StandardMaterial3D
	var fabric_cream := cream.duplicate() as StandardMaterial3D
	fabric_red.cull_mode = BaseMaterial3D.CULL_DISABLED
	fabric_cream.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	var windsock := ArrayMesh.new()
	for band in 5:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(fabric_red if band % 2 == 0 else fabric_cream)
		for step in 3:
			var u := float(band * 3 + step) / 15.0
			var v := float(band * 3 + step + 1) / 15.0
			for i in 16:
				var a := TAU * float(i) / 16.0
				var b := TAU * float(i + 1) / 16.0
				for sample: Vector2 in [Vector2(u,a),Vector2(v,a),Vector2(u,b),Vector2(u,b),Vector2(v,a),Vector2(v,b)]:
					st.add_vertex(_cloth_point(sample.x, sample.y))
		st.generate_normals()
		st.commit(windsock)
	_place(sock, Vector3.ZERO, windsock, null)

static func _cloth_point(u: float, angle: float) -> Vector3:
	var rad := lerpf(0.232, 0.102, pow(u, 0.85)) * (1.0 + 0.035 * sin(angle * 3.0 - u * 9.0) * u)
	var droop := -0.11 * u - 0.155 * u * u
	return Vector3(1.73 * u, droop + rad * cos(angle), 0.18 * u * u + rad * sin(angle))

static func _cape(root: Node3D, height: Callable, oak: Material, dark: Material, metal: Material,
		stone: Material, stone_light: Material, cream: Material, teal: Material) -> void:
	var lookout := Node3D.new()
	lookout.name = "NorthCapeLookout"
	root.add_child(lookout)
	# Thin, ground-hugging boardwalk: screen-left and approach edges have no lip or barrier.
	var plank_materials: Array[StandardMaterial3D] = [_mat("#9f7852"), _mat("#ae8660"), _mat("#8e6e52")]
	var st := SurfaceTool.new()
	var planks := ArrayMesh.new()
	for color in plank_materials.size():
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(plank_materials[color])
		for row in range(color, 12, 3):
			var z1 := -1.60 + row * 0.242
			var z2 := z1 + 0.227
			for strip in 8:
				var x1 := -1.54 + strip * 0.385
				var x2 := x1 + 0.385
				for offset: Vector2 in [Vector2(x1,z1),Vector2(x2,z1),Vector2(x1,z2), Vector2(x1,z2),Vector2(x2,z1),Vector2(x2,z2)]:
					st.add_vertex(_ground(CAPE_CENTER + offset, height) + Vector3.UP * 0.025)
		st.generate_normals()
		st.commit(planks)
	_place(lookout, Vector3.ZERO, planks, null)
	# Low dressed-stone perimeter on the seaward side only; both flanks remain open.
	for index in 6:
		var x := lerpf(-1.35, 1.35, float(index) / 5.0)
		var a := _ground(CAPE_CENTER + Vector2(x, 1.313 + 0.07 * cos(x * 2.0)), height)
		var footing := _box(lookout, a + Vector3.UP * 0.113, Vector3(0.525, 0.27, 0.295), stone)
		footing.rotation.y = sin(index * 2.7) * 0.083
		var cap := _box(lookout, a + Vector3.UP * (0.25 + 0.014 * sin(index)), Vector3(0.526, 0.105, 0.318), stone_light)
		cap.rotation.y = cos(index * 2.5) * 0.042
	var mast := _ground(CAPE_CENTER + Vector2(1.75, 0.88), height)
	_cylinder(lookout, mast + Vector3.UP * 0.15, 0.187, 0.269, 0.33, stone, 8)
	_cylinder(lookout, mast + Vector3.UP * 1.50, 0.065, 0.107, 2.82, oak, 12)
	for y in [0.34, 1.62, 2.76]:
		_cylinder(lookout, mast + Vector3.UP * y, 0.095, 0.102, 0.069, metal, 12)
	_cylinder(lookout, mast + Vector3.UP * 2.96, 0.053, 0.092, 0.114, dark, 10)
	var pivot := mast + Vector3(0, 2.615, -0.103)
	for aim: Vector2 in [Vector2(-0.88, 0.33), Vector2(0.73, -0.51)]:
		var endpoint := pivot + Vector3(aim.x, aim.y, 0)
		_bar(lookout, pivot, endpoint, 0.137, teal)
		_bar(lookout, pivot.lerp(endpoint, 0.55), pivot.lerp(endpoint, 0.80), 0.146, cream)
		var vane := _box(lookout, endpoint, Vector3(0.29, 0.249, 0.083), teal)
		vane.rotation.z = atan2(aim.y, aim.x)
	_box(lookout, pivot, Vector3(0.262, 0.230, 0.155), metal)

static func _ground(at: Vector2, height: Callable) -> Vector3:
	return Vector3(at.x, float(height.call(at)), at.y)

static func _mat(color: String, metallic := 0.0) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = Color(color)
	finish.roughness = 0.79
	finish.metallic = metallic
	return finish

static func _place(parent: Node3D, at: Vector3, mesh: Mesh, material: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = material
	item.position = at
	parent.add_child(item)
	return item

static func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _place(parent, at, mesh, material)

static func _cylinder(parent: Node3D, at: Vector3, top: float, bottom: float, h: float, material: Material, sides: int) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = h
	mesh.radial_segments = sides
	mesh.rings = 0
	_place(parent, at, mesh, material)

static func _bar(parent: Node3D, a: Vector3, b: Vector3, width: float, material: Material) -> void:
	var delta := b - a
	var item := _box(parent, a.lerp(b, 0.5), Vector3(width, delta.length(), width), material)
	item.quaternion = Quaternion(Vector3.UP, delta.normalized())
