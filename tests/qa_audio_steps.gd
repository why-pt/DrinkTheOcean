extends SceneTree
const Steps = preload("res://gameplay/audio/island_footsteps.gd")
const Turf = preload("res://gameplay/isle_grass_cover.gd")
var checks: = 0
var failed: = 0
func ck(ok: bool, label: String) -> void :
	checks += 1
	if not ok: failed += 1;printerr("FAIL footstep QA: ", label)
func _initialize() -> void : call_deferred("go")
func go() -> void :
	var s: = Steps.new();root.add_child(s)
	for k in s.KINDS.size(): ck(s._banks[s.KINDS[k]].size() == s.COUNTS[k], str(s.KINDS[k]) + " bank")
	for b in range(120): ck(s.advance(Vector2.ZERO, false, - 0.42, 1.0 / 60.0) == &"", "idle")
	ck(s.material_at(Vector2(3.9, -4.5), - 0.42) == &"wood", "real pier over water")
	ck(s.material_at(Vector2(0, 0), - 0.42) == &"sand", "dry start")
	ck(s.material_at(Vector2(0, 0), 0.05) == &"wade", "ankle deep")
	var mask: = Turf.build(); var gp: = Vector2.INF
	for z in range(20, 80, 2):
		for x in range(-28, 29, 2):
			var a: = Vector2(x, z)
			if Turf.sample(mask, a) > 0.7: gp = a;break
		if gp.is_finite(): break
	ck(gp.is_finite() and s.material_at(gp, -1) == &"grass", "rendered turf")
	s.reset_tracking();s.advance(Vector2.ZERO, false, - 0.42, 0.05)
	var count: = 0
	for i in range(1, 61):
		if s.advance(Vector2(0.05 * i, 0), false, - 0.42, 0.02) != &"": count += 1
	ck(count == 2, "3m walking: two steps, not timer")
	for i in range(1, 9): ck(s.advance(Vector2(3 + i * 0.06, 0), true, - 0.42, 0.04) == &"", "air silent")
	ck(s.advance(Vector2(3.5, 0), false, - 0.42, 0.04) != &"", "once on landing")
	ck(s.advance(Vector2(3.5, 0), false, - 0.42, 0.04) == &"", "next grounded tick quiet")
	ck(s.advance(Vector2(10, 0), false, - 0.42, 0.04) == &"", "no teleport steps")
	ck(s.advance(Vector2(13, 0), false, - 0.42, 0.04, false) == &"", "modal quiet")
	ck(s.advance(Vector2(18, 0), false, - 0.42, 0.04, true) == &"", "fresh baseline after modal")
	s.reset_tracking();s.queue_free(); await process_frame; await process_frame; await create_timer(0.22).timeout
	print("Footsteps QA ", checks - failed, "/", checks, " checks; failures ", failed);quit(1 if failed else 0)
