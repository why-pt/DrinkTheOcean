extends SceneTree

const S = preload("res://network/session.gd")
const Store = preload("res://saves/world_store.gd")
const TOKEN := S.TradeRules.SUBUNITS_PER_TOKEN
var failures: PackedStringArray = []
var host: S
var guest: S
var fixture: Store
var port := 44337

class LegacyGuest extends S:
	func _connected() -> void:
		request_slot.rpc_id(1,23,Profile.local_id())

func _initialize() -> void:
	call_deferred("_run")

func ck(ok: bool,msg: String) -> void:
	if not ok:
		failures.append(msg)
		printerr(msg)

func wait_for(pred: Callable, frames: int=600) -> bool:
	for _i in frames:
		if pred.call():
			return true
		await create_timer(0.005).timeout
	return false

func _run() -> void:
	var p := OS.get_environment("EVREI_TEST_PORT").to_int()
	if p>0:
		port = p
	fixture = Store.new("user://resident_market_session_%d"%OS.get_process_id())
	host = S.new()
	host.name = "Session"
	root.add_child(host)
	host.open(true,"127.0.0.1",port,fixture,false,true,true)
	var remote := Node.new()
	remote.name = "Remote"
	root.add_child(remote)
	set_multiplayer(SceneMultiplayer.new(),remote.get_path())
	guest = S.new()
	guest.name = "Session"
	remote.add_child(guest)
	guest.open(false,"127.0.0.1",port)
	ck(S.PROTOCOL==24 and Store.CURRENT_VERSION==20,"wire and persistent schema stay unchanged")
	var did_join := await wait_for(func(): return host.positions.size()==2 and guest.trade_mode and not guest.connecting)
	ck(did_join,"two real ENet peers admitted")
	if did_join:
		host.set_physics_process(false)
		guest.set_physics_process(false)
		await exercise(guest.multiplayer.get_unique_id())
		await check_legacy_rejection()
	guest.close("")
	host.close("")
	print("RESIDENT MARKET SESSION ", "PASS" if failures.is_empty() else "FAIL", ": ",failures)
	quit(0 if failures.is_empty() else 1)

