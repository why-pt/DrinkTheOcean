extends SceneTree
## Movement-level regressions. Targets are reached by walking, not teleporting
## into the interaction point. Run with godot --headless --path . -s res://tests/harbor_object_collision.gd.
const Map = preload("res://gameplay/open_map.gd")
const Base = preload("res://gameplay/trade_base_layout.gd")
const Harbor = preload("res://gameplay/harbor_obstacles.gd")
const Balance = preload("res://economy/balance.gd")
const Growth = preload("res://economy/market_growth.gd")
const Tourism = preload("res://economy/island_tourism.gd")
var failures := PackedStringArray()
var checks := 0

func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

func _advance(start: Vector2, dest: Vector2, water: float, bodies: Array) -> Vector2:
	var here := start
	for i in ceili(start.distance_to(dest) / 0.062) + 10:
		if here.distance_to(dest) <= 0.006:
			break
		var to := here.move_toward(dest, 0.062)
		var next := Map.walk(here, to, water, bodies)
		if next.distance_squared_to(here) < 0.00000001:
			break
		here = next
	return here

func _follow(start: Vector2, points: Array, water: float, bodies: Array, name_: String) -> Vector2:
	var at := start
	for point: Vector2 in points:
		at = _advance(at, point, water, bodies)
		_expect(at.distance_to(point) < 0.025, "%s cannot reach %s (got %s)" % [name_, point, at])
	return at

func _wall(start: Vector2, aim: Vector2, min_distance: float, water: float, bodies: Array, label: String) -> void:
	var at := _advance(start, aim, water, bodies)
	_expect(at.distance_to(aim) >= min_distance, "%s clipped: %s vs %s" % [label, at, aim])
	_expect(at.distance_to(start) > 0.04, "%s incorrectly blocked before approach" % label)

func _initialize() -> void:
	var starter := Harbor.obstacles({}, {})
	var resort := Harbor.obstacles({"ad": 10, "stall": 9}, {"port": 10, "beach": 10})
	for water: float in [Map.TIDE_FULL, -0.835]:
		for bodies: Array in [starter, resort]:
			_wall(Harbor.CHECKOUT + Vector2(0, 1.4), Harbor.CHECKOUT, 0.58, water, bodies, "checkout")
			_wall(Harbor.TANK+Vector2(1.35,0), Harbor.TANK, 0.65, water, bodies, "tank")
			_wall(Harbor.WORKSHOP+Vector2(0,-1.45), Harbor.WORKSHOP, 0.57, water, bodies, "workshop")
			_wall(Tourism.AD_TERMINAL_SITE+Vector2(0,-1.15), Tourism.AD_TERMINAL_SITE, 0.36, water, bodies, "laptop")
			_wall(Vector2(4.82, 1.40), Harbor.CRATES[0], 0.36, water, bodies, "stack of crates")
			_wall(Vector2(3.41, -2.25), Vector2(3.41, -3.23), 0.27, water, bodies, "pier post")
			_wall(Vector2(3.92, -4.25), Vector2(3.41, -4.25), 0.18, water, bodies, "pier side rope")
			# Shared terrain API without fixtures retains previous NPC/biome semantics.
			_expect(Map.walk(Harbor.CHECKOUT + Vector2(0, 1.4), Harbor.CHECKOUT, water).distance_to(Harbor.CHECKOUT) < 0.015,
				"render/navigation callers without fixtures should not use player walls")
			for spawn: Vector2 in Base.SPAWNS:
				var p := _follow(spawn, Base.START_TO_SHORE, water, bodies, "dry path to wet shoreline")
				p = _follow(p,Base.WATER_TO_TANK,water,bodies,"return and pour")
				_expect(p.distance_to(Balance.TRADE_TANK) < Balance.TRADE_INTERACT_RADIUS, "fill out of range")
				p = _follow(p, Base.WATER_TO_MARKET, water, bodies, "sell/serve")
				_expect(p.distance_to(Balance.TRADE_REGISTER) < Balance.TRADE_INTERACT_RADIUS, "register out of range")
				for route: Array in Growth.ROUTES:
					_expect(p.distance_to(route.back()) < 0.95, "pipe end socket out of range")
				var return_lane := Base.WATER_TO_MARKET.duplicate()
				return_lane.reverse()
				p = _follow(p, return_lane, water, bodies, "return west of the market")
				p = _follow(p, Base.TANK_TO_WORKSHOP, water, bodies, "buy equipment")
				_expect(p.distance_to(Balance.TRADE_SHOP) < Balance.SHOP_RADIUS, "workshop out of range")
				p = _follow(p, [Base.LAPTOP+Vector2(0,-.64)], water, bodies, "open advertising laptop")
				_expect(p.distance_to(Tourism.AD_TERMINAL_SITE) < Tourism.AD_TERMINAL_RADIUS, "laptop out of range")
			var outbound := Base.ARRIVAL_TO_JUNCTION.duplicate()
			outbound.reverse()
			var dock := _follow(outbound[0],outbound,water,bodies,"ferry path from inland")
			_follow(dock,[Vector2(3.92,-6.31),Base.ARRIVAL_TO_JUNCTION[0]],water,bodies,"dock out and back")
			for route_id in Growth.ROUTES.size():
				var p := _follow(Base.TANK_FRONT,[Base.WATER_TO_MARKET[1]] if route_id==0 else [Base.TANK_TO_WORKSHOP[1]],water,bodies,"approach pipe route")
				var route: Array = Growth.ROUTES[route_id]
				for k in range(1, route.size() - 1):
					# Build from the reachable south side of the fitting, not its pole.
					var access: Vector2 = route[k]+Vector2(0,-.48)
					p = _follow(p,[access],water,bodies,"pipe %d socket %d"%[route_id,k])
					_expect(p.distance_to(route[k])<.95,"socket not reachable within work radius")
	var chair := Harbor.REST_SITES[0] + Vector2(-0.31, 0.384).rotated(-0.92)
	var from := chair + Vector2(0.90, 0.0)
	_expect(_advance(from, chair, Map.TIDE_FULL, starter).distance_to(chair) < 0.01,
		"unbuilt loungers must not be phantom walls")
	_wall(from, chair, 0.25, Map.TIDE_FULL, Harbor.obstacles({}, {"beach": 1}), "purchased lounger")
	var ad := Base.PROMO_BOARD
	_expect(_advance(ad + Vector2(0, -0.87), ad, Map.TIDE_FULL, starter).distance_to(ad) < 0.01,
		"an ad board blocked the square before purchase")
	_wall(ad + Vector2(0, -0.87), ad, 0.24, Map.TIDE_FULL, resort, "ad board after upgrade")
	for failure in failures:
		printerr(failure)
	print("Harbor object collision: %d checks, %d failed" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
