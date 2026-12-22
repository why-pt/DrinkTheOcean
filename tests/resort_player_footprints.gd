extends SceneTree
# godot --headless --path . --script res://tests/resort_player_footprints.gd
const Solids = preload("res://gameplay/resort_obstacles.gd")
const Buildings = preload("res://gameplay/isle_tourism_cabins.gd")
const Housing = preload("res://gameplay/isle_housing_layout.gd")
const Monuments = preload("res://economy/isle_attractions.gd")
const Pepper = preload("res://economy/isle_spicy_food.gd")
const IslandMap = preload("res://gameplay/open_map.gd")
const DuneArt = preload("res://gameplay/isle_dune_outpost.gd")
const QuarryArt = preload("res://gameplay/isle_old_quarry.gd")
var checked := 0
var failures := 0

func _expect(condition: bool, what: String) -> void:
	checked += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", what)

# Geometry oracle deliberately independent of the authoritative swept-circle
# solver. This test catches stale rank gates/placement, not solver behaviour.
func _occupies(solids: Array, at: Vector2, height: float, radius := 0.0) -> bool:
	for s: Dictionary in solids:
		if height < float(s.get("bottom", 0.0)) or height > float(s.get("top", INF)):
			continue
		var p := at - Vector2(s.center)
		if s.has("radius"):
			if p.length() <= float(s.radius) + radius:
				return true
		else:
			var outside := (p.rotated(float(s.yaw)).abs() - Vector2(s.half)).max(Vector2.ZERO)
			if outside.length() <= radius:
				return true
	return false

func _initialize() -> void:
	_expect(Solids.DUNES == DuneArt.SITE, "net shed anchor agrees with art")
	_expect(Solids.QUARRY == QuarryArt.CENTER, "quarry anchor agrees with art")
	_expect(Solids.LIGHTHOUSE == IslandMap.LIGHTHOUSE, "lighthouse anchor agrees with art")
	for level in 11:
		var solids := Solids.obstacles({"cabins":level}, {"statue":level, "tower":level, "fountain":level}, level)
		for s: Dictionary in solids:
			_expect(Vector2(s.center).is_finite() and float(s.top) > float(s.get("bottom",0.0)), "finite volume")
		for i in Buildings.SITES.size():
			var site: Vector2 = Buildings.SITES[i]
			var yaw: float = Buildings.YAW[i]
			var complete := level >= 2 + i * 2
			for interior: Vector2 in [Vector2(0,0), Vector2(.97,.84), Vector2(-.96,-.74)]:
				_expect(_occupies(solids, site + interior.rotated(-yaw), 1.0) == complete, "cabin %d interior rank %d" % [i,level])
			_expect(not _occupies(solids, site + Vector2(1.40,0).rotated(-yaw), 1.0, .18), "walk along cabin at rank %d" % level)
		_expect(_occupies(solids, Monuments.STATUE_AT, .20) == (level > 0), "statue presence")
		_expect(_occupies(solids, Monuments.FOUNTAIN_AT, .20) == (level > 0), "fountain presence")
		_expect(_occupies(solids, Monuments.TOWER_AT + Vector2(1.025,1.025), .10) == (level > 0), "tower foot presence")
		_expect(_occupies(solids, Pepper.STALL_AT, .5) == (level > 0), "kiosk presence")
		if level > 0:
			var fountain_edge := (.629 + level * .031) * 1.022
			_expect(_occupies(solids, Monuments.FOUNTAIN_AT + Vector2.RIGHT * (fountain_edge - .001), .35), "fountain rim grows")
			_expect(not _occupies(solids, Monuments.FOUNTAIN_AT + Vector2.RIGHT * (fountain_edge + .19), .35, .18), "fountain exterior clear")
			_expect(not _occupies(solids, Monuments.FOUNTAIN_AT + Vector2.RIGHT * .45, .48), "rim is not infinitely tall")
			_expect(not _occupies(solids, Monuments.TOWER_AT + Vector2(1.29,.34), .55, .18), "tower exterior is not a solid bounding square")
		_expect(_occupies(solids, Pepper.STALL_AT + Vector2(-.65,.69).rotated(.75), .34) == (level >= 8), "menu stand appears at rank 8")
		for point: Vector2 in Housing.STREET:
			_expect(not _occupies(solids, point, .9, .18), "village street remains open")
		for old_site: Vector2 in Housing.OLD_SITES:
			_expect(not _occupies(solids, old_site, .9, .18), "no invisible wall from former cabin site")
		_expect(_occupies(solids, Solids.LIGHTHOUSE, 1.7), "lighthouse shaft")
		_expect(not _occupies(solids, Solids.LIGHTHOUSE + Vector2(1.63,0), .33), "lighthouse outer ledge is finite")
		var approach := Solids.DUNES + Vector2(0,1.18).rotated(2.40)
		_expect(not _occupies(solids, approach, 1.0, .18), "net shed outside approach clear")
		_expect(_occupies(solids, Solids.DUNES + Vector2(0,-.83).rotated(2.40), 1.0), "shed back wall")
		_expect(_occupies(solids, Solids.DUNES + Vector2(0,.52).rotated(2.40), .87), "shed workbench")
		_expect(not _occupies(solids, Solids.DUNES + Vector2(0,.52).rotated(2.40), 1.0), "gap above tabletop")
		_expect(_occupies(solids, Solids.QUARRY + Vector2(-1.64,-.06), .42), "quarry bench")
		_expect(not _occupies(solids, Solids.QUARRY + Vector2(0,-.90), .4, .18), "quarry approach clear")
	print("RESORT_PLAYER_FOOTPRINTS checks=%d failures=%d" % [checked, failures])
	quit(1 if failures else 0)
