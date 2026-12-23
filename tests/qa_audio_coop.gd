extends SceneTree



const S = preload("res://network/session.gd")
const Shore = preload("res://gameplay/shore_intake_geometry.gd")
var m
var s: S
var is_host: bool
var role: String
var other: String
var dir: String
var guest_id: int
var checks: = 0
var bad: = 0
var heard: = {&"scoop": 0, &"pour": 0, &"cash_sale": 0}
func _initialize() -> void :
	run.call_deferred()
func ck(v: bool, what: String) -> void :
	checks += 1
	if not v:
		bad += 1
		printerr(role, " FAIL ", what)
func mark(tag: String) -> void :
	var f: = FileAccess.open(dir.path_join(role + "_" + tag), FileAccess.WRITE)
	f.store_string("1");f.close()
func seen(tag: String) -> bool:
	return FileAccess.file_exists(dir.path_join(other + "_" + tag))
func wait_for(pred: Callable, ms: = 10000) -> bool:
	var end: = Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if pred.call(): return true
		await process_frame
	return false
func barrier(tag: String) -> void :
	mark(tag)
	ck( await wait_for( func(): return seen(tag), 22000), "barrier " + tag)
func observed(cue: StringName) -> void :
	if heard.has(cue):
		heard[cue] += 1
		print(role, " heard ", cue, " #", heard[cue])
func place(tag: String, at: Vector2) -> void :
	if is_host:
		s.positions[1] = at
		s.positions[guest_id] = at
		s.feet_y.clear();s._vertical_speed.clear()
		s.apply_positions.rpc(s.positions, s.feet_y, [])
		s._send_world(false)
	ck( await wait_for( func(): return s.positions.has(1) and s.positions.has(guest_id) and Vector2(s.positions[1]).distance_to(at) < 0.03 and Vector2(s.positions[guest_id]).distance_to(at) < 0.03), "position " + tag)
	await barrier("placed_" + tag)
func check_replay(tag: String, expected: Dictionary) -> void :
	if is_host:
		for i in 3:
			s._send_world(false)
	for i in 3:
		m._refresh()
		await process_frame
	await create_timer(0.3).timeout
	ck(heard == expected, "same-state/refresh made no duplicate " + tag + " " + str(heard))
	await barrier("replay_" + tag)
func act(phase: String, at: Vector2, who: String, k: StringName, seat: int, stage: int, expected: Dictionary) -> void :
	await place(phase, at)
	var mine: = role == who
	if mine: s.interact_local(false)
	var ok: = await wait_for( func():
		if k == &"scoop": return s.cargo[seat] == 500
		if k == &"pour": return s.cargo[seat] == 0 and s.tank_units == 500
		return s.served_count == stage and s.register_tokens > 0 and s.tank_units == 0)
	ck(ok, "accepted real action " + phase + " cargo=" + str(s.cargo) + " tank=" + str(s.tank_units) + " sales=" + str(s.served_count))
	expected[k] = int(expected[k]) + 1
	ck( await wait_for( func(): return int(heard[k]) >= int(expected[k]), 1800), "one actual " + str(k) + " signal " + phase)
	await barrier("acted_" + phase)
	if mine: s.interact_local(false)
	await check_replay(phase, expected)
func run() -> void :
	var args: = OS.get_cmdline_user_args()
	if args.size() != 3: printerr("Expected role dir port");quit(2);return
	role = args[0];is_host = role == "host";other = "guest" if is_host else "host";dir = args[1]
	var port: = int(args[2])
	m = load("res://Main.tscn").instantiate()
	root.add_child(m);m.set_physics_process(false)
	s = m.session
	s.status.connect( func(msg: String): print(role, " net ", msg))
	m.island_audio.cue_played.connect(observed)
	if is_host:
		s.open(true, "127.0.0.1", port, null, false, true, true)
		mark("listening")
	else:
		ck( await wait_for( func(): return seen("listening"), 45000), "host listening")
		s.open(false, "127.0.0.1", port)
	var admitted: = await wait_for( func(): return s.peer != null and s.trade_mode and not s.connecting and s.positions.size() == 2 and m.island_audio.active, 16000)
	ck(admitted, "Main admitted two real peers")
	if not admitted: quit(3);return
	for id in s.positions:
		if int(id) != 1: guest_id = int(id)
	await barrier("ready")
	s.set_physics_process(false)
	var expected: Dictionary = heard.duplicate()
	ck(expected == {&"scoop": 0, &"pour": 0, &"cash_sale": 0}, "join/start snapshot silent")
	var edge: Vector2 = Shore.edge_at_x(Shore.CENTER_X, s.trade_sea_surface_y()) + Vector2(0, 0.12)
	var stage: = 0
	for actor: String in ["guest", "host"]:
		var seat: = 1 if actor == "guest" else 0
		stage += 1
		await act(actor + "_scoop", edge, actor, &"scoop", seat, stage, expected)
		await act(actor + "_pour", S.Balance.TRADE_TANK, actor, &"pour", seat, stage, expected)
		await act(actor + "_sale", S.Balance.TRADE_REGISTER, actor, &"cash_sale", seat, stage, expected)
	ck(s.served_count == 2 and s.tank_units == 0 and s.cargo == [0, 0] and s.ocean_used_ml == 1000, "two real intro transactions / exact water accounting")
	print("COOP AUDIO ", role, " checks=", checks, " errors=", bad, " signals=", heard)
	await barrier("done")
	s.close("");quit(0 if bad == 0 else 1)
