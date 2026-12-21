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
	session.open(host, "127.0.0.1", 35473)
	if host:
		session.water = 4
		session.tokens = Session.Balance.BUCKET_PRICE

func _process(delta: float) -> bool:
	age += delta
	if age > 12:
		printerr("Тайм-аут доставки воды")
		quit(1)
	elif session.positions.size() == 2:
		if host:
			var guest: int = session.multiplayer.get_peers()[0]
			if not session.buckets[1]:
				session.positions[guest] = Session.Balance.SHOP
			elif session.water == 4 and session.tokens == 0:
				session.positions[guest] = Session.DRINK_AT
			elif session.water == 0 and session.cargo[1] == 4 and session.tokens == 0:
				session.positions[guest] = Session.Balance.DRAIN_INLET
		else:
			session.interact_local(true)
		if session.buckets == [false, true] and session.cargo == [0, 0] and session.tokens == 4 and session.water == 0:
			verified = true
			if not host:
				print("BUCKET GUEST PASS")
				session.close("")
				quit()
	elif verified and host:
		print("BUCKET HOST PASS")
		quit()
	return false
