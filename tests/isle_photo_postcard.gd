extends SceneTree
# Pure rules + actual .6 terrain/obstacle/route sampling. No protocol changes.
const Postcard = preload("res://economy/isle_photo_postcard.gd")
const Activities = preload("res://economy/isle_activities.gd")
const Map = preload("res://gameplay/open_map.gd")
const Lots = preload("res://economy/isle_build_lots.gd")
const Harbor = preload("res://gameplay/harbor_obstacles.gd")
const Resort = preload("res://gameplay/resort_obstacles.gd")
const TIDE := Map.TIDE_FULL + 0.12
var failures := PackedStringArray()

func _initialize() -> void:
	_check_routes()
	_check_framing()
	_solo_and_duo()
	_check_reset_and_replay()
	if failures.is_empty():
		print("PHOTO POSTCARD PASS: high-tide two-frame access, real 3D focus, solo or parallel co-op, one fixed reward")
	else:
		printerr("PHOTO POSTCARD FAIL: ", failures)
	quit(0 if failures.is_empty() else 1)

func _check_routes() -> void:
	var traffic := {"port":10,"beach":10,"cabins":10}
	var solids := Harbor.obstacles({"ad":10},traffic)
	solids.append_array(Resort.obstacles(traffic,{"statue":10,"tower":10,"fountain":10},10))
	solids.append_array(Lots.movement_shapes([4,4,4]))
	var route := [Activities.SURVEYS[2], Vector2(36.88,46.47), Vector2(38.52,45.59),
		Vector2(41.55,45.77), Vector2(44.20,46.83), Vector2(46.10,48.10)]
	route.append_array(Postcard.WALK_BETWEEN)
	var beyond_wreck := 0.0
	for i in range(1, route.size()):
		var from: Vector2 = route[i-1]
		var to: Vector2 = route[i]
		var hops := maxi(1, ceili(from.distance_to(to)/0.17))
		for j in range(1, hops+1):
			var at := from.lerp(to, float(j-1)/hops)
			var next := from.lerp(to, float(j)/hops)
			_expect(Map.walkable(at,TIDE) and Map.walk(at,next,TIDE,solids).distance_to(next)<0.004,
				"dry, unblocked at %s → %s" % [at,next])
		if i >= 7:
			beyond_wreck += from.distance_to(to)
	print("East photo frames: ", Postcard.STANDS, ", connected dry path ", "%.1f m" % beyond_wreck)
	_expect(beyond_wreck > 15.0 and beyond_wreck < 35.0, "short on-foot connection, no rush or world crossing")
	for site in Postcard.SITE_COUNT:
		var at: Vector2 = Postcard.STANDS[site]
		_expect(Activities.survey_index_near(at) == -1 and Lots.near(at) == -1 and at.y > 24.0,
			"distinct mainland site, no survey or development touch collision")
		for spoke in 12:
			var dir := Vector2.from_angle(spoke*TAU/12.0)
			var edge := at + dir * Postcard.SHOOT_RADIUS
			var inside := at + dir * (Postcard.SHOOT_RADIUS - 0.02)
			_expect(Map.walkable(edge, TIDE) and _focus_at(site, inside),
				"frame %d dry and visible around capture ring at %s" % [site, edge])

func _check_framing() -> void:
	for site in Postcard.SITE_COUNT:
		var eye := _eye(site)
		var aim := _aim(site, eye)
		var focus := Postcard.focus(site,eye,aim)
		_expect(focus.near and focus.clear and focus.aligned and focus.error_degrees < 0.1,
			"direct sightline and bearing")
		_expect(not Postcard.focus(site,eye,-aim).aligned and not Postcard.focus(site,eye,aim.rotated(Vector3.UP,0.50)).aligned,
			"behind camera or unframed doesn't count")
		_expect(not Postcard.focus(site,eye,Vector3.ZERO).aligned and not Postcard.focus(site,eye,Vector3.INF).aligned,
			"invalid direction can't focus")
		var far := eye + Vector3(15,0,0)
		_expect(not Postcard.focus(site,far,_aim(site,far)).near, "can't capture remotely")

