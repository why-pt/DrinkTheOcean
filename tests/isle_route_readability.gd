extends SceneTree
# Structural clearance and movement, not an assertion about screen readability.
# With --scene, also instantiate the actual trade scene and inspect new dressing.
const Map = preload("res://gameplay/open_map.gd")
const Session = preload("res://network/session.gd")
const Balance = Session.Balance
const BOARD := Vector2(-1.65, 2.55)
const CORRIDOR_HALF_WIDTH := 0.20
const SITES := [Vector2(-32,48), Vector2(0,49), Vector2(36,46), Vector2(-8,100)]
const NAMES := ["west ridge", "basin", "east cove", "north head"]
const OVERLOOK := [Vector2(36,46), Vector2(36.88,46.47), Vector2(38.52,45.59), Vector2(41.55,45.77),
	Vector2(44.2,46.83), Vector2(46.1,48.10), Vector2(47.20,49.24)]
const MAIN := [Vector2.ZERO, Vector2(-1,5), Vector2(-2,10.8), Vector2(-8,14), Vector2(-8.6,19), Vector2(-8,25), Vector2(-7,34)]
const PORT := 35517
var issues := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func _require(ok: bool, label: String) -> void:
	if not ok:
		issues.append(label)

func _test_path(route: Array, surface_y: float, label: String) -> void:
	var longest_dh := 0.0
	for i in range(1, route.size()):
		var first: Vector2 = route[i - 1]
		var last: Vector2 = route[i]
		var steps := maxi(1, ceili(first.distance_to(last) / 0.10))
		var perpendicular := (last - first).normalized().orthogonal()
		for j in range(steps + 1):
			var p := first.lerp(last, float(j) / steps)
			for offset in [-CORRIDOR_HALF_WIDTH, 0.0, CORRIDOR_HALF_WIDTH]:
				if not Map.walkable(p + perpendicular * offset, surface_y):
					issues.append("%s blocked %.2f m from trail center at %s" % [label, offset, p])
					return
			if j > 0:
				var previous := first.lerp(last, float(j - 1) / steps)
				if not Map.walk(previous, p, surface_y).is_equal_approx(p):
					issues.append("%s authority rejected point %s" % [label, p])
					return
				longest_dh = maxf(longest_dh, absf(Map.foot_y(p) - Map.foot_y(previous)))
	_require(longest_dh <= 0.18, "%s contains an abrupt support-height step (%.3f m/0.1 m)" % [label, longest_dh])
	print("ROUTE CLEAR %s, tide %.3f, max step %.3f m / 0.1 m" % [label, surface_y, longest_dh])

func _check_scene() -> void:
	var script: GDScript = load("res://gameplay/trade_island.gd")
	if script == null or not script.can_instantiate():
		issues.append("cannot instantiate imported trade scene")
		return
	var world: Node3D = script.new()
	root.add_child(world)
	var decorations := world.find_child("IsleRouteFinish", true, false)
	_require(decorations != null, "integrated route dressing root is present")
	if decorations != null:
		var marks := ["NorthNeckJunction", "BasinJunction", "WestSurveyApproach", "BasinCampApproach", "EastSurveyApproach", "NorthSurveyApproach", "FarBayWreckOverlook"]
		for mark in marks:
			var ribbon := decorations.find_child(mark, true, false) as MeshInstance3D
			_require(ribbon != null and ribbon.mesh != null, "route mesh is present: " + mark)
			if ribbon == null or ribbon.mesh == null:
				continue
			var max_support_gap := 0.0
			for i in ribbon.mesh.get_surface_count():
				for vertex: Vector3 in ribbon.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
					var absolute := ribbon.to_global(vertex)
					max_support_gap = maxf(max_support_gap, absf(absolute.y - Map.ground_y(Vector2(absolute.x, absolute.z))))
			_require(max_support_gap <= 0.08, "%s ribbon touches terrain (max gap %.3fm)" % [mark, max_support_gap])
			print("TRAIL SUPPORT %s %.3fm" % [mark, max_support_gap])
	var pending: Array[Node] = [world]
	var physical := PackedStringArray()
	while not pending.is_empty():
		var entry: Node = pending.pop_back()
		if entry is CollisionObject3D or entry is CollisionShape3D or entry is CollisionPolygon3D:
			physical.append(String(entry.get_path()))
		pending.append_array(entry.get_children())
	_require(physical.is_empty(), "scenery added physical blockers: %s" % physical)
	world.queue_free()

func _run() -> void:
	for surface in [Map.TIDE_FULL, Map.TIDE_FULL - 0.165]:
		_test_path([BOARD, Vector2.ZERO, Session.DRINK_AT, Balance.TRADE_TANK, Balance.TRADE_REGISTER, Balance.SHOP], surface, "starter board/water/tank/cash/workshop")
		for i in SITES.size():
			var route := MAIN.duplicate()
			route.append(SITES[i])
			_test_path(route, surface, NAMES[i])
	_test_path(OVERLOOK, Map.TIDE_FULL + 0.12, "east survey to wreck overlook at worst high tide")
	_require(Map.walkable(OVERLOOK.back()), "overlook stops at walkable land")
	_require(not Map.walkable(Map.VIEW_MIN) and not Map.walkable(Map.VIEW_MAX), "deep ocean remains off limits")
	var classic := Session.new()
	root.add_child(classic)
	classic.open(true, "127.0.0.1", PORT)
	_require(classic.peer != null and not classic.trade_mode, "classic session stays available")
	if classic.peer:
		classic.positions[1] = Vector2(4.99, 2.99)
		classic.directions[1] = Vector2.ONE.normalized()
		classic._physics_process(1.0)
		_require(classic.positions[1] == Vector2(5, 3), "classic position remains clamped to original rectangle")
		classic.close("")
	if "--scene" in OS.get_cmdline_user_args():
		_check_scene()
	if issues.is_empty():
		print("ISLE ROUTE READABILITY STRUCTURAL PASS")
	else:
		printerr("ISLE ROUTE READABILITY FAIL: ", issues)
	quit(0 if issues.is_empty() else 1)
