extends SceneTree
# Integrated Main test for the map/presentation only; no new world state.
const MainScene = preload("res://Main.tscn")
const Session = preload("res://network/session.gd")
const Map = preload("res://gameplay/open_map.gd")
const Biomes = preload("res://gameplay/north_biomes.gd")
const PORT := 35522
const CORRIDOR := [Vector2(36,46),Vector2(36.88,46.47),Vector2(38.52,45.59),Vector2(41.55,45.77),
	Vector2(44.2,46.83),Vector2(46.1,48.10),Vector2(47.20,49.24)]
const GROUNDS := {
	"DuneOutpost": Vector2(53.2,72.1),
	"SurveyCartStop": Vector2(2.4,74.7),
	"SurveyRestStones": Vector2(1.06,73.94)
}
var issues := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func _require(ok: bool, label: String) -> void:
	if not ok:
		issues.append(label)

func _by_script(world: Node, wanted: Script) -> Node3D:
	for child in world.get_children():
		if child.get_script() == wanted:
			return child as Node3D
	return null

func _walk_corridor() -> void:
	for i in range(1, CORRIDOR.size()):
		var start: Vector2 = CORRIDOR[i - 1]
		var finish: Vector2 = CORRIDOR[i]
		var count := ceili(start.distance_to(finish) / 0.1)
		var heading := (finish-start).normalized().orthogonal()
		var p := start
		for j in range(1, count + 1):
			var q := start.lerp(finish, float(j) / count)
			if not Map.walk(p, q, Map.TIDE_FULL+0.12).is_equal_approx(q) or not Map.walkable(q+heading*0.20, Map.TIDE_FULL+0.12) or not Map.walkable(q-heading*0.20, Map.TIDE_FULL+0.12):
				issues.append("Far Bay overlook route blocked at %s" % q)
				return
			p = q

func _count_solids(start: Node) -> Array:
	var result := [0,0]
	var pending: Array[Node] = [start]
	while not pending.is_empty():
		var entry: Node = pending.pop_back()
		if entry is CollisionObject3D or entry is CollisionShape3D or entry is CollisionPolygon3D:
			result[0] += 1
		if entry is MeshInstance3D and entry.mesh != null:
			result[1] += 1
		pending.append_array(entry.get_children())
	return result

func _check_north(biome: Node3D) -> void:
	var stats: Dictionary = biome.placement_stats()
	var positions: Array = biome._positions
	var field := [int(stats.canopy),int(stats.understory),int(stats.coastal),int(stats.meadow),int(stats.flowering)]
	var total := 0
	for count in field:
		total += count
	_require(total == positions.size() and total >= 1500, "inventory accounts for at least 1500 plants (%s, total %d)" % [stats,total])
	_require(stats.flowering > 0 and stats.meadow > 0, "flowering meadow variant is present")
	var actual_instances := 0
	for batch in biome.get_children():
		_require(batch is MultiMeshInstance3D and batch.multimesh != null, "foliage packed in real MultiMesh batches")
		if batch is MultiMeshInstance3D and batch.multimesh != null:
			actual_instances += batch.multimesh.instance_count
	_require(actual_instances == total and biome.get_child_count() == stats.draw_batches, "batches and authored positions agree")
	_require(_count_solids(biome)[0] == 0, "new foliage cannot create gameplay colliders")

	for rec in positions:
		var at: Vector2 = rec.position
		var kind: int = rec.kind
		if at.y < 24.0 or not Map.walkable(at) or absf(float(rec.height) - Map.ground_y(at)) > 0.01:
			issues.append("vegetation out of terrain support or starter boundary: %s" % at)
			break
		# Independent check of manually authored district and prop exclusion circles.
		for excluded: Vector3 in Biomes.LANDMARKS:
			_require(at.distance_to(Vector2(excluded.x, excluded.y)) + 0.0001 >= excluded.z, "plant inside landmark clearance: %s" % at)
		for excluded: Vector3 in biome.activity_exclusions:
			_require(at.distance_to(Vector2(excluded.x, excluded.y)) + 0.0001 >= excluded.z, "plant inside prop clearance: %s" % at)
		for i in range(1, CORRIDOR.size()):
			var closest := Geometry2D.get_closest_point_to_segment(at, CORRIDOR[i-1], CORRIDOR[i])
			_require(at.distance_to(closest) >= (0.90 if kind == 0 else 0.40), "plant blocks east overlook sight corridor: %s" % at)
	var probe := Biomes.new()
	probe.layout_seed = biome.layout_seed
	probe.activity_exclusions.assign(biome.activity_exclusions)
	root.add_child(probe)
	_require(probe.placement_stats() == stats and probe._positions == positions, "same seed/exclusions regenerate exactly the same ordered vegetation")
	probe.queue_free()
	print("NORTH BIOMES ", stats)

