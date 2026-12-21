extends SceneTree
# Grid survey of connected traversable area at the same high tide as the old island.
# Baseline: run against the preceding game's OpenMap with --baseline.
# Candidate: pass the measured number after --, plus optional X,Z anchor pairs.
const Map = preload("res://gameplay/open_map.gd")
const STEP := 0.50
const START := Vector2.ZERO
const NEIGHBORS := [Vector2i(-1,0), Vector2i(1,0), Vector2i(0,-1), Vector2i(0,1)]
const STARTER_ANCHORS := [Vector2(0,-2), Vector2(-2.5,-1), Vector2(2.5,-1), Vector2(0,2)]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var baseline := "--baseline" in args
	if not baseline and (args.is_empty() or not args[0].is_valid_float() or float(args[0]) <= 0.0):
		printerr("Supply baseline area in square metres first")
		quit(2)
		return
	var edge_min := Vector2i(floori(Map.VIEW_MIN.x / STEP), floori(Map.VIEW_MIN.y / STEP))
	var edge_max := Vector2i(ceili(Map.VIEW_MAX.x / STEP), ceili(Map.VIEW_MAX.y / STEP))
	var size := edge_max - edge_min + Vector2i.ONE
	var visited := PackedByteArray()
	visited.resize(size.x * size.y)
	var origin := Vector2i(roundi(START.x / STEP), roundi(START.y / STEP)) - edge_min
	var queue: Array[Vector2i] = [origin]
	visited[origin.x + origin.y * size.x] = 1
	var index := 0
	var deep_boundary_touched := false
	while index < queue.size():
		var here := queue[index]
		index += 1
		var point := Vector2(here + edge_min) * STEP
		if here.x == 0 or here.y == 0 or here.x == size.x - 1 or here.y == size.y - 1:
			deep_boundary_touched = true
		for move in NEIGHBORS:
			var next: Vector2i = here + move
			if next.x < 0 or next.y < 0 or next.x >= size.x or next.y >= size.y:
				continue
			var idx := next.x + next.y * size.x
			if visited[idx] != 0:
				continue
			var target := Vector2(next + edge_min) * STEP
			if not Map.walkable(target):
				visited[idx] = 2
				continue
			if not Map.walk(point, target).is_equal_approx(target):
				continue
			visited[idx] = 1
			queue.append(next)

	var area := queue.size() * STEP * STEP
	print("ISLAND CONNECTED WALKABLE AREA ", area, " m², grid ", STEP, "m, samples ", queue.size())
	if baseline:
		quit(0)
		return
	var issues := PackedStringArray()
	var ratio := area / float(args[0])
	print("ISLAND AREA RATIO ", ratio)
	if ratio < 10.0:
		issues.append("less than 10× starter-connected area")
	if deep_boundary_touched:
		issues.append("walkable survey reaches map bound; result may be clipped")
	var anchors := STARTER_ANCHORS.duplicate()
	for arg in args.slice(1):
		var parts := arg.split(",")
		if parts.size() != 2 or not parts[0].is_valid_float() or not parts[1].is_valid_float():
			issues.append("invalid anchor " + arg)
			continue
		anchors.append(Vector2(float(parts[0]), float(parts[1])))
	for at: Vector2 in anchors:
		var g := Vector2i(roundi(at.x / STEP), roundi(at.y / STEP)) - edge_min
		if not Map.walkable(at) or g.x < 0 or g.y < 0 or g.x >= size.x or g.y >= size.y or visited[g.x + g.y * size.x] != 1:
			issues.append("not starter-connected: %s" % at)
		else:
			print("CONNECTED ANCHOR ", at, ", foot y ", Map.foot_y(at))
	if issues.is_empty():
		print("ISLAND EXPANSION AREA PASS")
	else:
		printerr("ISLAND EXPANSION AREA FAIL: ", issues)
	quit(0 if issues.is_empty() else 1)
