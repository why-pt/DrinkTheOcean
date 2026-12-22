extends SceneTree
# Integration smoke through the actual Main scene. This tests deterministic
# branch selection and anchors, not lighting/visibility through the GPU.
const MainScene = preload("res://Main.tscn")
const Session = preload("res://network/session.gd")
const Walk = preload("res://gameplay/buyer_walk_route.gd")
const Map = preload("res://gameplay/open_map.gd")
const Balance = Session.Balance
const Growth = preload("res://economy/market_growth.gd")
const PORT := 35518
const EXPECTED_STAGE_NAMES := [&"PalmShelter", &"BoardwalkStall", &"HarborShop"]
var issues := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func _require(ok: bool, label: String) -> void:
	if not ok:
		issues.append(label)

func _physical_descendants(base: Node) -> PackedStringArray:
	var artifacts := PackedStringArray()
	var pending: Array[Node] = [base]
	while not pending.is_empty():
		var entry: Node = pending.pop_back()
		if entry is CollisionObject3D or entry is CollisionShape3D or entry is CollisionPolygon3D:
			artifacts.append(String(entry.get_path()))
		pending.append_array(entry.get_children())
	return artifacts

func _walk_signature() -> Array:
	return [Walk.entrance(0), Walk.entrance(1), Walk.entrance(0, true), Walk.entrance(1, true), Walk.departure()]

func _verify_routes() -> void:
	var expected := [
		PackedVector2Array([Vector2(10.24,3.38),Vector2(7.85,4.47),Vector2(6.6,3.9),Vector2(5.56,2.45),Vector2(5.70,0.26),Vector2(5.57,-1.04)]),
		PackedVector2Array([Vector2(1.92,5.85),Vector2(2.30,4.1),Vector2(3.43,4.47),Vector2(5.04,4.46),Vector2(5.61,2.61),Vector2(5.70,0.26),Vector2(5.57,-1.04)]),
		PackedVector2Array([Vector2(5.62,1.83),Vector2(5.73,0.22),Vector2(5.57,-1.04)]),
		PackedVector2Array([Vector2(5.86,1.83),Vector2(5.73,0.22),Vector2(5.57,-1.04)]),
		PackedVector2Array([Vector2(4.01,0.21),Vector2(3.41,1.03),Vector2(2.27,1.55),Vector2(1.48,2.70),Vector2(2.30,4.10),Vector2(1.92,5.85),Vector2(0.65,7.60)])
	]
	var actual := _walk_signature()
	for j in expected.size():
		if actual[j].size() != expected[j].size():
			_require(false, "buyer route %d changed waypoint count" % j)
			continue
		for i in expected[j].size():
			_require(Vector2(actual[j][i]).is_equal_approx(expected[j][i]), "buyer route %d mark %d moved" % [j,i])

func _ledger(s: Session) -> Array:
	return [s.ocean_used_km3, s.ocean_used_ml, s.tank_units, s.cargo.duplicate(), s.served_count, s.tokens, s.register_tokens]

func _run() -> void:
	_require(Session.PROTOCOL == 24, "market art supports current ENet protocol 24")
	_require(Session.DRINK_AT == Vector2(0,-2) and Balance.TRADE_TANK == Vector2(-2.5,-1) and Balance.TRADE_REGISTER == Vector2(2.5,-1) and Balance.SHOP == Vector2(0,2), "authoritative interaction anchors preserved")
	for at: Vector2 in [Session.DRINK_AT, Balance.TRADE_TANK, Balance.TRADE_REGISTER, Balance.SHOP]:
		_require(Map.walkable(at) and Map.walkable(at + Vector2(0.2,0.2)), "interaction remains reachable %s" % at)
	_verify_routes()
	var game := MainScene.instantiate()
	root.add_child(game)
	var s: Session = game.session
	var world: Node3D = game.trade_island
	s.open(true, "127.0.0.1", PORT, null, false, true)
	_require(s.peer != null and game.trade_active and world.visible, "actual Main entered trade world")
	s.set_physics_process(false)
	var before := _ledger(s)
	var queue_origin := Vector3(4.21, 0.0, -0.82)
	_require(Vector3(world.queue_anchor).is_equal_approx(queue_origin), "queue anchor preserved")
	for stage in 3:
		s.market.stall = stage
		s._send_world()
		var checkout: Node3D = world.checkout_dressing
		var art: Node3D = checkout._stage_art
		_require(is_instance_valid(art) and art.name == EXPECTED_STAGE_NAMES[stage] and art.get_child_count() > 0, "Main displays correct art root for stall stage %d" % stage)
		_require(Vector3(world.queue_anchor).is_equal_approx(queue_origin) and _ledger(s) == before, "stage %d leaves queue and economy untouched" % stage)
		if is_instance_valid(art):
			var first_id := art.get_instance_id()
			s._send_world()
			_require(checkout._stage_art.get_instance_id() == first_id, "steady snapshot does not recreate art for stage %d" % stage)
		_require(_physical_descendants(checkout).is_empty(), "stage %d added a checkout collider" % stage)
		s.positions[1] = Balance.TRADE_REGISTER
		s._send_world()
		_require(game._near(s.positions[1], Balance.TRADE_REGISTER), "player-side sale reach intact")
	_require(_physical_descendants(world.pipeline).is_empty(), "piping is decorative and has no collider")
	_require(_physical_descendants(world.market_courtyard).is_empty(), "courtyard decor has no collider")
	_verify_tank(s, world)
	_verify_flow(s, world)
	s.close("")
	s.open(true, "127.0.0.1", PORT)
	_require(s.peer != null and not game.trade_active and not world.visible, "actual Main still enters Classic and keeps market hidden")
	s.close("")
	game.queue_free()
	if issues.is_empty():
		print("MARKET SALES DRESSING PASS")
	else:
		printerr("MARKET SALES DRESSING FAIL: ", issues)
	quit(0 if issues.is_empty() else 1)

