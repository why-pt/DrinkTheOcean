extends RefCounted
## Low-cost XZ collision proxies for trade_island's harbor art. The authoritative
## movement solver inflates each footprint by the avatar radius exactly once.
## Values are in metres, relative to local foot height; positive yaw matches Node3D.
## Never include the whole pier, the roof overhangs, floor decals or pipe runs.
const PalmSites = preload("res://gameplay/coast_palm_layout.gd")
const Balance = preload("res://economy/balance.gd")
const Shore = preload("res://gameplay/shore_intake_geometry.gd")
const Map = preload("res://gameplay/open_map.gd")
const CrabBureau = preload("res://gameplay/boardwalk_print/crab_bureau_layout.gd")
const Tourism = preload("res://economy/island_tourism.gd")
const Arrival = preload("res://gameplay/harbor_arrival_layout.gd")

const CHECKOUT := Balance.TRADE_REGISTER + Vector2(0.45, -0.30)
const TradeBase = Balance.TradeBase
const WORKSHOP := TradeBase.WORKSHOP_FRAME
const TANK := Balance.TRADE_TANK + Vector2(-0.32, -0.30)
const REST_SITES: Array[Vector2] = [Vector2(7.21, -2.62), Vector2(9.29, -2.52), Vector2(11.13, -1.92)]
const LAPTOP_YAW := -2.91
const CRATES: Array[Vector2] = [Vector2(4.82, 0.37), Vector2(-4.57, 1.68), Vector2(-4.08, 2.02)]


static func _box(center: Vector2, half: Vector2, top: float, yaw: float = 0.0) -> Dictionary:
	return {"center": center, "half": half, "yaw": yaw, "top": top}

static func _disc(center: Vector2, radius: float, top: float) -> Dictionary:
	return {"center": center, "radius": radius, "top": top}

static func obstacles(market: Dictionary = {}, tourism: Dictionary = {}) -> Array:
	var result: Array = []
	# Shared counter and rear post envelope for every tier; interaction anchors
	# remain inside reach from the front without standing *in* the geometry.
	for p: Vector2 in [CHECKOUT, WORKSHOP]:
		result.append(_box(p + Vector2(0.0, 0.01), Vector2(0.74, 0.425), 1.83))
	result.append(_disc(TANK, 0.50, 1.33))
	result.append(_box(TANK + Vector2(0.23, 0.566), Vector2(0.089, 0.095), 0.46))
	for x: float in [-0.47, 0.47]:
		result.append(_box(TANK + Vector2(x, 0.0), Vector2(0.065, 0.515), 0.152))
	result.append(_box(Tourism.AD_TERMINAL_SITE, Vector2(0.294, 0.21), 0.813, LAPTOP_YAW))
	result.append(_box(Tourism.AD_TERMINAL_SITE + Vector2(0.0, -0.15).rotated(-LAPTOP_YAW),
		Vector2(0.238, 0.04), 1.09, LAPTOP_YAW))
	for p in CRATES:
		result.append(_box(p + Vector2(0.0, 0.009), Vector2(0.22, 0.205), 0.46))
	# Thin trunks only. Do not block the shade under either set of fronds.
	for p in PalmSites.HARBOR:
		result.append(_disc(p, 0.155, 2.42))
	for p in PalmSites.COAST:
		result.append(_disc(p, 0.155, 2.42))
	var crab_center := CrabBureau.BASE + Vector2(0.0, CrabBureau.FACE_Z).rotated(-CrabBureau.YAW)
	var crab_sign := _box(crab_center, Vector2(CrabBureau.FACE.x * 0.5, 0.06),
		CrabBureau.FACE_Y + CrabBureau.FACE.y * 0.5, CrabBureau.YAW)
	crab_sign["bottom"] = CrabBureau.FACE_Y - CrabBureau.FACE.y * 0.5
	result.append(crab_sign)
	for x: float in [-0.355, 0.355]:
		result.append(_box(CrabBureau.BASE + Vector2(x, -0.029).rotated(-CrabBureau.YAW),
			Vector2(0.033, 0.036), 0.85, CrabBureau.YAW))
	if int(market.get("ad", 0)) > 0: # market_promo_art is absent with ads off.
		result.append(_box(TradeBase.PROMO_BOARD, Vector2(0.30, 0.068), 1.44))
	var port := int(tourism.get("port", 0))
	for x: float in [3.41, 4.43]:
		# Two rails, not a rectangle around the deck: both ends stay open.
		var south_end := -5.65 if x < 4.0 else -6.41
		result.append(_box(Vector2(x, (-3.23 + south_end) * 0.5), Vector2(0.014, absf(south_end + 3.23) * 0.5), 0.43))
		for z: float in [-3.23, -4.81, -6.44]:
			if x < 4.0 and z < -6.0:
				continue # Port-side entrance remains clear to a diagonal low-tide gangway.
			var has_lamp := (x < 4 and z == -4.81 and port >= 4
				or x > 4 and z == -6.44 and port >= 7 or x > 4 and z == -3.23 and port >= 9)
			result.append(_disc(Vector2(x, z), 0.11, 1.5 if has_lamp else 0.67))
	if port >= 2: # Freestanding "ПРИЧАЛ" board, west of the pedestrian entry.
		result.append(_box(Vector2(3.330, -3.015), Vector2(0.036, 0.036), 1.40))
		result.append(_box(Vector2(2.996, -3.014), Vector2(0.354, 0.051), 1.47))
	# Keep the passage under elevated boards and the roof. Nothing here walls off
	# the entire workshop, the viewing lanes or the unoccupied space under eaves.
	_raised_box(result, WORKSHOP+Vector2(0,-.069), Vector2(.915,.575), 2.0695,2.306)
	_raised_box(result, WORKSHOP+Vector2(0,-.386), Vector2(.83,.035), 1.792,2.102,-.28)
	for x: float in [-.45,.45]:
		var post:=TradeBase.START_BOARD+Vector2(x,-.068)
		result.append(_box(post, Vector2(.034,.0375), 1.52))
		result.append(_box(post, Vector2(.09,.075), .056))
	_raised_box(result, TradeBase.START_BOARD,Vector2(.615,.048),.61,1.525)
	result.append(_box(TradeBase.AT_SPLIT,Vector2(.040,.046),1.68))
	for y: float in [.84,1.15,1.46]:
		_raised_box(result,TradeBase.AT_SPLIT+Vector2(0,-.024),Vector2(.59,.036),y-.125,y+.125)
	# Only the two supports and elevated sign are solid. The moving edge and
	# flat navigation arrows on the sand never become fixtures.
	var yaw:=0.58
	var marker:=Shore.POST_SITE+Vector2(-.25,-.66)
	var root_y:=Map.ground_y(Shore.POST_SITE)
	for x:float in [-.66,.14]:
		var post:=marker+Vector2(x,0).rotated(-yaw)
		result.append(_box(post,Vector2(.0525,.07),2.13+root_y-Map.ground_y(post),yaw))
	var plank:=marker+Vector2(0,.024).rotated(-yaw)
	var local:=root_y-Map.ground_y(plank)
	_raised_box(result,plank,Vector2(.91,.061),1.69+local,2.15+local,yaw)
	# Four small range stakes flank the bank, leaving its entire ±0.63 m usable.
	for row in 2:
		var z:float=[-2.29,-3.39][row]
		var rise:float=[.50,.75][row]
		for side:int in [-1,1]:
			var stake:=Vector2(Shore.CENTER_X+side*(Shore.HALF_WIDTH+.32),z)
			result.append(_box(stake,Vector2(.055,.055),rise))
	# West lookout: low boards only, nothing walls off the ground beside them.
	var seat:=TradeBase.LOOKOUT_BENCH
	var toward:=Map.LIGHTHOUSE-seat
	var seat_yaw:=atan2(toward.x,toward.y)
	_raised_box(result,seat,Vector2(.415,.171),.290,.341,seat_yaw)
	_raised_box(result,seat+Vector2(0,-.160).rotated(-seat_yaw),Vector2(.415,.028),.430,.571,seat_yaw)
	for x:float in [-.29,.29]:
		for z:float in [-.095,.102]:
			result.append(_box(seat+Vector2(x,z).rotated(-seat_yaw),Vector2(.0335,.034),.3245,seat_yaw))
	_add_beach(result, int(tourism.get("beach", 0)))
	result.append_array(Arrival.obstacles(port))
	return result

