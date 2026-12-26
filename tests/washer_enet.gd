extends SceneTree
## Two real ENet peers with different multiplayer roots in an isolated test project.
## Only positioning/time and initial stock are fixtures. The receiving host always
## uses the game's own washer_receive/pay_pulse and original WorldStore commit path.
const S = preload("res://network/session.gd")
const W = preload("res://gameplay/washer/washer_state.gd")
const Base = preload("res://gameplay/trade_base_layout.gd")
const Land = preload("res://gameplay/open_map.gd")
var bad := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func ck(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		printerr("FAIL ", label)

func until(pred: Callable) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 6000:
		if pred.call(): return true
		await create_timer(.02).timeout
	return false

func run() -> void:
	if not String(ProjectSettings.get_setting("application/config/name","")).begins_with("DTO_WashQA_"):
		printerr("Refusing to run networking or touch a profile outside an isolated QA project copy.")
		quit(2)
		return
	var port := int(OS.get_environment("EVREI_TEST_PORT"))
	if port<=0: port=43817
	var store := S.WorldStore.new("user://washer_test_%d" % OS.get_process_id())
	var h := S.new();h.name="Session";root.add_child(h);h.set_physics_process(false)
	h.open(true,"127.0.0.1",port,store,false,true,true)
	var island2:=Node.new();island2.name="Other";root.add_child(island2)
	set_multiplayer(SceneMultiplayer.new(),island2.get_path())
	var g:=S.new();g.name="Session";island2.add_child(g);g.set_physics_process(false)
	g.open(false,"127.0.0.1",port)
	ck(await until(func():return h.positions.size()==2 and g.washer_available()),"peer admits optional feature")
	if bad: g.close("");h.close("");quit(1);return
	var id:=g.multiplayer.get_unique_id()
	h._change_trade_ocean_used(6000)
	h.tank_units=6000;h.market_pipe_ready_ml=6000
	h.positions[1]=W.STATION+Vector2(-1.0,.38)
	h.positions[id]=W.STATION+Vector2(-.8,.46)
	var quota:=h.trade_quote_ml()
	var look0:=_aim(h.positions[1]);var look1:=_aim(h.positions[id])
	var ledger:=h.ocean_used_ml
	var wallet:=h.tokens
	# Shortcut the initial grace and progression, not the event acceptance or landing.
	h.washer.tick_host(181.0)
	ck(h.washer.consider_gull(7,5,43200000.0) and h.washer.tick_host(2.65),"daytime flyover stains register")
	h._send_world()
	ck(await until(func():return g.washer.layers==3),"guest sees same dirt")
	var before:=h.washer.serial
	g.washer_trigger_local(-look1)
	await create_timer(.15).timeout
	ck(h.tank_units==6000 and h.washer.serial==before,"opposite aim rejected")
	g.washer_trigger_local(look1)
	ck(await until(func():return g.washer.layers==2),"guest trigger / effect replicated")
	h.washer_receive(1,before,look0)
	h.washer_trigger_local(look0)
	ck(h.tank_units==5970 and h.washer.owner==1 and h.market_pipe_ready_ml<=h.tank_units,"duplicate and concurrent start cost exactly 30 mL")
	h.washer.tick_host(.5)
	h.washer_trigger_local(look0)
	ck(await until(func():return g.washer.layers==1 and g.tank_units==5940 and g.washer.owner==0),"guest sees host action")
	var saved:=store.load_latest(S.START_WATER)
	ck(saved.get(W.SAVE,[0,0])[0]==1 and saved.get("tank_units",-1)==5940,"partial mark and paid water saved together")
	h.washer.tick_host(.5)
	h.positions[id]=W.STATION+Vector2(7,0)
	g.washer_trigger_local(look1)
	await create_timer(.18).timeout
	ck(h.tank_units==5940 and h.washer.layers==1,"out-of-range remote cannot debit")
	h.washer_trigger_local(look0)
	ck(await until(func():return g.washer.layers==0 and g.tank_units==5910),"exact total paid both peers")
	ck(h.trade_quote_ml()==quota and h.tokens==wallet and h.ocean_used_ml==ledger and g.ocean_used_ml==ledger,"no price, wallet or ocean side effects")
	g.close("");h.close("")
	h.open(true,"127.0.0.1",port+1,store,true,true,true)
	ck(h.tank_units==5910 and h.washer.layers==0 and h.washer.fx_left==0.0,"session restore no second debit")
	h.close("")
	var old := store.load_latest(S.START_WATER).duplicate(true)
	old.erase(W.SAVE)
	old.version = 22
	var legacy_store := S.WorldStore.new("user://washer_old_test_%d" % OS.get_process_id())
	var mirror_file := FileAccess.open(legacy_store._v22_path(0),FileAccess.WRITE)
	if mirror_file != null:
		mirror_file.store_var(old)
		mirror_file.close()
	ck(legacy_store.load_latest(S.START_WATER).get("tank_units",-1)==5910, "pre-washer v22 slot loads")
	h.open(true,"127.0.0.1",port+2,legacy_store,true,true,true)
	ck(h.tank_units==5910 and h.washer.layers==0 and h.washer.rest_left==W.START_GRACE, "pre-washer migration never charges or spawns an old stain")
	h.close("")
	print("WASHER ENET ",checks-bad,"/",checks)
	quit(1 if bad else 0)

func _aim(at: Vector2) -> Vector3:
	var t:=Vector3(Base.CHECKOUT_FRAME.x-.2, Land.ground_y(Base.CHECKOUT_FRAME)+.83, Base.CHECKOUT_FRAME.y+.49)
	return Vector3(at.x,Land.foot_y(at)+1.65,at.y).direction_to(t)
