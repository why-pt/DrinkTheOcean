extends SceneTree
# Pass seed/modern/downgrade/check to this same external script, using one
# isolated XDG_DATA_HOME shared by old and new processes.
const Session = preload("res://network/session.gd")
const Catalog = preload("res://saves/world_catalog.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var role := args[0]
	var catalog := Catalog.new()
	var a := Session.WorldStore.new(catalog.prefix(0))
	var b := Session.WorldStore.new(catalog.prefix(1))
	var host := Session.new()
	host.name = "Session"
	root.add_child(host)
	host.set_physics_process(false)
	if role == "seed":
		host.open(true,"127.0.0.1",43801,a,false,true,true)
		if host.peer==null or not catalog.save_title(0,"Северная бухта"):
			quit(1)
			return
		host.tokens = 71337
		host.close("")
		var legacy := a.load_latest(Session.START_WATER)
		if int(legacy.version)!=20 or legacy.tokens!=71337:
			quit(2)
			return
		print("Old .6 wrote its actual v20 save and Cyrillic title")
		quit(0)
	elif role == "modern":
		host.open(true,"127.0.0.1",43802,a,true,false,true)
		if host.peer==null or host.call("postcard_mask")!=0 or host.tokens!=71337 or catalog.title(0)!="Северная бухта":
			quit(3)
			return
		var rules = load("res://economy/isle_photo_postcard.gd")
		var map = load("res://gameplay/open_map.gd")
		for site in 2:
			var at: Vector2 = rules.STANDS[site]
			host.positions[1]=at
			var eye: Vector3 = rules.player_eye(at,map.foot_y(at))
			var aim: Vector3 = (Vector3(rules.target(site))-eye).normalized()
			for i in 13:
				host.call("postcard_sample_local",site,aim)
				await create_timer(.10).timeout
		var modern := a.load_latest(Session.START_WATER)
		if modern.get("postcard_mask")!=3 or modern.tokens!=131337 or modern.version!=21:
			printerr("Could not complete modern postcard fixture ", modern.get("postcard_mask"), " tokens=", modern.get("tokens"))
			quit(4)
			return
		host.store = null
		host.close("")
		host.open(true,"127.0.0.1",43803,b,false,true,true)
		if host.peer==null or not catalog.save_title(1,"Новая открытка"):
			quit(5)
			return
		host.close("")
		_stamp(catalog,a,b)
		print("Modern .7 migrated without writing legacy paths and generated two independent v21 copies")
		quit(0)
	elif role == "downgrade":
		host.open(true,"127.0.0.1",43804,a,true,false,true)
		if host.peer==null or host.tokens!=71337:
			quit(6)
			return
		for i in 5:
			host.tokens += 1000
			host._send_world()
		host.close("")
		host.open(true,"127.0.0.1",43805,b,false,true,true)
		if host.peer==null or not catalog.save_title(1,"Отдельный старый мир"):
			quit(7)
			return
		host.close("")
		print("Actual .6 resumed and wrote its older slot to a higher revision; also wrote a title in the same slot number for old storage")
		quit(0)
	elif role == "check":
		var file := FileAccess.open("user://v21_reference",FileAccess.READ)
		var prev = file.get_var() if file else {}
		if _hashes(catalog, a, b) != prev:
			printerr("A downgrade write changed a v21 checkpoint or title")
			quit(8)
			return
		var current := a.load_latest(Session.START_WATER)
		if current.get("postcard_mask")!=3 or current.tokens!=131337 or catalog.title(0)!="Северная бухта" or catalog.title(1)!="Новая открытка":
			quit(9)
			return
		var latest := a._path(current.revision%2)
		var corrupt := current.duplicate(true)
		corrupt.postcard_mask=4
		var out := FileAccess.open(latest,FileAccess.WRITE)
		out.store_var(corrupt)
		out.close()
		var fallback := a.load_latest(Session.START_WATER)
		if fallback.get("version")!=21 or fallback.postcard_mask!=1 or fallback.tokens!=71337 or fallback.revision!=current.revision-1:
			printerr("Did not recover earlier modern pair: ",fallback.get("postcard_mask")," r",fallback.get("revision"))
			quit(10)
			return
		print("DOWNGRADE PASS: older binary wrote newer legacy revisions; v21 credit and titles untouched, corrupt v21 fell back within its own pair")
		quit(0)

func _hashes(catalog: Catalog, a: Session.WorldStore, b: Session.WorldStore) -> Dictionary:
	return {
		"a0":FileAccess.get_sha256(a._path(0)), "a1":FileAccess.get_sha256(a._path(1)),
		"b0":FileAccess.get_sha256(b._path(0)), "b1":FileAccess.get_sha256(b._path(1)),
		"title0":FileAccess.get_sha256(catalog.prefix(0)+".name"),
		"title1":FileAccess.get_sha256(catalog.prefix(1)+".v21.name")
	}

func _stamp(catalog: Catalog, a: Session.WorldStore, b: Session.WorldStore) -> void:
	var out := FileAccess.open("user://v21_reference",FileAccess.WRITE)
	out.store_var(_hashes(catalog,a,b))
	out.close()
