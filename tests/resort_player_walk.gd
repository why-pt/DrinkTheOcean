extends SceneTree
# Regression against the actual step/slide used by Network.Session for trade.
const Island = preload("res://gameplay/open_map.gd")
const Solids = preload("res://gameplay/resort_obstacles.gd")
const Cabins = preload("res://gameplay/isle_tourism_cabins.gd")
const Housing = preload("res://gameplay/isle_housing_layout.gd")
const Sites = preload("res://economy/isle_attractions.gd")
const Food = preload("res://economy/isle_spicy_food.gd")
var failures := 0
var checks := 0

func check(result: bool, label: String) -> void:
	checks += 1
	if not result:
		failures += 1
		printerr("FAIL: ", label)

func _test_move(solids: Array, from: Vector2, to: Vector2, stops: bool, label: String, foot := 0.0) -> void:
	var walked := Island.walk(from, to, Island.TIDE_FULL, solids, foot)
	if stops:
		check(walked.distance_to(to) >= .15, label)
	else:
		check(walked.distance_to(to) < .003, label)

func _initialize() -> void:
	for level in 11:
		var solids := Solids.obstacles({"cabins":level}, {"statue":level, "tower":level, "fountain":level}, level)
		for i in Cabins.SITES.size():
			var center: Vector2 = Cabins.SITES[i]
			var yaw := float(Cabins.YAW[i])
			_test_move(solids, center + Vector2(1.43,0).rotated(-yaw), center, level >= 2 + i * 2, "cabin %d rank %d" % [i,level])
		_test_move(solids, Sites.FOUNTAIN_AT + Vector2(0,-1.7), Sites.FOUNTAIN_AT, level > 0, "walk into fountain")
		_test_move(solids, Sites.STATUE_AT + Vector2(0,-1.22), Sites.STATUE_AT, level > 0, "walk into statue")
		var tower_foot := Sites.TOWER_AT + Vector2(1.025,1.025)
		_test_move(solids, tower_foot + Vector2(0,.84), tower_foot, level > 0, "walk into tower foot")
		_test_move(solids, Food.STALL_AT + Vector2(0,1.41).rotated(.75), Food.STALL_AT, level > 0, "walk into counter")
		_test_move(solids, Solids.DUNES + Vector2(0,1.3).rotated(2.40), Solids.DUNES + Vector2(0,.52).rotated(2.40), true, "net shed bench")
		_test_move(solids, Solids.QUARRY + Vector2(-1.64,-1.05), Solids.QUARRY + Vector2(-1.64,-.06), true, "quarry bench")
		_test_move(solids, Solids.QUARRY + Vector2(-1.64,-1.05), Solids.QUARRY + Vector2(-1.64,-.06), false, "clear low quarry bench when jumping", .67)
		_test_move(solids, Solids.LIGHTHOUSE + Vector2(2.2,0), Solids.LIGHTHOUSE, true, "lighthouse pedestal")
		_test_move(solids, Solids.LIGHTHOUSE + Vector2(1.18,0), Solids.LIGHTHOUSE, true, "lighthouse shaft above pedestal", .86)
		_test_move(solids, Vector2(10.43,2.50), Vector2(10.48,3.54), false, "paved resort approach still walkable")
		_test_move(solids, Housing.STREET[4], Housing.STREET[5], false, "cabins path")
	print("RESORT_PLAYER_WALK checks=%d failures=%d" % [checks,failures])
	quit(1 if failures else 0)
