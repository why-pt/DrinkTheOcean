extends SceneTree
# Isolated entry and time fixtures. No public socket, no real saved world.
const Raid = preload("res://events/ufo/ufo_raid.gd")
const S = preload("res://network/session.gd")
var passed := 0
var failed := 0

func _initialize() -> void: call_deferred("_test")

func ck(value: bool, label: String) -> void:
	if value: passed += 1
	else:
		failed += 1
		printerr("FAIL: ", label)

func _test() -> void:
	var r := Raid.new()
	ck(not r.active() and r.calendar().is_empty(), "old saves default to clean state")
	for seed_value in [1, 2, 4, 5]:
		r.restore(null)
		r.advance(Raid.START_AT - 1, Raid.START_AT, .0167, seed_value, 9, 12000, 1000)
		ck(not r.active(), "no raid on unscheduled night")
	for condition in [[0, 10000, 1000], [3,0,1000], [3,1999,1000], [4,5000,5000]]:
		r.restore(null)
		r.advance(Raid.START_AT - 1, Raid.START_AT, .0167, 3, condition[0], condition[1], condition[2])
		ck(not r.active(), "protected early or empty tank")
	r.restore(null)
	r.advance(Raid.START_AT - 1, Raid.START_AT, .0167, 3, 5, 12000, 1000)
	ck(r.active() and r.phase == &"approach", "real dusk threshold")
	ck(r.advance(Raid.START_AT, 12 * Raid.HOUR, 1, 3, 5, 12000, 1000) == 0 and not r.active(), "day ends all effects and debit")
	r.restore([0,0])
	r.advance(Raid.START_AT - 1, Raid.START_AT, .0167, 3, 5, 12000, 1000)
	ck(not r.active(), "reload in claimed night never triggers twice")
	r.advance(6 * Raid.HOUR - 100, 6 * Raid.HOUR + 10, .0167, 3, 5, 12000, 1000)
	ck(r.night_index == 1, "dawn advances cadence")
	var main = load("res://Main.tscn").instantiate()
	root.add_child(main)
	var s: S = main.session
	s.open(true, "127.0.0.1", 45748, null, false, true, true)
	ck(s.peer != null and main.trade_active, "real Main retail entry")
	if s.peer:
		s.set_physics_process(false)
		s.event_seed = 3
		s.served_count = 3
		s.tank_units = 12000
		s.market_pipe_ready_ml = 11000
		var stock: Array = [s.ocean_used_km3, s.ocean_used_ml, s.water, s.tokens, s.register_tokens, s.cargo.duplicate()]
		s._day_clock.start_host(Raid.START_AT - 100)
		var prev := 12000
		var pulses := 0
		for i in 1100:
			s._tick_island(1.0/60)
			if prev != s.tank_units:
				pulses += 1
				ck(s.ufo_raid.phase == &"drain" or s.ufo_raid.phase == &"leave", "only debits during pumping")
				prev = s.tank_units
		ck(pulses == 4 and s.tank_units == 10500 and s.ufo_raid.total_ml == 1500,"four exact debits; at most 1.5L")
		ck(s.market_pipe_ready_ml <= s.tank_units and s.market_pipe_ready_ml == 10500, "pipe buffer cannot exceed tank")
		ck([s.ocean_used_km3, s.ocean_used_ml, s.water, s.tokens, s.register_tokens, s.cargo] == stock,"sea/wallet/cargo/credits untouched")
		ck(not s.ufo_raid.active(),"departure finishes")
		var mirror := Raid.new()
		mirror.accept_wire(s.ufo_raid.wire())
		mirror.accept_wire(s.ufo_raid.wire())
		ck(mirror.total_ml == 1500 and not mirror.active(), "safe repeated replica snapshot")
		var reserve_test := Raid.new()
		reserve_test.advance(Raid.START_AT-1,Raid.START_AT,.01,3,7,8000,2000)
		reserve_test.advance(Raid.START_AT,Raid.START_AT,4,3,7,8000,2000)
		reserve_test.advance(Raid.START_AT,Raid.START_AT,2,3,7,8000,2000)
		ck(reserve_test.advance(Raid.START_AT,Raid.START_AT,2,3,7,2010,2000) == 10, "concurrent player sale leaves only ten mL to take")
		ck(reserve_test.advance(Raid.START_AT,Raid.START_AT,2,3,7,100,2000) == 0, "cannot debit reserve")
		s.close("")
	main.free()
	print("UFO NIGHT RAID ", passed, "/", passed + failed)
	quit(1 if failed else 0)
