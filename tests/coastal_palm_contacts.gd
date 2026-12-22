extends SceneTree
## Real Main, mesh origins and the same host locomotion used by solo/co-op.
## Exercise the trunks rather than manually checking the list of obstacle centres.
const Session = preload("res://network/session.gd")
const IslandMap = preload("res://gameplay/open_map.gd")
var failures := PackedStringArray()
var checks := 0

func expect(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures.append(why)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var main := load("res://Main.tscn").instantiate() as Node
	root.add_child(main)
	var s: Session = main.session
	s.open(true, "127.0.0.1", 46388, null, false, true, true)
	if not s.peer or not main.trade_active:
		printerr("Could not start trade world")
		quit(2)
		return
	s.set_physics_process(false)
	main.set_physics_process(false)
	var trunks := 0
	for palm: MeshInstance3D in main.trade_island.palms.get_children():
		var at := Vector2(palm.position.x, palm.position.z)
		var contacts := 0
		# Direct radial approaches plus a control pass just outside the trunk:
		# a blanket block covering the whole grove/crown must fail the control.
		var skims := 0
		for i in 4:
			var toward := Vector2.RIGHT.rotated(i * PI / 2)
			for offset: float in [0.0, 0.53]:
				var side := toward.orthogonal() * offset
				var start := at + side - toward * 0.75
				s.positions[1] = start
				s.feet_y.erase(1)
				s._vertical_speed.erase(1)
				var min_range := 100.0
				for tick in 27:
					s._move_trade_actor(1, toward, 1.0/60, IslandMap.TIDE_FULL)
					min_range = minf(min_range, at.distance_to(s.positions[1]))
				var end: Vector2 = s.positions[1]
				if offset == 0.0:
					if min_range >= 0.22:
						contacts += 1
				elif (end-at-side).dot(toward) > 0.45:
					skims += 1
		expect(contacts == 4, "walked inside real trunk %s; only %s/4 approaches stopped" % [at, contacts])
		expect(skims >= 1, "cannot walk around the outside of trunk %s" % at)
		trunks += 1
	expect(trunks == 17, "fixture did not load the 5 harbour and 12 coast palms")
	s.close("QA")
	main.queue_free()
	await process_frame
	for message in failures: printerr(message)
	print("COASTAL_PALM_CONTACTS trunks=%d checks=%d failures=%d" % [trunks, checks, failures.size()])
	quit(1 if failures.size() else 0)
