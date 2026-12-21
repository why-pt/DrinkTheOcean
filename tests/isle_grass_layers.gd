extends SceneTree
# Structural Main integration probe. Actual shader rasterization is a GL check.
const MainScene = preload("res://Main.tscn")
const Session = preload("res://network/session.gd")
const Map = preload("res://gameplay/open_map.gd")
const Terrain = preload("res://gameplay/open_terrain.gd")
const Cover = preload("res://gameplay/isle_grass_cover.gd")
const Grass = preload("res://gameplay/isle_grass_objects.gd")
const PORT := 35523
const BARE := [Vector2(0,-0.5),Vector2(-0.18,48.68),Vector2(-5.71,83.35),
	Vector2(-18.0,46.6),Vector2(53.2,72.1),Vector2(64.0,41.0),Vector2(0,-6.8)]
var errors := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func require(ok: bool, label: String) -> void:
	if not ok:
		errors.append(label)

func _terrain_material(world: Node) -> ShaderMaterial:
	for node in world.get_children():
		if node.get_script() != Terrain:
			continue
		for tile in node.get_children():
			if tile is MeshInstance3D and tile.material_override is ShaderMaterial:
				return tile.material_override
	return null

func _check_cover(image: Image) -> void:
	require(image != null and image.get_width() == 384 and image.get_height() == 400 and image.get_format() == Image.FORMAT_R8, "one portable 384×400 R8 grass mask")
	if image == null:
		return
	for p: Vector2 in BARE:
		var cover: float = Cover.sample(image,p)
		require(cover <= 0.13, "shore, route and prop footprints stay bare at %s (%.3f)" % [p,cover])
	for p: Vector2 in [Vector2(7.5,35),Vector2(5,65),Vector2(-14,69),Vector2(10,83)]:
		require(Cover.sample(image,p) >= 0.65, "interior high-cover patch: %s" % p)
	var max_ground := 0.0
	var high_count := 0
	var partial_count := 0
	var surveyed := 0
	for z in range(8,114,2):
		for x in range(-48,52,2):
			var p := Vector2(x,z)
			if not Map.walkable(p):
				continue
			surveyed += 1
			var cover: float = Cover.sample(image,p)
			max_ground = maxf(max_ground,cover)
			high_count += int(cover >= 0.32)
			partial_count += int(cover > 0.05 and cover < 0.32)
	require(max_ground > 0.50 and high_count > 80 and partial_count > 60 and high_count < surveyed, "shared mask contains dense grass, sparse blend and bare regions")
	print("GRASS COVER SAMPLES high=", high_count, " partial=", partial_count, " total=", surveyed, " max=", max_ground)

func _check_terrain(world: Node, image: Image) -> void:
	var material := _terrain_material(world)
	require(material != null, "actual terrain chunks use ShaderMaterial")
	if material == null:
		return
	# These keys follow the documented terrain consumer API.
	var bound := material.get_shader_parameter("grass_coverage") as Texture2D
	require(bound != null and bound.get_width() == image.get_width() and bound.get_height() == image.get_height(), "the actual terrain material binds the shared detail mask")
	if bound != null and DisplayServer.get_name() != "headless":
		var decoded := bound.get_image()
		if decoded != null and not decoded.is_empty():
			require(decoded.get_data() == image.get_data(), "sampled terrain pixels equal canonical CPU mask")
	require(material.get_shader_parameter("grass_enabled") == 1.0, "actual wet-bank terrain enables the grass layer")
	require(material.get_shader_parameter("grass_min") == Cover.MIN and material.get_shader_parameter("grass_max") == Cover.MAX, "terrain pixel bounds match grass-object coordinates")

func _check_blades(world: Node, image: Image) -> void:
	var foliage := world.find_child("IsleGrassObjects", true, false) as Node3D
	require(foliage != null, "actual Main instantiates independent 3D blades")
	if foliage == null:
		return
	var actual := 0
	for child in foliage.get_children():
		if child is MultiMeshInstance3D and child.multimesh != null:
			actual += child.multimesh.instance_count
		require(not child is CollisionObject3D and not child is CollisionShape3D, "blades have no gameplay collider")
	require(actual == int(foliage.get_meta("instance_count", -1)) and actual > 400, "dense object layer matches reported multimesh count")
	var batches := foliage.get_child_count()
	require(batches == int(foliage.get_meta("batch_count", -1)) and batches > 1 and batches <= 320, "3D layer bounded/spatially batched")
	var positions: PackedVector3Array = foliage.get_meta("placement_roots", PackedVector3Array())
	require(positions.size() == actual, "all emitted blade roots accounted for")
	var dense := 0
	var min_cover := 1.0
	for p: Vector3 in positions:
		var at := Vector2(p.x,p.z)
		var sampled: float = Cover.sample(image,at)
		min_cover = minf(min_cover,sampled)
		dense += int(sampled >= 0.60)
		if sampled + 0.00001 < Grass.MIN_COVER or not Map.walkable(at) or absf(p.y - (Map.ground_y(at)-0.005)) > 0.020:
			errors.append("blade root disagrees with terrain or shared density %s %.3f" % [p,sampled])
			break
	require(dense > actual * 0.50, "majority of 3D grass lands in genuinely dense texture coverage")
	var replay := Node3D.new()
	root.add_child(replay)
	var replicated := Grass.populate(replay,image,func(at: Vector2): return Map.ground_y(at))
	require(replicated.get_meta("placement_roots") == positions and int(replicated.get_meta("batch_count")) == batches, "deterministic full placement order and batch count")
	replay.queue_free()
	print("GRASS BLADE LAYER ", actual, " in ", batches, " batches; dense ", dense, ", minimum coverage ", min_cover)

func _run() -> void:
	var image: Image = Cover.build()
	_check_cover(image)
	var game := MainScene.instantiate()
	root.add_child(game)
	var s: Session = game.session
	var world: Node3D = game.trade_island
	s.open(true, "127.0.0.1", PORT, null, false, true)
	require(s.peer != null and game.trade_active and world.visible, "actual Main entered trade world")
	_check_terrain(world, image)
	_check_blades(world, image)
	for at: Vector2 in [Vector2(-32,48), Vector2(0,49), Vector2(36,46), Vector2(-8,100),
			Session.DRINK_AT, Session.Balance.TRADE_TANK, Session.Balance.TRADE_REGISTER, Session.Balance.SHOP]:
		require(Map.walkable(at) and Map.walkable(at+Vector2(0.20,0.20)), "activity and trade unchanged: %s" % at)
	require(Session.PROTOCOL == 22 and s.survey_mask == 0 and s.courier_done == 0 and s.tokens == 0 and s.ocean_used_km3 == 0 and s.ocean_used_ml == 0, "grass creates no authoritative progression/water changes")
	s.close("")
	s.open(true, "127.0.0.1", PORT)
	require(s.peer != null and not game.trade_active and not world.visible, "Classic circuit hides Island grass")
	s.close("")
	game.queue_free()
	if errors.is_empty():
		print("ISLE GRASS LAYERS PASS")
	else:
		printerr("ISLE GRASS LAYERS FAIL: ", errors)
	quit(0 if errors.is_empty() else 1)