func _verify_tank(s: Session, world: Node3D) -> void:
	var gauge: Node3D = world.tank_dressing
	var indicator: MeshInstance3D = gauge.indicator
	_require(not indicator.visible and gauge.level_label.text == "0 л" and gauge.empty_status.text == "ПУСТО", "dry tank shows empty gauge")
	var bottom := indicator.position.y
	s.tank_units = 1
	s._send_world()
	_require(indicator.visible and indicator.position.y > bottom and gauge.level_label.text == "0,001 л", "tank gauge shows exact 1 mL")
	s.tank_units = 2500
	s._send_world()
	var partial := indicator.position.y
	_require(partial > bottom and gauge.level_label.text == "2,5 л" and gauge.empty_status.text == "", "partial tank reports measured liters")
	s.tank_units = s.tank_capacity()
	s._send_world()
	_require(indicator.position.y > partial and gauge.level_label.text == "12 л" and gauge.empty_status.text == "ПОЛНЫЙ", "full tank reports actual capacity")
	s.tank_units = 0
	s._send_world()
	_require(not indicator.visible and gauge.level_label.text == "0 л", "tank returns to empty when authoritative fill clears")

func _verify_flow(s: Session, world: Node3D) -> void:
	s.market.route = 0
	s.market.built = 3
	s.market.filter = 0
	s.market.pressure = 88
	s._send_world()
	var pipe: Node3D = world.pipeline
	_require(pipe._built == 3 and pipe._pressure == 88 and not is_instance_valid(pipe._filter_art), "incomplete route presentation follows host state")
	s.market.built = 4
	s.market.filter = 1
	s.market.pressure = 64
	s._send_world()
	_require(pipe._built == 4 and pipe._pressure == 64 and is_instance_valid(pipe._filter_art), "installed filter and pressure reflect final host state")
	var ledger := _ledger(s)
	s._send_world()
	_require(_ledger(s) == ledger and s.market_pipe_ready_ml == 0 and not pipe.is_flow_animating(), "zero flow has no pulse and appearance cannot fill a dry tank")
	s.market.built = 3
	s.tank_units = 500
	s._market_head_wait = 2000.0
	s._send_world()
	s._tick_market(0.25)
	s._send_world()
	_require(s.market_pipe_ready_ml == 0 and not pipe.is_flow_animating(), "unfinished line never shows flow with water present")
	s.market.built = 4
	s._send_world()
	_require(not pipe.is_flow_animating(), "building the last section alone does not animate flow")
	s._tick_market(0.25)
	s._send_world()
	_require(s.market_pipe_ready_ml > 0 and s.market_pipe_ready_ml <= s.tank_units and pipe.is_flow_animating(), "observable host-ready water increase animates pipe")
	pipe._process(0.20)
	s._send_world()
	pipe._process(0.20)
	_require(not pipe.is_flow_animating(), "repeated identical snapshots cannot restart elapsed pulse")
	s.market_pipe_ready_ml = 0
	s._send_world()
	_require(not pipe.is_flow_animating(), "a ready-water decrease alone is not flow")

	s.market_pipe_ready_ml = 1
	s._send_world()
	_require(pipe.is_flow_animating(), "a real 1 mL ready-buffer rise animates completed line")
	pipe._process(0.40)
	s.market_pipe_ready_ml = 500
	s._send_world()
	pipe._process(0.40)
	var order: int = s.served_count
	s._market_head_wait = 0.0
	s._tick_market(0.25)
	s._send_world()
	_require(s.served_count == order + 1 and s.market_pipe_ready_ml == 0 and s.market.pressure < 64 and not pipe.is_flow_animating(), "automatic sale decreases ready-water and pressure but must not synthesize a flow pulse")
	pipe._process(0.40)
	s._send_world()
	_require(not pipe.is_flow_animating(), "completed automatic sale does not pulse again on steady state")
