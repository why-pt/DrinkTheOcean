extends SceneTree
# Godot 4.4.1 --headless --script res://tests/coast_routes.gd
const Map = preload("res://gameplay/open_map.gd")
const Island = preload("res://gameplay/trade_island.gd")
var failures := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)

func _run() -> void:
	for at in [Vector2.ZERO, Vector2(-14,-2), Vector2(0,10),Vector2(13,3),Vector2(3.92,-6.2),Vector2(2.94,2.95)]:
		check(Map.walkable(at), "expected approach: %s" % str(at))
	for core in Map.HEADLAND_CORES:
		check(not Map.walkable(Vector2(core.x,core.y)), "cannot walk inside rock")
	var swing_start := Vector2(-17.48,-3.95)
	var swing_end := Vector2(-15.84,-3.95)
	check(Map.walkable(swing_start) and Map.walkable(swing_end), "clear endpoints")
	check(Map.walk(swing_start, swing_end).distance_to(swing_end) > 0.1, "long step tunneled")
	var bar := Vector2(0.0,-4.84)
	check(not Map.walkable(bar,-0.245) and Map.walkable(bar,-0.41), "shore limit doesn't follow tide")
	check(Map.walk(bar,bar+Vector2(0,0.12),-0.245).y > bar.y, "rising water trapped player")
	check(Map.walk(bar,bar-Vector2(0,0.12),-0.245).is_equal_approx(bar), "rising water permits moving deeper")
	check(Map.walk_speed(Vector2(0,-4.58),-0.245)<1.0, "no reduction while wading")
	check(not Map.walkable(Vector2(0,-8),-0.41), "deep ocean walkable")

	var island := Island.new()
	root.add_child(island)
	island.set_process(false)
	var boat = island.skiff
	for level: int in [1000, 670, 0]:
		island.update_state(level,1000,0,12000,0)
		for frame in 36:
			island._process(0.016)
			boat._process(0.016)
			var line: MeshInstance3D = boat._rope_segments.back()
			var end: Vector3 = boat.transform * (line.position + line.basis.z * 0.5)
			check(end.distance_to(Vector3(4.43,0.38,-6.44)) < 0.0001, "mooring terminal moved")
			for i in 8:
				var swimmer: Dictionary = island.sea_motion.sample(i)
				if bool(swimmer.visible):
					var pos: Vector3 = swimmer.position
					check(Map.ground_y(Vector2(pos.x,pos.z)) < island.sea.position.y + 0.045,
						animal_message(i,level,pos))
	if not failures.is_empty():
		for problem in failures:
			printerr(problem)
		quit(1)
		return
	print("COAST ROUTES, TIDE, SWIMMERS, MOORING PASS")
	quit()

func animal_message(i: int, level: int, pos: Vector3) -> String:
	return "animal %d above dry ground at %d: %s" % [i,level,pos]
