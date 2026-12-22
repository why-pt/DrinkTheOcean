extends SceneTree
# Test locally using two actual SceneMultiplayer peers. Override the UDP port with
# GAME_TEST_PORT if this is being run alongside other tests.
const Session = preload("res://network/session.gd")
const Contact = Session.ActorContact
const Map = Session.OpenMap
var errors: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		printerr("FAIL: ", label)

func _wait_until(condition: Callable) -> bool:
	for i in 120:
		if condition.call():
			return true
		await create_timer(.015).timeout
	return false

func _geometry() -> void:
	var wall := {"center":Vector2.ZERO, "half":Vector2(.025,1.3), "top":2.5}
	var p := Contact.solve(Vector2(-2,0), Vector2(2,0), [wall])
	check(p.x < -.204 and p.x > -.207,"4 m sweep cannot tunnel through 5 cm wall")
	p = Contact.solve(Vector2(-1,-1), Vector2(1,.8), [wall])
	check(p.x < -.204 and p.y > .795,"diagonal slides along wall")
	for yaw: float in [-1.12,-.4,.51,1.8]:
		wall.yaw = yaw
		p = Contact.solve(Vector2(-2,0).rotated(-yaw), Vector2(2,0).rotated(-yaw), [wall])
		check(absf(p.rotated(yaw).x+.205)<.002,"rotated obstacle %s"%yaw)
	wall.yaw = 0.0
	p = Contact.solve(Vector2(-.017,0),Vector2(-1.0,0),[wall])
	check(p.x < -.99,"exit construction overlap")
	var a: Dictionary = wall.duplicate()
	var b: Dictionary = wall.duplicate()
	a.center = Vector2(-.215,0); b.center = Vector2(.215,0)
	p = Contact.solve(Vector2(0,-2), Vector2(0,2), [a,b])
	check(p.is_equal_approx(Vector2(0,2)),".38 m clear passage fits .36 m player")
	a.center = Vector2(-.195,0); b.center = Vector2(.195,0)
	p = Contact.solve(Vector2(0,-2), Vector2(0,2), [a,b])
	check(p.y < -1.30 and Contact._distance(p,a)>-.001 and Contact._distance(p,b)>-.001,".34 m passage blocks .36 m player")
	var at := Vector2(-.151,-1.426)
	check(Contact._distance(at,wall) < 0, "rounded corner finite distance")
	var beam := {"center":Vector2.ZERO, "half":Vector2(1,1),"bottom":2.0,"top":2.1}
	check(Contact.ceiling(Vector2.ZERO,[beam],0.0) < .321 and Contact.ceiling(Vector2.ZERO,[beam],0.0) > .319,"beam over player gives .32 m headroom")
	check(Contact.solve(Vector2(-2,0),Vector2(2,0),[beam]).x > 1.99,"walk underneath high beam")
	var world_edge := Vector2(80,100)
	check(not Map.walkable(world_edge),"deep sea remains excluded")