static func _raised_box(result: Array, at: Vector2, half: Vector2, bottom: float, top: float, yaw: float = 0.0) -> void:
	var shape := _box(at,half,top,yaw)
	shape["bottom"] = bottom
	result.append(shape)

static func _add_beach(result: Array, rank: int) -> void:
	# isle_tourism_shore builds each cluster in a differently rotated local
	# frame. Keep the gaps between lounges; do not wall off an entire rest site.
	for i in REST_SITES.size():
		var cutoff: int = [1, 3, 7][i]
		if rank < cutoff:
			continue
		var p := REST_SITES[i]
		var yaw := 0.92 - 0.081 * i
		var chairs := [Vector2(-0.31, 0.34)]
		if rank >= cutoff + 2:
			chairs.append(Vector2(0.31, 0.26))
		for pos: Vector2 in chairs:
			var center := p + (pos + Vector2(0.0, 0.044)).rotated(-yaw)
			result.append(_box(center, Vector2(0.157, 0.35), 0.46, yaw))
		if rank >= [2, 5, 8][i]:
			var center := p + Vector2(0.0, 0.08).rotated(-yaw)
			result.append(_disc(center, 0.127, 0.094)) # Weighted foot.
			result.append(_disc(center, 0.028, 1.456)) # Narrow umbrella stem.
			var canopy := _disc(center, 0.65, 1.42)
			canopy["bottom"] = 1.18
			result.append(canopy)
		if rank >= 6 and i < 2:
			result.append(_box(p + Vector2(0.0, -0.315).rotated(-yaw),
				Vector2(0.181, 0.155), 0.39, yaw))
	if rank >= 4:
		result.append(_box(Vector2(7.04, -1.07), Vector2(0.375, 0.037), 1.082))
	if rank >= 9:
		result.append(_box(Vector2(11.25, -3.08), Vector2(0.354, 0.035), 1.10))
	if rank >= 10:
		result.append(_box(Vector2(9.70, -1.28), Vector2(0.292, 0.202), 0.371))
