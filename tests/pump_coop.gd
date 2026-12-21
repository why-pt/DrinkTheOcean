extends SceneTree

const Session = preload("res://network/session.gd")
var session := Session.new()
var host := false
var age := 0.0
var verified := false

func _initialize() -> void:
	host = "--host" in OS.get_cmdline_user_args()
	call_deferred("_start")

func _start() -> void:
	session.name = "Session"
	root.add_child(session)
	session.open(host, "127.0.0.1", 35472)
	if host:
		session.water = 3
		session.tokens = 2 * Session.Balance.PUMP_PRICE

func _process(delta: float) -> bool:
	age += delta
	if age > 12:
		printerr("Тайм-аут насоса. Остаток ", session.water, ", жетоны ", session.tokens)
		quit(1)
	elif session.positions.size() == 2:
		if host:
			for id in session.positions:
				session.positions[id] = Session.Balance.PUMP_SITE
		session.interact_local()
		if session.water == 0 and session.pump_built and session.tokens == Session.Balance.PUMP_PRICE + 3 and session.fullness == [0, 0]:
			verified = true
			if not host:
				print("PUMP GUEST PASS")
				session.close("")
				quit()
	elif verified and host:
		print("PUMP HOST PASS")
		quit()
	return false