func _jump_physics() -> void:
	var h := Session.new()
	h.trade_mode = true; h.positions[1] = Vector2.ZERO
	h._trade_obstacles()
	var at := Vector2.ZERO
	var ground := Map.foot_y(at)
	h._obstacles = []
	check(h._start_jump(1),"stationary jump starts")
	check(not h._start_jump(84001),"unadmitted peer cannot jump")
	var peak := 0.0
	var ticks := 0
	while h.actor_airborne(1) and ticks < 80:
		h._move_trade_actor(1,Vector2.ZERO,1.0/60,Map.TIDE_FULL)
		peak = maxf(peak,h.actor_foot_y(1)-ground)
		if ticks == 10:
			check(not h._start_jump(1),"airborne press cannot double-jump")
		ticks += 1
	check(peak > .85 and peak < .87 and ticks >= 41 and ticks <= 44, "ground jump ~0.86 m in ~0.70 s")
	check(not h.actor_airborne(1) and is_equal_approx(h.actor_foot_y(1),ground),"lands at original floor and stops")
	h._obstacles = [{"center":at,"half":Vector2(1,1),"bottom":1.95,"top":2.1}]
	check(h._start_jump(1),"jump below overhead beam")
	peak = 0
	for i in 60:
		h._move_trade_actor(1,Vector2.ZERO,1.0/60,Map.TIDE_FULL)
		peak = maxf(peak,h.actor_foot_y(1)-ground)
	check(peak >= .269 and peak < .272 and not h.actor_airborne(1),"head hits underside before natural apex then falls")
	h._obstacles = [{"center":Vector2(.85,0),"half":Vector2(.28,.28),"top":.46}]
	check(h._start_jump(1),"jump toward crate")
	for i in 50:
		h._move_trade_actor(1,Vector2.RIGHT if i < 17 else Vector2.ZERO,1.0/60,Map.TIDE_FULL)
	check(not h.actor_airborne(1) and h.positions[1].x > .6 and absf(h.actor_foot_y(1)-Map.foot_y(h.positions[1])-.46)<.002,"lands on top of .46 m crate, not inside it")
	var began_fall := false
	for i in 60:
		h._move_trade_actor(1,Vector2.RIGHT,1.0/60,Map.TIDE_FULL)
		began_fall = began_fall or h.actor_airborne(1)
	check(began_fall and not h.actor_airborne(1) and not h.feet_y.has(1),"walk off crate and land on ground")
	# Solid tops follow the terrain proxy offset where the pier meets shore.
	# Crossing the ramp must not make a grounded player fall through a top.
	at = Vector2(3.9,-3.22)
	h.positions[1] = at
	h._obstacles = [{"center":Vector2(3.9,-3.42),"half":Vector2(.23,.70),"top":.46}]
	h.feet_y[1] = Map.foot_y(at) + .46
	var stable := true
	for i in 12:
		h._move_trade_actor(1,Vector2.UP,1.0/60,Map.TIDE_FULL)
		stable = stable and not h.actor_airborne(1) and absf(h.actor_foot_y(1)-Map.foot_y(h.positions[1])-.46)<.002
	check(stable,"stays on raised support while crossing steep pier ramp")
	h.trade_mode = false
	check(not h._start_jump(1),"classic has no trade jump")
	h.free()

func _run() -> void:
	_geometry()
	_jump_physics()
	var host := Session.new()
	host.name = "Session"
	root.add_child(host)
	var sub := Node.new()
	sub.name = "Client"; root.add_child(sub)
	set_multiplayer(SceneMultiplayer.new(), sub.get_path())
	var guest := Session.new(); guest.name = "Session"; sub.add_child(guest)
	var port := int(OS.get_environment("GAME_TEST_PORT"))
	if port == 0: port = 35924
	host.open(true, "127.0.0.1", port, null, false, true)
	guest.open(false, "127.0.0.1", port)
	var joined := await _wait_until(func():return host.positions.size()==2 and guest.positions.size()==2 and not guest.connecting and guest.trade_mode)
	check(joined,"real ENet guest admission and first pose")
	if joined:
		var id := guest.multiplayer.get_unique_id()
		host.jump_local(); guest.jump_local()
		var replicated := await _wait_until(func():return host.actor_airborne(id) and guest.actor_airborne(1) and guest.actor_airborne(id) and guest.actor_foot_y(1)-Map.foot_y(guest.positions[1]) > .12 and guest.actor_foot_y(id)-Map.foot_y(guest.positions[id]) > .12)
		check(replicated,"both host jump and guest request replicate heights to remote avatar")
		check(await _wait_until(func():return not host.actor_airborne(1) and not host.actor_airborne(id) and not guest.actor_airborne(1) and not guest.actor_airborne(id) and guest.feet_y.is_empty()),"both replicated poses return to ground")
		host.jump_local()
		guest.jump_local()
		await create_timer(.12).timeout
		guest.close("")
		check(await _wait_until(func():return not host.positions.has(id) and not host.actor_airborne(id) and not host.feet_y.has(id)), "disconnect mid-air retires remote vertical pose")
	guest.close(""); host.close("")
	check(host.feet_y.is_empty() and host._vertical_speed.is_empty(),"close clears all transient jump state")
	print("TRADE PLAYER / CONTACT: %s checks; errors=%s"%[checks,errors])
	quit(0 if errors.is_empty() else 1)
