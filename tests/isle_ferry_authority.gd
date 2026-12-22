extends SceneTree
const Session = preload("res://network/session.gd")
const Cycle = preload("res://economy/isle_ferry_cycle.gd")
var failures := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func require(check: bool, label: String) -> void:
	if not check:
		failures.append(label)

func wait_for(check: Callable) -> bool:
	for i in 180:
		if check.call():
			return true
		await create_timer(0.02).timeout
	return false

func _run() -> void:
	var host_main = load("res://Main.tscn").instantiate()
	root.add_child(host_main)
	var host: Session = host_main.session
	var port := int(OS.get_environment("GAME_TEST_PORT"))
	if port < 1:
		port = 44165
	host.open(true, "", port, null, false, true)
	host.set_physics_process(false)
	var guest_root := Node.new()
	guest_root.name = "FerryGuest"
	root.add_child(guest_root)
	set_multiplayer(SceneMultiplayer.new(), guest_root.get_path())
	var ghost_main := Node.new()
	ghost_main.name = host_main.name
	guest_root.add_child(ghost_main)
	var guest := Session.new()
	guest.name = "Session"
	ghost_main.add_child(guest)
	guest.open(false, "127.0.0.1", port)
	require(await wait_for(func(): return host.positions.size() == 2 and guest.trade_mode and not guest.connecting), "guest admitted")
	host.tourism.port = 1
	host.tourism.cabins = 2
	host._send_world()
	host._tick_resident_ferry(0.25)
	require(await wait_for(func(): return guest.ferry_cycle.phase == Cycle.APPROACH and guest.ferry_cycle.boat.size() == 1), "passenger manifest arrives on guest before berthing")
	require(host.residents.is_empty() and guest.residents.is_empty(), "does not exist as settled during trip")
	host._tick_resident_ferry(float(host.ferry_cycle.left_ms) / 1000.0)
	require(await wait_for(func(): return guest.ferry_cycle.phase == Cycle.AT_BERTH), "ferry berths")
	require(host.residents.is_empty() and guest.residents.is_empty(), "no instant resident on berth")
	host._tick_resident_ferry(float(Cycle.ALONGSIDE_MS) / 1000.0)
	require(await wait_for(func(): return guest.ferry_cycle.phase == Cycle.UNLOADING and guest.ferry_cycle.checkin.size() == 1), "ticket now in disembark tree")
	require(host.residents.is_empty(), "no resident while walking")
	host._tick_resident_ferry(float(Cycle.WALK_TO_CHECKIN_MS + Cycle.ACCEPT_MS) / 1000.0)
	require(await wait_for(func(): return guest.residents.size() == 1), "settled after walking and check-in")
	require(host.residents.size() == 1 and host.ferry_settled_recent.size() == 1 and host.tank_units == 0 and host.tokens == 0, "settlement does not mint water or money")
	host.resident_ship_level = 1
	host._tick_resident_ferry(float(host.ferry_cycle.left_ms) / 1000.0)
	if host.ferry_cycle.phase == Cycle.TURNAROUND:
		host._tick_resident_ferry(float(host.ferry_cycle.left_ms) / 1000.0)
	require(await wait_for(func(): return guest.ferry_cycle.phase == Cycle.APPROACH and guest.ferry_cycle.boat.size() == 2), "upgraded ferry capacity and next independent trip")
	guest.close("")
	host.close("")
	print("FERRY AUTHORITY: ", "PASS" if failures.is_empty() else failures)
	quit(failures.size())
