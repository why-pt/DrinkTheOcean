extends RefCounted
## Physical footprints in island-local XZ, shared by host and guest prediction.
## No scene nodes or per-frame geometry generation. Player radius is added by
## the movement solver, never baked into the solids. Rank-zero plots stay open.
const WestRing = preload("res://gameplay/isle_west_ring.gd")
const RouteBoard = preload("res://gameplay/northland_route_board.gd")
const VillageStop = preload("res://gameplay/village_stop_layout.gd")
const SouthTerrace = preload("res://gameplay/south_terrace_layout.gd")
const Cabins = preload("res://gameplay/isle_housing_layout.gd")
const Attractions = preload("res://economy/isle_attractions.gd")
const Food = preload("res://economy/isle_spicy_food.gd")
# Keep these two decoration anchors separate from their render dependencies.
const DUNES := Vector2(53.2, 72.1)
const QUARRY := Vector2(-18.0, 46.6)
const LIGHTHOUSE := Vector2(-14, -2)

static func obstacles(tourism: Dictionary, attractions: Dictionary, spicy_level: int) -> Array:
	var result := []
	_cabins(result, clampi(int(tourism.get("cabins", 0)), 0, 10))
	_monuments(result, Attractions.normalize(attractions))
	_kiosk(result, clampi(spicy_level, 0, 10))
	_dune_shed(result)
	_quarry(result)
	# Three conservative ledges instead of a 2.2 m full-height cylinder: the
	# lighthouse shaft stays solid, the outer rock shelf can be jumped onto.
	_disc(result, LIGHTHOUSE, 1.80, .24)
	_disc(result, LIGHTHOUSE, 1.42, .50)
	_disc(result, LIGHTHOUSE, 1.07, .83)
	_disc(result, LIGHTHOUSE, .62, 4.65)
	# Append, keeping original order for coincident contacts. Shared by the
	# host and guest prediction without replacing Session's existing collector.
	result.append_array(VillageStop.obstacles())
	result.append_array(WestRing.obstacles())
	result.append_array(RouteBoard.obstacles())
	result.append_array(SouthTerrace.obstacles(clampi(int(tourism.get("beach",0)),0,10)))
	return result

static func _rect(out: Array, origin: Vector2, offset: Vector2, yaw: float, half: Vector2, top: float, bottom := 0.0) -> void:
	out.append({"center": origin + offset.rotated(-yaw), "half": half, "yaw": yaw, "bottom": bottom, "top": top})

static func _disc(out: Array, at: Vector2, radius: float, top: float) -> void:
	out.append({"center": at, "radius": radius, "top": top})

static func _cabins(out: Array, level: int) -> void:
	for i in Cabins.SITES.size():
		if level < 2 * (i + 1):
			break # At odd ranks the next plot is only a walkable deck.
		_rect(out, Cabins.SITES[i], Vector2(0, .05), Cabins.YAW[i], Vector2(.975, .805), 2.26)
	if level >= 9:
		for i in 2:
			_disc(out, Cabins.local_point(i, Vector2(1.40, -.82)), .028, 1.90)
	if level >= 10:
		var porch := Cabins.local_point(0, Vector2(.10, -1.27))
		for x: float in [-.72, .72]:
			_rect(out, porch, Vector2(x, -.24), Cabins.YAW[0], Vector2(.04, .04), 1.54)
		# Low awning intentionally has no enclosing wall around the front steps.
		_rect(out, porch, Vector2(0, .01), Cabins.YAW[0], Vector2(.87, .36), 1.61, 1.47)