func _solo_and_duo() -> void:
	var solo := Postcard.initial()
	var result := _hold(solo,0,1,1000)
	_expect(result.recorded and solo.mask == 2 and result.tokens == 0, "solo may start at second viewpoint")
	result = _hold(solo,0,0,3000)
	_expect(result.recorded and solo.mask == 3 and result.tokens == 6 and Postcard.capture_count(solo.mask) == 2,
		"final frame instantly completes single paid postcard")
	_expect(_hold(solo,1,0,5000).tokens == 0 and _hold(solo,0,1,7000).tokens == 0,
		"completed shots cannot be farmed by either player")
	_expect(_hold(Postcard.initial(3),0,1,9000).tokens == 0, "restoring final mask cannot replay payment")
	var duo := Postcard.initial()
	var earned := 0
	for i in range(12):
		earned += int(_pulse(duo,0,0,1000 + i*100).tokens)
		earned += int(_pulse(duo,1,1,1000 + i*100).tokens)
	_expect(duo.mask == 3 and earned == 6, "co-op can shoot in parallel, exactly one world reward")
	var race := Postcard.initial()
	var shots := 0
	for i in range(12):
		shots += int(_pulse(race,0,0,1000 + i*100).recorded)
		shots += int(_pulse(race,1,0,1000 + i*100).recorded)
	_expect(shots == 1 and race.mask == 1, "same-frame duplicate across peers accepted once")

func _check_reset_and_replay() -> void:
	var state := Postcard.initial()
	for i in 200:
		_pulse(state,0,0,1000)
	_expect(Postcard.progress_for(state,0,0) == 0 and state.mask == 0, "same server tick never accrues exposure")
	for i in range(1, 7):
		_pulse(state,0,0,1000 + i*100)
	_expect(Postcard.progress_for(state,0,0) == 600, "host clock earns continuous exposure")
	_pulse(state,0,0,3300)
	_expect(Postcard.progress_for(state,0,0) == 0, "disconnected/gapped shutter doesn't keep focus")
	_pulse(state,0,0,3400)
	var eye := _eye(0)
	Postcard.sample(state,0,0,eye,-_aim(0,eye),3500)
	_pulse(state,0,0,3600)
	_expect(Postcard.progress_for(state,0,0) == 0, "losing composition resets exposure")
	_pulse(state,0,0,3700)
	Postcard.sample(state,0,0,eye,_aim(0,eye),3800,false)
	_expect(Postcard.progress_for(state,0,0) == 0, "jump or unsupported camera cannot carry focus")
	_pulse(state,0,0,3900)
	_pulse(state,0,0,4000)
	Postcard.cancel(state,0)
	_expect(Postcard.progress_for(state,0,0) == 0 and state.mask == 0 and Postcard.initial(17).mask == 0,
		"release clears transient lens; invalid saved mask normalizes safely")

func _focus_at(site: int, at: Vector2) -> bool:
	var eye := Postcard.player_eye(at, Map.foot_y(at))
	return Postcard.focus(site, eye, _aim(site, eye)).aligned

func _eye(site: int) -> Vector3:
	var at: Vector2 = Postcard.STANDS[site]
	return Postcard.player_eye(at, Map.foot_y(at))

func _aim(site: int, eye: Vector3) -> Vector3:
	return (Postcard.target(site) - eye).normalized()

func _pulse(state: Dictionary, slot: int, site: int, when: int) -> Dictionary:
	var eye := _eye(site)
	return Postcard.sample(state,slot,site,eye,_aim(site,eye),when)

func _hold(state: Dictionary, slot: int, site: int, start: int) -> Dictionary:
	var result := {}
	for i in 14:
		result = _pulse(state,slot,site,start+i*100)
		if result.recorded:
			return result
	return result

func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
