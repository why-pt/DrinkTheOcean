extends SceneTree

const Session = preload("res://network/session.gd")
const B = Session.Balance
const Map = Session.OpenMap
const Wet = Session.ShoreIntake
var checks: = 0
var fails: = 0
var heard: Dictionary = {}
var s: Session
var m: Node
var a: Node
func _initialize(): call_deferred("go")
func ck(ok: bool, msg: String) -> void :
	checks += 1
	if not ok: fails += 1;printerr("FAIL ", msg)
func count(e: StringName) -> int: return int(heard.get(e, 0))
func at(pos: Vector2) -> void :
	s.positions[1] = pos;s.feet_y[1] = Map.foot_y(pos);s._vertical_speed.clear();m._refresh()
func go() -> void :
	m = load("res://Main.tscn").instantiate();root.add_child(m);a = m.island_audio;s = m.session
	a.cue_played.connect( func(k: StringName): heard[k] = count(k) + 1)
	ck( not a.active, "lobby must not play environment")
	ck(AudioServer.get_bus_index(&"Ambience") > 0 and AudioServer.get_bus_index(&"SFX") > 0, "buses")
	for k in a.SOURCES: ck(a._streams[k].size() == a.SOURCES[k].size(), "all sounds imported: " + str(k))
	m.game_settings._back.pressed.emit();ck(count(&"menu_press") == 1, "real menu button")
	s.open(true, "127.0.0.1", 43179, null, false, true, true)
	ck(a.active, "host admitted")
	s.set_physics_process(false);m.set_physics_process(false)
	var p = Wet.edge_at_x(Wet.CENTER_X, s._local_water_surface()) + Vector2(0, 0.27)
	at(Session.DRINK_AT);s.interact_local(false);ck(count(&"scoop") == 0, "dry remains silent")
	at(p);s.interact_local(false);s.interact_local(false);ck(s.cargo[0] == 500 and count(&"scoop") == 1, "successful draw only")
	at(B.TradeBase.TANK_FRONT);s.interact_local(false);s.interact_local(false);ck(s.tank_units == 500 and count(&"pour") == 1, "pour exactly once")
	at(B.TRADE_REGISTER);s.interact_local(false);s.interact_local(false);ck(s.served_count == 1 and count(&"cash_sale") == 1, "accepted sale not repeat")
	s.interact_local(true);s.interact_local(true);ck(s.register_tokens == 0 and count(&"cash_collect") == 1, "till empty no coins")
	at(B.TRADE_SHOP);s.purchase_local("bucket", 0);ck(count(&"shop_purchase") == 0, "failed purchase no effect")
	s.tokens = 620;s._send_world(false);ck(count(&"shop_purchase") == 0, "wallet correction not purchase");s.tokens = 16 * Session.TradeRules.SUBUNITS_PER_TOKEN;s._send_world(false);s.purchase_local("bucket", 0);s.purchase_local("bucket", 0);ck(count(&"shop_purchase") == 1 and s.trade_tool_tier(0) == 1, "confirmed bucket")
	s.hand_slot_local(0);s.hand_slot_local(0);ck(count(&"gear_select") == 1, "hotbar no-op silent")
	s.market.route = 0;s.market.built = 4;s.market.pressure = 24;s._send_world(false);at(s.market_work_position());s.market_work_local(4);s.market_work_local(4);ck(count(&"pipe_flush") == 1 and s.market.pressure == 100, "once for dirty pipe")
	a.observe_ferry({"phase": 2, "trip": 1}, - 0.4);ck(count(&"ferry_moor") == 0, "no moor sound on snapshot load")
	a.observe_ferry({"phase": 1, "trip": 2}, - 0.4);a.observe_ferry({"phase": 2, "trip": 2}, - 0.4);a.observe_ferry({"phase": 2, "trip": 2}, - 0.4);ck(count(&"ferry_moor") == 1, "one moor per berthing")
	var before = heard.duplicate();m._refresh();m._refresh();s._send_world(false);ck(before == heard, "same authority frame silent")
	at(Vector2(4.0, -5.0));a.tick(s, 1, s.positions[1], 0.25, true); var slot: = 16; var tim: = slot * 1800000.0 + 90000 + posmod(slot * 409901, 530000);a._tick_gull(tim - 200.0);a._tick_gull(tim + 200.0);ck(count(&"gull") == 1, "day gull at wharf")
	ck(a._shore != null and a._shore._waves.playing, "real shore bed started")
	s.close("");ck( not a.active and not a._spatial.any( func(v): return v.playing), "stop world voices on exit")
	await create_timer(0.18).timeout
	m.queue_free(); await process_frame; await process_frame; await create_timer(0.2).timeout
	print("AUDIO MAIN ", checks, " checks / ", fails, " failures; emitted ", heard);quit(0 if fails == 0 else 1)
