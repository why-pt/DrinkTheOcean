extends SceneTree
# Run two Godot processes, using one shared EMPTY temporary barrier directory.
# Arguments: host|guest directory loopback_port match|mismatch.
# Direct ENet and production menu use the same handshake. No external service.
const S=preload("res://network/session.gd")
var s:S;var host:bool;var dir:String;var expect_match:bool
var statuses:Array[String]=[];var failures:=0
func _initialize()->void:_run.call_deferred()
func ck(v:bool,msg:String)->void:
	if not v:
		failures+=1
		printerr("FAIL ",msg)
func wait(pred:Callable,ms:int=12000)->bool:
	var deadline:=Time.get_ticks_msec()+ms
	while Time.get_ticks_msec()<deadline:
		if pred.call():return true
		await process_frame
	return false
func mark(tag:String)->void:
	var f:=FileAccess.open(dir.path_join(tag),FileAccess.WRITE)
	f.store_string("1");f.close()
func seen(tag:String)->bool:return FileAccess.file_exists(dir.path_join(tag))
func _run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=4:printerr("Expected role dir port match|mismatch.");quit(2);return
	host=args[0]=="host";dir=args[1];expect_match=args[3]=="match"
	var port:=int(args[2])
	var main=load("res://Main.tscn").instantiate()
	root.add_child(main);s=main.session
	s.status.connect(func(v:String):statuses.append(v))
	if host:
		s.open(true,"127.0.0.1",port,null,false,true,true)
		ck(s.peer!=null,"host listening")
		mark("listening")
	else:
		ck(await wait(func():return seen("listening")),"host ready")
		s.open(false,"127.0.0.1",port)
	if expect_match:
		ck(await wait(func():return s.trade_mode and not s.connecting and s.positions.size()==2),"real Main admission")
		if s.positions.size()==2:
			var roles:Array=s.positions.keys()
			var other:int=int(roles[1]) if int(roles[0])==1 else int(roles[0])
			var host_start:=Vector2(-3.95,-.35) if S.PROTOCOL>=27 else Vector2(-.55,.35)
			var guest_start:=Vector2(-3.33,-.35) if S.PROTOCOL>=27 else Vector2(.55,.35)
			ck(s.positions[1].distance_to(host_start)<.025 and s.positions[other].distance_to(guest_start)<.025,"two correctly positioned players before movement")
			if not host:mark("spawn_received")
		if host:
			ck(await wait(func():return seen("spawn_received")),"guest sampled both initial positions")
			s.residents.assign([0,5,8,2]);s.tourism.cabins=4;s.tourism.port=2
			s.tank_units=2100
			s.positions[1]=s.Balance.TRADE_REGISTER
			s._send_world(false)
			ck(await wait(func():return seen("guest_done")),"guest synchronized")
		else:
			ck(await wait(func():return s.tank_units==2100 and s.residents==[0,5,8,2] and s.positions.has(1) and s.positions[1].distance_to(s.Balance.TRADE_REGISTER)<.01),"world roster, water and cashier match")
			mark("guest_done")
	else:
		if host:
			ck(await wait(func():return seen("guest_done")),"guest saw explicit rejection")
			ck(s.positions.size()==1 and s.guest_profile.is_empty() and s.peer!=null,"no ghost slot or guest-profile reservation")
		else:
			ck(await wait(func():return s.peer==null and not s.connecting),"incompatible version cleanly dismissed")
			var reason:="Версии игры различаются. Обновите игру на обоих ПК."
			ck(statuses.has(reason) and not main.trade_active,"explicit version mismatch, no world loaded")
			mark("guest_done")
	if host:mark("host_done")
	else:ck(await wait(func():return seen("host_done")),"host remained operational")
	print("WORK ISLAND WIRE ",args[0]," p",S.PROTOCOL," ",args[3]," errors=",failures)
	s.close("");quit(0 if failures==0 else 1)