func exercise(guest_id: int) -> void:
	for order in 4:
		var ml := host.trade_quote_ml()
		var price := host.trade_price_units()
		ck(order!=0 or (ml==500 and price==TOKEN and host.trade_buyer_index()==0),"first scripted drink exact")
		for _x in range(0,ml,500):
			host.positions[1] = S.DRINK_AT
			host.interact_local()
			host.positions[1] = S.Balance.TRADE_TANK
			host.interact_local()
		host.positions[1] = S.Balance.TRADE_REGISTER
		host.interact_local()
		ck(host.served_count==order+1,"actual coconut/tank/checkout sequence %d"%order)
	host.interact_local(true)
	ck(host.tokens==16*TOKEN and host.register_tokens==0 and host.ocean_used_ml==4000,
		"no-residents intro + grant finances first bucket, exactly 4L intake")
	host.positions[1] = S.Balance.SHOP
	host.purchase_local("bucket")
	ck(host.buckets==[true,false] and host.tokens==0,"ordinary bucket buy works without residents")
	host.tokens = 40*TOKEN # staged input for the existing simultaneous purchase check only
	host.positions[guest_id] = S.Balance.SHOP
	host._send_world()
	ck(await wait_for(func(): return guest.tokens==40*TOKEN),"guest sees shared balance")
	guest.purchase_local("tank",0)
	host.purchase_local("tank",0)
	ck(await wait_for(func(): return guest.tank_level==1 and guest.tokens==16*TOKEN),"actual concurrent ENet tank purchases charge once")
	ck(host.tank_level==1 and host.tokens==16*TOKEN,"host charged once too")
	# Obtain one real inhabitant through the visible ferry/check-in path. No
	# resident is inserted by this fixture: the same roster becomes the buyer.
	host.tourism.port = 2
	host.tourism.cabins = 2
	host.tourism.beach = 1
	host.spicy_stall_level = 1
	host.event_seed = 7
	for i in 200:
		host._tick_resident_ferry(0.25)
		if not host.residents.is_empty():
			break
		if i % 30 == 0:
			await process_frame
	ck(host.residents == [7] and host.ferry_settled_recent.size() == 1, "actual ferry manifests, walks and checks in first resident")
	ck(await wait_for(func(): return guest.residents == [7]), "ferry settlement roster synchronizes")
	host.arrival_snapshot.visible = 0
	host.arrival_snapshot.work = 0
	host.tank_units = 3000
	host._send_world()
	var initial_wallet := host.tokens
	var initial_ocean := host.ocean_used_ml
	var clock_sent := false
	for i in 1500:
		host._tick_resident_market(0.12)
		if not host.resident_market_tracks.is_empty() and not clock_sent:
			clock_sent = true
			ck(host.resident_market_tracks[0].stage==S.MARKET_TRACK_OUTBOUND and host.resident_market_tickets.is_empty(),"walker starts grounded without booking an order")
			ck(await wait_for(func(): return guest.resident_market_tracks.has(0)),"actual unreliable movement RPC received")
		if host._resident_demand.residents.get(0,{}).get("stage",-1)==S.ResidentDemand.Stage.READY:
			break
		if i%80==0:
			await process_frame
	ck(host._resident_demand.residents.get(0,{}).get("stage",-1)==S.ResidentDemand.Stage.READY,"actual route reached market approach")
	ck(host.register_tokens==0 and host.tokens==initial_wallet and host.tank_units==3000,"time, weather and walking create no cash/consumption")
	ck(host.resident_market_tickets.is_empty() and Vector2(host.resident_market_tracks[0].at).distance_to(S.ResidentRoute.APPROACH)<0.004,"source only queued after endpoints are checked")
	host._tick_trade_arrival(0.055)
	ck(host.resident_market_tickets.has(4) and host.trade_buyer_index()==7 and host.trade_quote_ml()==2500,"real resident now owns immutable FIFO order four")
	ck(await wait_for(func(): return guest.resident_market_tickets.has(4) and guest.trade_buyer_index()==7 and guest.trade_quote_ml()==2500),"reliable source/style received before world quote")
	ck(not host.trade_head_ready() and not guest.trade_head_ready(),"actual actor must reach head before either peer can serve")
	ck(not host._commit_trade_sale(4,2500,5*TOKEN) and host.tank_units==3000,"early explicit sale request rejects without water")
	var pending_save := fixture.load_latest(S.START_WATER)
	ck(pending_save.get("served_count",-1)==4 and pending_save.arrival_snapshot.visible==0 and pending_save.tank_units==3000,
		"pending resident stripped from saved visible prefix without spending/clearing live queue")
	ck(host.arrival_snapshot.visible==1 and host.resident_market_tickets.has(4),"live resident unaffected by save export")
	for i in 35:
		host._tick_resident_market(0.12)
		host._tick_market(0.12)
		if host.trade_head_ready():
			break
	ck(host.trade_head_ready() and Vector2(host.resident_market_tracks[0].at).distance_to(host._market_queue_slot(0))<=S.MARKET_SLOT_EPS,
		"grounded resident reaches actual head")
	ck(await wait_for(func(): return guest.trade_head_ready()),"client learns physical head readiness")
	host.positions[1] = S.Balance.TRADE_REGISTER
	host.positions[guest_id] = S.Balance.TRADE_REGISTER
	guest.interact_local()
	host.interact_local()
	ck(await wait_for(func(): return guest.served_count==5 and guest.tank_units==500 and guest.register_tokens==5*TOKEN),
		"concurrent real requests sell exactly once on both peers")
	ck(host.served_count==5 and host.tank_units==500 and host.register_tokens==5*TOKEN and host.ocean_used_ml==initial_ocean and host.tokens==initial_wallet,
		"one original tank debit, one till credit, no double ocean subtraction or wallet increment")
	ck(host.resident_market_tickets.is_empty() and host.resident_market_tracks[0].stage==S.MARKET_TRACK_RETURNING,"same resident leaves checkout and returns")
	ck(not host._commit_trade_sale(4,500,TOKEN),"replayed original order rejected")
	guest.close("")
	host.close("")
	host.open(true,"127.0.0.1",port+1,fixture,true,false,true)
	ck(host.peer!=null and host.served_count==5 and host.tank_units==500 and host.register_tokens==5*TOKEN
		and host.residents==[7] and host.resident_market_tickets.is_empty() and host.resident_market_tracks.is_empty(),
		"actual resume preserves payment and population, clears ephemeral trip without duplicating sale")

	check_meal_dwell()

func check_meal_dwell() -> void:
	var where := {"at": S.SpicyFood.STALL_AT}
	host.set_resident_market_position_provider(func(_id: int) -> Vector2: return where.at)
	for _i in 28:
		host._tick_resident_market(0.12)
	var state: Dictionary = host._resident_demand.residents.get(0,{})
	ck(not state.is_empty() and int(state.get("meal_id",-1))==-1,"physically inside kiosk shell cannot fake a meal")
	var clear := Vector2.INF
	for i in 16:
		var probe := S.SpicyFood.STALL_AT + Vector2.RIGHT.rotated(TAU*float(i)/16.0)*1.10
		if host._resident_meal_point_clear(probe):
			clear = probe
			break
	ck(clear.is_finite(),"test stand has a walkable ground observation outside the shell")
	where.at = clear
	for _i in 10:
		host._tick_resident_market(0.12)
	ck(int(state.get("meal_id",-1))==-1,"passing nearby for less than dwell grants no bonus")
	for _i in 18:
		host._tick_resident_market(0.12)
	ck(int(state.get("meal_id",-1))>0,"trusted stationary visit earns exactly one meal")
	var meal_id := int(state.get("meal_id",-1))
	for _i in 30:
		host._tick_resident_market(0.12)
	ck(int(state.get("meal_id",-1))==meal_id,"same visit does not repeatedly raise demand")

func check_legacy_rejection() -> void:
	var old_scope := Node.new()
	old_scope.name = "LegacyRemote"
	root.add_child(old_scope)
	set_multiplayer(SceneMultiplayer.new(),old_scope.get_path())
	var legacy := LegacyGuest.new()
	legacy.name = "Session"
	old_scope.add_child(legacy)
	var denied := {"yes":false}
	legacy.status.connect(func(msg: String):
		if msg.contains("Версии игры различаются"):
			denied.yes = true)
	legacy.open(false,"127.0.0.1",port+1)
	ck(await wait_for(func(): return denied.yes),"actual protocol 23 peer receives explicit version rejection")
	ck(host.positions.size()==1,"old peer never admitted to world")
	legacy.close("")