func _run() -> void:
	_require(Session.PROTOCOL == 22, "island cosmetics unchanged network protocol")
	_walk_corridor()
	for at: Vector2 in [Vector2(-32,48), Vector2(0,49), Vector2(36,46), Vector2(-8,100),
			Session.DRINK_AT, Session.Balance.TRADE_TANK, Session.Balance.TRADE_REGISTER, Session.Balance.SHOP]:
		_require(Map.walkable(at) and Map.walkable(at+Vector2(0.20,0.20)), "activity and trade anchors remain reachable: %s" % at)
	var game := MainScene.instantiate()
	root.add_child(game)
	var s: Session = game.session
	var world: Node3D = game.trade_island
	s.open(true, "127.0.0.1", PORT, null, false, true)
	_require(s.peer != null and game.trade_active and world.visible, "actual Main entered trade world")
	var biome := _by_script(world, Biomes)
	_require(biome != null, "expanded north foliage is present in actual Main")
	if biome != null:
		_check_north(biome)
	for name in GROUNDS:
		var art := world.find_child(name,true,false) as Node3D
		_require(art != null, "authored new landmark exists: " + name)
		if art == null:
			continue
		var at: Vector2 = GROUNDS[name]
		_require(Vector2(art.global_position.x,art.global_position.z).distance_to(at) <= 0.02 and absf(art.global_position.y - Map.ground_y(at)) <= 0.035, "authored object has correct terrain support: " + name)
		var sizes := _count_solids(art)
		_require(sizes[0] == 0 and sizes[1] > 4, "authored landmark is modeled without a collider: " + name)
	var quarry := world.find_child("OldQuarry", true, false)
	_require(quarry != null, "authored quarry present")
	if quarry != null:
		var shell := quarry.find_child("QuarryStoneMesh", true, false) as MeshInstance3D
		_require(shell != null and shell.mesh != null and _count_solids(quarry)[0] == 0, "quarry is modeled without a collider")
		if shell != null and shell.mesh != null:
			var bounds := shell.global_transform * shell.mesh.get_aabb()
			var center := Vector2(-18.0,46.6)
			var ground := Map.ground_y(center)
			_require(bounds.position.x <= center.x and bounds.end.x >= center.x and bounds.position.z <= center.y and bounds.end.z >= center.y and bounds.position.y < ground + 0.35 and bounds.end.y > ground, "quarry spans authored ridge ground")
	_require(s.survey_mask == 0 and s.courier_done == 0 and s.tokens == 0 and s.ocean_used_km3 == 0 and s.ocean_used_ml == 0, "artwork never creates activity progress, cash or water changes")
	s.close("")
	s.open(true, "127.0.0.1", PORT)
	_require(s.peer != null and not game.trade_active and not world.visible, "Classic circuit hides Island wildlife")
	s.close("")
	game.queue_free()
	if issues.is_empty():
		print("ISLE WILDLIFE LAYOUT PASS")
	else:
		printerr("ISLE WILDLIFE LAYOUT FAIL: ", issues)
	quit(0 if issues.is_empty() else 1)