static func _monuments(out: Array, ranks: Dictionary) -> void:
	var statue := int(ranks.statue)
	if statue > 0:
		var w := .679 + statue * .026
		var base_top := .22 + statue * .012 + .121
		_disc(out, Attractions.STATUE_AT, w * .61, base_top)
		_disc(out, Attractions.STATUE_AT, .26 * (.76 + statue * .035), base_top + 1.65 * (.76 + statue * .035))
	var fountain := int(ranks.fountain)
	if fountain > 0:
		_disc(out, Attractions.FOUNTAIN_AT, (.629 + fountain * .031) * 1.022, .412)
		_disc(out, Attractions.FOUNTAIN_AT, .25 if fountain >= 4 else .18, .67 + .011 * fountain + (.099 if fountain >= 4 else 0.0) + (.091 if fountain >= 8 else 0.0))
	var tower := int(ranks.tower)
	if tower > 0:
		var at: Vector2 = Attractions.TOWER_AT
		var total := 3.04 + tower * .164
		# Four feet, sides with low arched braces and a platform overhead;
		# no full-height box extending to the tips of the four corner feet.
		for x: float in [-1.025, 1.025]:
			for z: float in [-1.025, 1.025]:
				_rect(out, at, Vector2(x, z), 0.0, Vector2(.1785, .1785), .24)
		for side: float in [-1, 1]:
			_rect(out, at, Vector2(side * .925, 0), 0.0, Vector2(.115, 1.025), .133 + .186 * total, .30)
			_rect(out, at, Vector2(0, side * .925), 0.0, Vector2(1.025, .115), .133 + .186 * total, .30)
		var deck := .143 + .384 * total
		_rect(out, at, Vector2.ZERO, 0.0, Vector2(.67, .67), deck + .069, deck - .043)
		_rect(out, at, Vector2.ZERO, 0.0, Vector2(.32, .32), total + .30, deck)

static func _kiosk(out: Array, level: int) -> void:
	if level == 0:
		return
	var at: Vector2 = Food.STALL_AT
	var yaw := -.75
	_rect(out, at, Vector2(0, .03), yaw, Vector2(.805, .515), .94)
	for x: float in [-.70, .70]:
		for z: float in [-.44, .37]:
			_rect(out, at, Vector2(x, z), yaw, Vector2(.031, .033), 1.60, .94)
	_rect(out, at, Vector2(0, .02), yaw, Vector2(.88, .585), 1.66, 1.44)
	if level >= 8:
		_rect(out, at, Vector2(-.65, .67), yaw, Vector2(.20, .077), .54)

static func _dune_shed(out: Array) -> void:
	var yaw := -2.40
	_rect(out, DUNES, Vector2(0, -.83), yaw, Vector2(1.211, .046), 1.57)
	for side: float in [-1, 1]:
		_rect(out, DUNES, Vector2(side * 1.17, -.346), yaw, Vector2(.037, .502), 1.37)
		for z: float in [-.82, .82]:
			_rect(out, DUNES, Vector2(side * 1.18, z), yaw, Vector2(.072, .081), 1.93)
	_rect(out, DUNES, Vector2(0, .52), yaw, Vector2(1.015, .195), .898)
	_rect(out, DUNES, Vector2.ZERO, yaw, Vector2(1.40, 1.17), 2.35, 1.88)

static func _quarry(out: Array) -> void:
	# Leave tiny spoil, the open southeast entrance and center of the trail walkable.
	_rect(out, QUARRY, Vector2(-1.64, -.06), -.04, Vector2(.73, .26), .52)
	var beds := [Vector4(-2, 1.30, 1.16, .65), Vector4(-.88, 1.59, 1.18, .75),
		Vector4(.27, 1.52, 1.15, .62), Vector4(1.43, 1.44, 1.17, .42),
		Vector4(-2.43, .44, .70, .44), Vector4(-2.61, -.24, .61, .31)]
	for i in beds.size():
		var bed: Vector4 = beds[i]
		var h := bed.w * (1.64 if i < 2 else (1.37 if i < 4 else 1.0))
		_rect(out, QUARRY + Vector2(bed.x, bed.y), Vector2.ZERO, .035 * i, Vector2(.47 * bed.z, .38), h)
