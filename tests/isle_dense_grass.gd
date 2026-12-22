extends SceneTree
# Structural exact-runtime fixture. GPU cost and rendered appearance are separate.
const MainScene = preload("res://Main.tscn")
const Session = preload("res://network/session.gd")
const Map = preload("res://gameplay/open_map.gd")
const Cover = preload("res://gameplay/isle_grass_cover.gd")
const Layout = preload("res://gameplay/isle_dense_grass_layout.gd")
const Stream = preload("res://gameplay/isle_dense_grass.gd")
const Lots = preload("res://economy/isle_build_lots.gd")
const PORT := 35524
const BASE_COUNT := 5129
const EXTRA_COUNT := 507771
const PATCH := Vector2(5,65)
const PATCH2 := Vector2(10,83)
var errors := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func require(ok: bool, label: String) -> void:
	if not ok:
		errors.append(label)

func _no_colliders(node: Node) -> bool:
	if node is CollisionObject3D or node is CollisionShape3D or node is NavigationRegion3D:
		return false
	for child in node.get_children():
		if not _no_colliders(child):
			return false
	return true

func _active_instances(node: Node) -> int:
	var count := 0
	if node is MultiMeshInstance3D and node.multimesh != null:
		var mesh: MultiMesh = node.multimesh
		count = mesh.visible_instance_count if mesh.visible_instance_count >= 0 else mesh.instance_count
	for child in node.get_children():
		count += _active_instances(child)
	return count

func _run() -> void:
	var game := MainScene.instantiate()
	root.add_child(game)
	var s: Session = game.session
	var world: Node3D = game.trade_island
	s.open(true, "127.0.0.1", PORT, null, false, true)
	require(s.peer != null and game.trade_active and world.visible, "actual Main entered trade world")
	var base := world.find_child("IsleGrassObjects", true, false)
	var broad_count := _active_instances(base) if base != null else 0
	require(broad_count >= 4500 and broad_count <= BASE_COUNT, "broad-view grass retained outside new development and lodging reserves")
	if base != null:
		for point: Vector3 in base.get_meta("placement_roots", PackedVector3Array()):
			require(not Lots.in_reserved_footprint(Vector2(point.x, point.z)), "broad grass kept outside designated building pads")
	await _check_dense(world)
	for at: Vector2 in [Vector2(-32,48), Vector2(0,49), Vector2(36,46), Vector2(-8,100),
			Session.DRINK_AT, Session.Balance.TRADE_TANK, Session.Balance.TRADE_REGISTER, Session.Balance.SHOP]:
		require(Map.walkable(at) and Map.walkable(at+Vector2(0.20,0.20)), "activity and trade unchanged: %s" % at)
	require(Session.PROTOCOL == 24 and s.survey_mask == 0 and s.courier_done == 0 and s.tokens == 0 and s.ocean_used_km3 == 0 and s.ocean_used_ml == 0, "grass creates no authoritative progression/water changes")
	s.close("")
	s.open(true, "127.0.0.1", PORT)
	require(s.peer != null and not game.trade_active and not world.visible, "Classic circuit hides island")
	s.close("")
	game.queue_free()
	if errors.is_empty():
		print("ISLE DENSE GRASS PASS")
	else:
		printerr("ISLE DENSE GRASS FAIL: ", errors)
	quit(0 if errors.is_empty() else 1)

func _check_dense(world: Node3D) -> void:
	var coverage := Cover.build()
	var plan := Layout.plan(coverage)
	var total := 0
	for quota in plan.values():
		total += int(quota)
	require(total == EXTRA_COUNT and total + BASE_COUNT == 512900 and plan.size() > 150, "exact 100× plan, not actual loaded objects")
	var stream := world.find_child("IsleDenseGrass", true, false) as Node3D
	require(stream != null and stream.get_script() == Stream, "actual Main instantiates the stream")
	if stream == null:
		return
	require(int(stream.get_meta("planned_count", -1)) == total and stream.is_processing(), "actual scene uses exact plan and has automatic update enabled")
	stream.set_process(false)
	var aerial := Vector3(PATCH.x, Map.ground_y(PATCH) + 35.0, PATCH.y)
	stream.update_for_camera(aerial)
	await process_frame
	require(_active_instances(stream) == 0 and int(stream.get_meta("pending_tiles")) == 0, "aerial camera has no streamed or pending close-up tufts")
	for patch: Vector2 in [PATCH, PATCH2]:
		var eye := Vector3(patch.x, Map.ground_y(patch) + 1.65, patch.y)
		stream.update_for_camera(eye, 0)
		require(int(stream.get_meta("active_tiles")) == 0 and int(stream.get_meta("pending_tiles")) > 2, "replan without build schedules several tiles")
		for _frame in range(32):
			var before := int(stream.get_meta("active_tiles"))
			var pending := int(stream.get_meta("pending_tiles"))
			stream.update_for_camera(eye)
			var after := int(stream.get_meta("active_tiles"))
			require(after - before == mini(pending, 1), "only one queued tile may build per default update")
			require(after <= Stream.MAX_ACTIVE_TILES and int(stream.get_meta("active_count")) <= Stream.MAX_ACTIVE_TUFTS, "camera budget bounds every incremental update")
		var active := int(stream.get_meta("active_count"))
		require(active > 5000 and active == _active_instances(stream) and int(stream.get_meta("pending_tiles")) == 0, "near view loads thousands in actual MultiMeshes; stream drains")
		require(_no_colliders(stream), "dense tufts create no navigation or collisions")
		print("DENSE VIEW ", patch, ": ", active, " tufts / ", stream.get_meta("active_tiles"), " tiles; peak raw build ", stream.get_meta("peak_build_usec"), " us")
		stream.update_for_camera(aerial)
		await process_frame
		require(_active_instances(stream) == 0 and int(stream.get_meta("active_count")) == 0 and int(stream.get_meta("pending_tiles")) == 0, "return to aerial cleans all nearby batches")
	var sampled := 0
	for key: Vector2i in [Vector2i(1,5), Vector2i(0,10), Vector2i(-3,11), Vector2i(1,13)]:
		var quota := int(plan.get(key, 0))
		var roots := Layout.roots(coverage, key, quota)
		require(quota > 100 and roots.size() == quota and roots == Layout.roots(coverage, key, quota), "tile quota, deterministic roots and order: %s" % key)
		sampled += roots.size()
		for p: Vector3 in roots:
			var at := Vector2(p.x,p.z)
			if Vector2i((at / Layout.TILE_SIZE).floor()) != key or Cover.sample(coverage,at) < Layout.MIN_COVERAGE - 0.0001 or not Map.walkable(at) or absf(p.y - Map.ground_y(at)) > 0.01:
				require(false, "sample disagrees with terrain or shared mask in %s at %s" % [key,p])
				break
	print("DENSE PLAN ", plan.size(), " tiles / ", total, " extra; ", sampled, " sampled roots")
