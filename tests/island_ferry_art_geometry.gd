extends SceneTree
const Art = preload("res://gameplay/island_ferry_art.gd")
const Ferry = preload("res://economy/isle_resident_ferry.gd")
const Map = preload("res://gameplay/open_map.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var shape := Art.new()
	root.add_child(shape)
	var last_volume := 0.0
	for r in range(11):
		shape.set_rank(r)
		assert(shape.rank() == r and shape.scale == Vector3.ONE)
		var stage := shape.get_node("FerryRank%02d" % r)
		var keel := stage.get_node("FerryBatchedMesh") as MeshInstance3D
		var m := keel.mesh as ArrayMesh
		var bb := m.get_aabb()
		var berth := shape.berth_center()
		var dock := shape.boarding_local()
		assert(absf(berth.x + dock.x - 3.35) < 0.001)
		assert(is_equal_approx(berth.y + dock.z, -6.05))
		assert(absf(Map.TIDE_FULL + dock.y - Map.foot_y(Vector2(3.88,-6.05))) < 0.01)
		assert(bb.get_volume() > last_volume and bb.size.z > 2.0 and bb.position.y < -0.10)
		assert(m.get_surface_count() >= 12 and m.get_surface_count() <= 16)
		var vertices := 0
		for surf in m.get_surface_count():
			var array := m.surface_get_arrays(surf)
			for vertex: Vector3 in array[Mesh.ARRAY_VERTEX]:
				assert(vertex.is_finite())
			vertices += array[Mesh.ARRAY_VERTEX].size()
		assert(vertices < 19000)
		last_volume = bb.get_volume()
		var placed := {}
		for i in Ferry.SEAT_COUNTS[r]:
			var p := shape.passenger_local(i)
			assert(p.is_finite() and is_equal_approx(p.y, Art.DECK) and absf(p.x) < shape.beam_half()-0.12)
			assert(p.z <= 0.51 and p.z > bb.position.z+0.65)
			assert(not placed.has(p))
			placed[p] = true
		print("ferry rank %02d: %s usable places, beam %.2f, hull %.2f, %d batch surfaces, %d vertices" %
			[r,placed.size(),shape.beam_half()*2.0,bb.size.z,m.get_surface_count(),vertices])
	print("FERRY ART PASS")
	quit()
