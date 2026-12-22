extends SceneTree
## Tests actual batched geometry built by the production island, not its source constants.
const Island = preload("res://gameplay/trade_island.gd")
const Layout = preload("res://gameplay/harbor_arrival_layout.gd")
const Profile = preload("res://gameplay/coast_light_profile.gd")

func _initialize() -> void:
	call_deferred("_run")

func at_surface(mesh: ArrayMesh, p: Vector3, n: Vector3) -> Array:
	var result := []
	for s in mesh.get_surface_count():
		var tab := mesh.surface_get_arrays(s)
		var points: PackedVector3Array = tab[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = tab[Mesh.ARRAY_INDEX]
		for k in range(0, points.size() if ix.is_empty() else ix.size(), 3):
			var a := points[k if ix.is_empty() else ix[k]]
			var b := points[k+1 if ix.is_empty() else ix[k+1]]
			var c := points[k+2 if ix.is_empty() else ix[k+2]]
			var v := (b-a).cross(c-a)
			if v.length_squared() < 0.000000000001:
				continue
			var axis := v.normalized()
			if absf(axis.dot(n)) < 0.99999 or absf((p-a).dot(axis)) > 0.000002:
				continue
			if (b-a).cross(p-a).dot(axis) < -0.00000001 or (c-b).cross(p-b).dot(axis) < -0.00000001 or (a-c).cross(p-c).dot(axis) < -0.00000001:
				continue
			result.append((mesh.surface_get_material(s) as StandardMaterial3D).albedo_color.to_html(false))
			break
	return result

func _run() -> void:
	var island := Island.new()
	root.add_child(island)
	island.set_process(false)
	var shelter := island.get_node("HarborArrivalArt/SuppliesLeanTo") as Node3D
	var bad := 0
	var tests := 0
	for rank in [0,1,10]:
		island.update_tourism({"port":rank,"beach":0,"cabins":0},0)
		tests += 1
		if shelter.visible != (rank > 0): bad += 1
	var mesh := (shelter.get_node("JoinedHarborTimber") as MeshInstance3D).mesh as ArrayMesh
	var boots_bad := 0
	for x in [-Layout.POST_X,Layout.POST_X]:
		for z in [-Layout.POST_Z,Layout.POST_Z]:
			for n: Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
				var p := Vector3(x,.049,z) + n*.035
				var paints := at_surface(mesh,p,n)
				tests += 1
				if paints != ["4b5757"]:
					boots_bad += 1
	var cloth_bad := 0
	for i in 4:
		var seam := -.312 + float(i)*.208
		for delta: float in [-.00024,.00024]:
			for side: float in [-1.0,1.0]:
				var p := Vector3(seam+delta,2.075,0) + Vector3(0,.017*side,.112).rotated(Vector3.RIGHT,.15)
				var n := (Vector3.UP*side).rotated(Vector3.RIGHT,.15)
				var paints := at_surface(mesh,p,n)
				tests += 1
				var stripe := i if delta < 0 else i+1
				var expected := "ead4a6" if stripe%2 == 0 else "4d8c83"
				if paints != [expected]:
					cloth_bad += 1
	bad += boots_bad + cloth_bad
	print("HARBOR_CANOPY probes=",tests," duplicate_or_missing_foot_faces=",boots_bad," ambiguous_or_missing_cloth_samples=",cloth_bad," errors=",bad)
	var output := OS.get_environment("CANOPY_PNG")
	if not output.is_empty() and DisplayServer.get_name() != "headless":
		var cam := Camera3D.new()
		root.add_child(cam)
		cam.current=true
		cam.environment=island.beach_environment
		cam.position = shelter.global_position + Vector3(-1.48,1.62,1.85)
		cam.look_at(shelter.global_position + Vector3(0,1.08,0))
		var sun:=DirectionalLight3D.new()
		root.add_child(sun)
		Profile.configure_sun(sun)
		sun.shadow_enabled=true
		island.update_sun(sun.global_basis.z)
		for frame in 5: await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(output) != OK: bad += 1
	quit(0 if bad == 0 else 1)
