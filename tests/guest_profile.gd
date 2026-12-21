extends SceneTree

const Session = preload("res://network/session.gd")
var session := Session.new()
var mode := ""
var saw_guest := false
var age := 0.0
var last_status := ""

func _initialize() -> void:
	mode = OS.get_cmdline_user_args()[0]
	call_deferred("_start")

func _start() -> void:
	session.name = "Session"
	root.add_child(session)
	session.status.connect(func(value): last_status = value)
	var host := mode in ["new", "resume"]
	var store := Session.WorldStore.new("user://profile_test") if host else null
	session.open(host, "127.0.0.1", 35470, store, mode == "resume")

func _process(delta: float) -> bool:
	age += delta
	if age > 30:
		printerr("Тайм-аут ", mode, ": ", last_status)
		quit(1)
	elif mode == "foreign" and session.peer == null and last_status.contains("другим профилем"):
		print("FOREIGN PROFILE REJECTED")
		quit()
	elif session.positions.size() == 2:
		saw_guest = true
		if mode == "first" and session.fullness[1] == 0:
			session.interact_local()
		if mode in ["first", "return"] and session.fullness[1] == 1 and session.tokens == 1 and session.water == 999:
			print("GUEST PASS ", mode)
			session.close("")
			quit()
	elif saw_guest and mode in ["new", "resume"]:
		session.close("")
		print("HOST PASS ", mode)
		quit()
	return false
