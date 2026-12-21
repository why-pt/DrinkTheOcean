extends SceneTree

const Session = preload("res://network/session.gd")
var session := Session.new()
var hosting := false
var age := 0.0
var drank := false
var moved := false
var confirmed := false

func _initialize() -> void:
	hosting = "--host" in OS.get_cmdline_user_args()
	call_deferred("_start")

func _start() -> void:
	session.name = "Session"
	root.add_child(session)
	session.open(hosting, "127.0.0.1", 35467)

func _process(delta: float) -> bool:
	age += delta
	if age > 15:
		printerr("Тайм-аут проверки, остаток ", session.water)
		quit(1)
	if session.positions.size() != 2:
		if hosting and confirmed:
			print("HOST PASS")
			quit()
		return false
	var local_id := session.multiplayer.get_unique_id()
	var pos: Vector2 = session.positions[local_id]
	if not moved:
		var target := -0.65 if hosting else 0.65
		moved = pos.x >= target if hosting else pos.x <= target
		session.move_local(Vector2.ZERO if moved else Vector2.RIGHT * (1 if hosting else -1), delta)
	else:
		session.move_local(Vector2.ZERO, delta)
		if not drank:
			drank = true
			session.interact_local()
	if session.water == Session.START_WATER - 2 and session.tokens == 2 and session.fullness == [1, 1]:
		for id in session.positions:
			if absf(session.positions[id].x) > 0.66:
				return false
		confirmed = true
		if not hosting:
			print("GUEST PASS")
			session.close("")
			quit()
	return false
