extends SceneTree
## Public actions with real Main on the host. Fixtures seed an already built line.
## Under a desktop display actions enter via the viewport keyboard path; headless
## runs expressly test the same downstream Session actions, not captured keys or GPU.
const Session = preload("res://network/session.gd")
const Socket := Session.Balance.TRADE_REGISTER
const PORT := 46723
var host: Session
var guest: Session
var main: Node
var native := false
var passes := 0
var errors := 0
var owner: Node
var id := 0
func _initialize() -> void: call_deferred("run")
func ck(ok: bool, msg: String) -> void:
	if ok: passes += 1
	else:
		errors += 1
		printerr("FAIL: ",msg)
func waited(condition: Callable) -> bool:
	for attempt in 150:
		if condition.call(): return true
		await create_timer(.02).timeout
	return false
func key(k: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode=k; e.keycode=k; e.pressed=true; root.push_input(e)
	e=e.duplicate(); e.pressed=false; root.push_input(e)
func flush_from_host() -> void:
	if native: key(KEY_P)
	else: host.market_work_local(int(host.market.built))
func sale_from_host() -> void:
	if native: key(KEY_E)
	else: host.interact_local()
func run() -> void:
	native=DisplayServer.get_name()!="headless"
	main=load("res://Main.tscn").instantiate()
	root.add_child(main)
	host=main.session
	var store:=Session.WorldStore.new("user://pipe_sequence_%d_%d"%[int(Time.get_unix_time_from_system()*1000),OS.get_process_id()])
	host.open(true,"127.0.0.1",PORT,store,false,true)
	if host.peer==null: printerr("Cannot open private host fixture");quit(2);return
	host.set_physics_process(false);main.set_physics_process(false)
	await process_frame
	if native: Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	host.positions[1]=Socket+Vector2(-.3,.81)
	host.market.stall=1;host.market.route=0;host.market.built=4;host.market.filter=1
	host.ocean_used_ml=6000;host.tank_units=6000
	host.market.pressure=40;host._send_world(false)
	var receipt: Node3D=main.trade_island.checkout_dressing._receipt
	var p=main.trade_island.pipeline
	ck(host.trade_mode and main.trade_active and is_instance_valid(p._outlet_wheel),"active Main/pipe/socket")
	var previous:=host.served_count
	sale_from_host()
	ck(host.served_count==previous+1 and receipt.visible,"real cashier sale and physical receipt")
	var ledger:=[host.served_count,host.tank_units,host.tokens,host.register_tokens,host.ocean_used_ml]
	for net in 2:
		if net==1:
			owner=Node.new();owner.name="PeerHarness";root.add_child(owner)
			set_multiplayer(SceneMultiplayer.new(),owner.get_path())
			var mount:=Node.new();mount.name=main.name;owner.add_child(mount)
			guest=Session.new();guest.name=host.name;mount.add_child(guest)
			guest.open(false,"127.0.0.1",PORT)
			if not await waited(func(): return host.positions.size()==2 and guest.trade_mode and not guest.connecting): printerr("Guest not admitted");quit(2);return
			id=guest.multiplayer.get_unique_id();host.positions[id]=host.positions[1];guest.set_physics_process(false)
		for route in [0,1]:
			for pressure in [0,1,24,25,42,59,60,99,100]:
				host.market.route=route;host.market.pressure=pressure;host._send_world(false)
				if net==1: ck(await waited(func(): return guest.market.pressure==pressure and guest.market.route==route),"replica seen baseline")
				var rev_before:=store.revision
				if net==1:
					guest.market_work_local(3)
					await create_timer(.04).timeout
					ck(host.market.pressure==pressure and store.revision==rev_before,"stale work index denied")
					guest.market_work_local(4)
				flush_from_host();flush_from_host()
				if net==1: ck(await waited(func(): return guest.market.pressure==100),"both observe 100%")
				ck(host.market.pressure==100,"host pressure restored")
				ck(store.revision==rev_before+(1 if pressure<100 else 0),"duplicate repairs do not write another save")
				ck(ledger==[host.served_count,host.tank_units,host.tokens,host.register_tokens,host.ocean_used_ml],"water/revenue never double applied")
				if pressure<100:
					ck(p._wheel_motion!=null and p._wheel_motion.is_valid(),"valve animation started")
				# Exercise path progression as each active arrival/exit traverses the old cashier.
				for tick in 8: main.trade_island._process(.04)
				await process_frame
		if net==0:
			# Open cashier's actual exact-pour overlay for the scientist order.
			host.buckets[0]=true;host.trade_tool_tiers[0]=1;host.intro_grant_paid=true;host.served_count=10
			host.arrival_snapshot=Session.BuyerArrivalRules.initial(10);host.arrival_snapshot.version=1
			for candidate in range(1,2000):
				if Session.ScientistRules.target_ml(candidate,10)>0: host.event_seed=candidate;break
			host._clear_gift();host._market_head_wait=0.0;host.market.pressure=22;host._send_world(false)
			if native: key(KEY_T)
			else: main._open_scientist()
			ck(main.scientist_open,"scientist checkout modal active")
			key(KEY_P);key(KEY_E)
			ck(host.market.pressure==22 and host.served_count==10,"modal swallows P and ordinary E")
			key(KEY_ESCAPE)
			ck(not main.scientist_open,"escape closes checkout modal normally")
			ledger=[host.served_count,host.tank_units,host.tokens,host.register_tokens,host.ocean_used_ml]
	guest.close("");host.close("")
	var rev_save:=store.revision # close commits the final durable world by design
	ck(await waited(func(): return not main.trade_active and main.lobby.visible),"disconnect returns live Main to lobby")
	host.open(true,"127.0.0.1",PORT,store,true)
	ck(host.peer!=null and host.market.pressure==100 and store.revision==rev_save,"final flush world reopens unchanged")
	host.close("")
	for copy in 2:
		if FileAccess.file_exists(store._path(copy)): DirAccess.remove_absolute(store._path(copy))
	print("PIPE_SEQUENCE path=",("viewport-key" if native else "headless-session")," passes=",passes," failures=",errors)
	quit(0 if errors==0 else 1)
