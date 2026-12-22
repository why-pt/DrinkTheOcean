extends SceneTree
const Cycle = preload("res://economy/isle_ferry_cycle.gd")
var failures := 0

func ck(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func _initialize() -> void:
	var city := {"port": 1, "cabins": 2}
	var s := Cycle.start()
	var out := Cycle.tick(s, 1000, 0, city, 0, 411)
	ck(out.size() == 1 and out[0].type == &"departed" and s.boat.size() == 1 and s.checkin.is_empty(), "first rider aboard")
	out = Cycle.tick(s, s.left_ms, 0, city, 0, 411)
	ck(out.size() == 1 and out[0].type == &"berthed" and s.boat.size() == 1 and s.checkin.is_empty(), "no resident at berth before disembark")
	out = Cycle.tick(s, Cycle.ALONGSIDE_MS, 0, city, 0, 411)
	ck(out.size() == 1 and out[0].type == &"ashore" and s.boat.is_empty() and s.checkin.size() == 1, "ashore before settlement")
	out = Cycle.tick(s, Cycle.WALK_TO_CHECKIN_MS + Cycle.ACCEPT_MS - 1, 0, city, 0, 411)
	ck(out.is_empty(), "settlement not instantaneous")
	out = Cycle.tick(s, 1, 0, city, 0, 411)
	ck(out.size() == 1 and out[0].type == &"settled" and out[0].ticket.id == 0, "first passenger settled")
	var full := Cycle.start()
	out = Cycle.tick(full, 1000, 7, city, 0, 411)
	ck(full.phase == Cycle.APPROACH and full.boat.is_empty(), "empty voyages continue when full")
	var upgraded := Cycle.start()
	out = Cycle.tick(upgraded, 1000, 0, city, 1, 411)
	ck(upgraded.boat.size() == 2, "first paid rank brings two")
	var no_port := Cycle.start()
	out = Cycle.tick(no_port, 10000, 0, {"port": 0, "cabins": 2}, 1, 411)
	ck(out.is_empty() and no_port.phase == Cycle.IDLE, "port still required")
	var high := Cycle.start()
	out = Cycle.tick(high, 60000, 29, {"port": 10, "cabins": 10}, 10, 411)
	var settled := out.filter(func(event): return event.type == &"settled")
	ck(settled.size() == 1 and high.boat.is_empty() and high.checkin.is_empty(), "full cap no duplicates across large ticks")
	print("FERRY CYCLE ", "PASS" if failures == 0 else "FAIL", ": ", failures)
	quit(failures)
