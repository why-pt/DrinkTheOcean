extends SceneTree
# Main integration only: no graphics output needed, with imported 12K cache.
const MainScene = preload("res://Main.tscn")
const Session = preload("res://network/session.gd")
const Rules = preload("res://economy/trade_rules.gd")
const PORT := 35521
var issues := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func _require(ok: bool, label: String) -> void:
	if not ok:
		issues.append(label)

func _meshes(start: Node) -> Array:
	var result := []
	var pending: Array[Node] = [start]
	while not pending.is_empty():
		var entry: Node = pending.pop_back()
		if entry is CollisionObject3D or entry is CollisionShape3D or entry is CollisionPolygon3D:
			issues.append("decorative level added collision: " + String(entry.get_path()))
		if entry is MeshInstance3D and entry.mesh != null:
			result.append([entry.mesh.get_class(), entry.mesh.get_aabb(), entry.transform])
		pending.append_array(entry.get_children())
	return result

func _note_distinct(seen: Array, entry: Node, title: String) -> void:
	if not is_instance_valid(entry):
		issues.append(title + " visual node missing")
		return
	var actual := _meshes(entry)
	_require(not actual.is_empty(), title + " is not built from visible geometry")
	_require(not seen.has(actual), title + " reuses an earlier full geometry signature")
	seen.append(actual)

func _has_label(base: Node, wanted: String) -> bool:
	if not is_instance_valid(base):
		return false
	for label in base.find_children("*", "Label3D", true, false):
		if label.text == wanted:
			return true
	return false

func _tool_node(vessel: Node3D, tier: int) -> Node3D:
	match tier:
		0: return vessel.coconut
		1: return vessel.bucket
		2: return vessel.jerrycan
		3: return vessel.field_tank
	return vessel._advanced_tools.get(tier)

func _tool_fill(vessel: Node3D, tier: int) -> Node3D:
	match tier:
		0: return vessel.coconut_water
		1: return vessel.bucket_water
		2: return vessel.jerrycan_fill
		3: return vessel.field_tank_fill
	return vessel._advanced_fills.get(tier)

func _run() -> void:
	var game := MainScene.instantiate()
	root.add_child(game)
	var s: Session = game.session
	var world: Node3D = game.trade_island
	var vessel: Node3D = game.trade_vessel
	s.open(true, "127.0.0.1", PORT, null, false, true)
	_require(s.peer != null and game.trade_active and world.visible, "actual Main entered trade")
	s.set_physics_process(false)
	var before := [s.ocean_used_km3, s.ocean_used_ml, s.tokens, s.register_tokens, s.served_count]
	var shops := []
	var tools := []
	for level in 10:
		s.market.stall = level
		s.trade_tool_tiers[0] = level
		s.buckets[0] = level > 0
		s.cargo[0] = 0
		s._send_world()
		var checkout: Node3D = world.checkout_dressing
		var art: Node3D = checkout._stage_art
		_require(checkout._stage_level == level and is_instance_valid(art) and art.visible, "checkout active tier %d" % (level+1))
		_note_distinct(shops, art, "checkout Lv%d" % (level+1))
		var model := _tool_node(vessel, level)
		_require(is_instance_valid(model) and model.visible, "visible vessel model Lv%d" % (level+1))
		_note_distinct(tools, model, "vessel Lv%d" % (level+1))
		var lid := _tool_fill(vessel, level)
		_require(is_instance_valid(lid) and not lid.visible, "empty vessel hides fill Lv%d" % (level+1))
		s.cargo[0] = maxi(1, s.trade_carry_capacity(0) >> 1)
		s._send_world()
		_require(is_instance_valid(lid) and lid.visible, "half-full vessel shows fill Lv%d" % (level+1))
		for other in 10:
			if other != level:
				var previous := _tool_node(vessel, other)
				_require(not is_instance_valid(previous) or not previous.visible, "only selected tier shows in hands (%d vs %d)" % [level+1,other+1])
	_require([s.ocean_used_km3, s.ocean_used_ml, s.tokens, s.register_tokens, s.served_count] == before, "visual updates never affect ledger")
	_test_remaining(s, world)
	s.close("")
	s.open(true, "127.0.0.1", PORT)
	_require(s.peer != null and not game.trade_active and not world.visible, "Classic does not display market visuals")
	s.close("")
	game.queue_free()
	if issues.is_empty():
		print("TEN LEVEL VISUALS PASS")
	else:
		printerr("TEN LEVEL VISUALS FAIL: ", issues)
	quit(0 if issues.is_empty() else 1)

func _test_remaining(s: Session, world: Node3D) -> void:
	s.market.route = 0
	s.market.built = 4
	s.market.pressure = 67
	s.market_pipe_ready_ml = 0
	var pipe: Node3D = world.pipeline
	var promo: Node3D = world.market_promo
	var checkout: Node3D = world.checkout_dressing
	_require(not is_instance_valid(promo._art), "advertising disabled has no decorative marker")
	_require(not is_instance_valid(checkout._register_art), "original Lv1 till art stays the base register")
	for level in range(1,11):
		s.market.filter = level
		s.tank_level = level - 1
		s.register_level = level - 1
		s.market.ad = level
		s.tank_units = s.tank_capacity() >> 1
		s._send_world()
		var tank: Node3D = world.tank_dressing
		_require(tank.last_units == s.tank_units and tank.last_capacity == s.tank_capacity() and tank.indicator.visible, "tank exact tier capacity and gauge Lv%d" % level)
		_require(pipe._filter_tier == level and is_instance_valid(pipe._filter_art) and pipe._pressure == 67 and not pipe.is_flow_animating(), "filter tier reflects actual pressure with idle ready buffer Lv%d" % level)
		var plate := pipe._filter_art.get_node_or_null("PlateMount/PrintedFilterPlate") as MeshInstance3D
		var plate_mat := plate.material_override as StandardMaterial3D if plate else null
		var cell := level - 1
		var expected_uv := Vector3((float(cell % 5) * 256.0 + 0.5) / 1280.0, (floorf(float(cell) / 5.0) * 128.0 + 0.5) / 256.0, 0)
		_require(plate != null and plate.mesh is QuadMesh and plate_mat != null and plate_mat.albedo_texture == preload("res://gameplay/filter_badges.png") and plate_mat.uv1_offset.is_equal_approx(expected_uv), "filter geometry and numbered printed plaque Lv%d" % level)
		_require(tank.displayed_level == level - 1 and tank.level_badge.text == "%02d" % level and _meshes(tank).size() > 0, "tank level badge and art Lv%d" % level)
		_require(promo._level == level and is_instance_valid(promo._art) and promo._art.name == "AdvertisingLevel%02d" % level and _has_label(promo._art, "РЕКЛАМА · %d" % level) and _meshes(promo._art).size() > 0, "advertising level marker Lv%d" % level)
		_require(checkout._register_level == level - 1, "register level state Lv%d" % level)
		if level > 1:
			_require(is_instance_valid(checkout._register_art) and checkout._register_art.name == "RegisterTier%02d" % level and _has_label(checkout._register_art, "КАССА • %02d" % level) and _meshes(checkout._register_art).size() > 0, "physical register tier and badge Lv%d" % level)
