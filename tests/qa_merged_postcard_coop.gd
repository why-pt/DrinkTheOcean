extends SceneTree
# Real ENet peers, current world store, actual filesystem write failure,
# rejoin/resume, and shared exactly-once reward.
const Session = preload("res://network/session.gd")
const Postcard = preload("res://economy/isle_photo_postcard.gd")
const Map = preload("res://gameplay/open_map.gd")
const Token := Session.TradeRules.SUBUNITS_PER_TOKEN
var errors := PackedStringArray()
var notices := PackedStringArray()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var port := int(OS.get_environment("EVREI_TEST_PORT"))
	if port <= 0:
		port = 43741
	var save := Session.WorldStore.new("user://postcard_real_enet_%s" % OS.get_process_id())
	var host := Session.new()
	host.name = "Session"
	root.add_child(host)
	host.set_physics_process(false)
	host.open(true, "127.0.0.1", port, save, false, true, true)
	var remote := Node.new()
	remote.name = "Remote"
	root.add_child(remote)
	set_multiplayer(SceneMultiplayer.new(), remote.get_path())
	var guest := Session.new()
	guest.name = "Session"
	remote.add_child(guest)
	guest.set_physics_process(false)
	guest.postcard_notice.connect(func(message: String): notices.append(message))
	guest.open(false,"127.0.0.1",port)
	_check(await _wait_until(func(): return host.positions.size() == 2 and guest.postcard_is_available()),"wire 24 admission and capability advert")
	if host.positions.size() != 2 or not guest.postcard_is_available():
		_finish()
		return
	var guest_id := guest.multiplayer.get_unique_id()
	host.tokens = 7333
	host.positions[1] = Postcard.STANDS[0]
	host.positions[guest_id] = Postcard.STANDS[1]
	var aim0 := _look(0)
	var aim1 := _look(1)
	for i in 5:
		host.postcard_sample_local(0, aim0)
		await create_timer(0.10).timeout
	for i in 7:
		host.postcard_sample_local(0, aim0)
		guest.postcard_sample_local(1, aim1)
		await create_timer(0.10).timeout
	_check(host.postcard_mask() == 1 and guest.postcard_mask() == 1 and host.tokens == 7333,
		"two simultaneous valid shutters; first photograph alone pays nothing")
	_check(guest.postcard_progress_local(1) > 250, "host returns progress for guest held aim")
	var first := save.load_latest(Session.START_WATER)
	_check(first.get("postcard_mask") == 1 and first.tokens == 7333, "partial postcard persists without payment")

	var failed_path := save._path((save.revision + 1) % 2) + ".tmp"
	_check(DirAccess.make_dir_absolute(failed_path) == OK, "block actual temporary save writer with a fixture directory")
	for i in 8:
		guest.postcard_sample_local(1, aim1)
		await create_timer(0.10).timeout
	_check(not notices.is_empty() and notices[notices.size()-1].contains("не сохранился"), "remote receives failed real disk commit")
	_check(host.postcard_mask() == 1 and guest.postcard_mask() == 1 and host.tokens == 7333
		and save.load_latest(Session.START_WATER).get("postcard_mask") == 1, "failed commit rolls back both exact wallet and mask")
	_check(DirAccess.remove_absolute(failed_path) == OK, "remove fixture write block")
	guest.postcard_release_local()
	await create_timer(0.12).timeout

	# A well-framed vector from the wrong authorized position cannot earn a remote shot.
	host.positions[guest_id] = Vector2.ZERO
	for i in 12:
		guest.postcard_sample_local(1, aim1)
		await create_timer(0.10).timeout
	_check(host.postcard_mask() == 1 and host.tokens == 7333, "position from host, not client-reported stand")
	host.positions[guest_id] = Postcard.STANDS[1]
	for i in 14:
		guest.postcard_sample_local(1, aim1)
		await create_timer(0.10).timeout
	_check(host.postcard_mask() == 3 and guest.postcard_mask() == 3 and host.tokens == 7333 + 6*Token
		and guest.tokens == host.tokens, "accepted guest frame broadcasts one exact payout")
	var final := save.load_latest(Session.START_WATER)
	_check(final.get("version") == 21 and final.get("postcard_mask") == 3 and final.tokens == 7333+6*Token,
		"same modern save contains final mask and wallet")
	guest.close("")
	await _wait_until(func(): return host.positions.size() == 1)
	host.close("")
	host.open(true, "127.0.0.1", int(OS.get_environment("EVREI_TEST_SECOND_PORT")), save,true,false,true)
	guest.open(false,"127.0.0.1",int(OS.get_environment("EVREI_TEST_SECOND_PORT")))
	_check(await _wait_until(func(): return guest.postcard_mask() == 3 and host.positions.size() == 2),
		"real host/guest reconnect restored completed postcard capability and mask")
	guest_id = guest.multiplayer.get_unique_id()
	host.positions[guest_id] = Postcard.STANDS[1]
	for i in 12:
		guest.postcard_sample_local(1, aim1)
		await create_timer(0.10).timeout
	_check(host.tokens == final.tokens and guest.tokens == final.tokens and host.postcard_mask() == 3,
		"reconnected guest cannot repeat the completed reward")
	guest.close("")
	host.close("")
	_finish()

func _look(site: int) -> Vector3:
	var at: Vector2 = Postcard.STANDS[site]
	return (Postcard.target(site)-Postcard.player_eye(at,Map.foot_y(at))).normalized()

func _wait_until(predicate: Callable) -> bool:
	for i in 140:
		if predicate.call():
			return true
		await create_timer(0.02).timeout
	return false

func _check(condition: bool, label: String) -> void:
	if not condition:
		errors.append(label)

func _finish() -> void:
	if errors.is_empty():
		print("PHOTO ENET PASS: two peers, partial save, real save fault rollback, offsite deny, +6 once, reconnect")
	else:
		printerr("PHOTO ENET FAIL: ", errors)
	quit(0 if errors.is_empty() else 1)
