extends SceneTree

const Session = preload("res://network/session.gd")
const Balance = preload("res://economy/balance.gd")
var session := Session.new()
var host := false
var phase := 0
var age := 0.0
var guest_id := 0
var shop_opens_at := 0.0

func _initialize() -> void:
	host = "--host" in OS.get_cmdline_user_args()
	call_deferred("_start")

func _start() -> void:
	session.name = "Session"
	root.add_child(session)
	session.open(host, "127.0.0.1", 35468)
	if host:
		session.tokens = Balance.CUP_PRICE - 2 * Balance.CAPACITY

func _process(delta: float) -> bool:
	age += delta
	if age > 20:
		printerr("Тайм-аут экономики: этап ", phase, ", шкалы ", session.fullness)
		quit(1)
		return false
	if session.positions.size() != 2:
		if host and phase == 5:
			print("ECONOMY HOST PASS")
			quit()
		return false
	# Обе стороны отправляют обычные игровые действия. Хост переставляет
	# персонажей на точки, чтобы тест не зависел от управления камерой.
	match phase:
		0:
			session.interact_local()
			if session.fullness == [Balance.CAPACITY, Balance.CAPACITY]:
				if not _check(session.water == Session.START_WATER - 2 * Balance.CAPACITY and session.tokens == Balance.CUP_PRICE):
					return false
				phase = 1
				if host:
					for id in session.positions:
						if id != 1:
							guest_id = id
					session.positions[1] = Balance.BOOTHS[0]
					session.positions[guest_id] = Balance.BOOTHS[1]
		1:
			session.interact_local()
			if session.booth_users == [0, 1]:
				phase = 2
		2:
			if session.fullness == [0, 0]:
				if not _check(session.water == Session.START_WATER - 2 * Balance.CAPACITY and session.tokens == Balance.CUP_PRICE):
					return false
				phase = 3
				shop_opens_at = age + 0.5
		3:
			if age < shop_opens_at:
				return false
			if host:
				session.positions[1] = Balance.SHOP
				session.positions[guest_id] = Balance.SHOP
			else:
				session.interact_local()
			if session.cups == [false, true] and session.tokens == 0:
				phase = 4
				if host:
					session.interact_local()
					if not _check(session.cups == [false, true] and session.tokens == 0):
						return false
					session.water = 2
					session.positions[guest_id] = Session.DRINK_AT
					session._send_world()
		4:
			if not host:
				session.interact_local()
			if session.water == 0 and session.fullness == [0, 2] and session.tokens == 2:
				phase = 5
		5:
			if not host:
				print("ECONOMY GUEST PASS")
				session.close("")
				quit()
	return false

func _check(condition: bool) -> bool:
	if not condition:
		printerr("Ошибка экономики на этапе ", phase)
		quit(1)
	return condition
