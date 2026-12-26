extends SceneTree
## Two real Main/Session processes. Test placement & 3L fixture only at home.
## Control, vessel movement, loading, handoff and payout all use the public RPC.
const R=preload("res://voyage/routes.gd")
const S=preload("res://network/session.gd")
var s:S
var m:Node
var host:=false
var dir:=""
var gid:=0
var total:=0
var bad:=0
func _initialize()->void:_run.call_deferred()
func ck(ok:bool,msg:String)->void:
	total+=1
	if not ok:bad+=1;printerr("FAIL ",msg)
func wait_for(pred:Callable,ms:int=10000)->bool:
	var deadline:=Time.get_ticks_msec()+ms
	while Time.get_ticks_msec()<deadline:
		if pred.call():return true
		await process_frame
	return false
func mark(tag:String)->void:
	var f:=FileAccess.open(dir.path_join(tag),FileAccess.WRITE);f.store_string("1");f.close()
func seen(tag:String)->bool:return FileAccess.file_exists(dir.path_join(tag))
func barrier(tag:String)->void:
	mark(tag+("H" if host else "G"))
	ck(await wait_for(func():return seen(tag+("G" if host else "H"))),"both ready "+tag)
func steer(target:Vector2,host_drives:bool=true)->void:
	var limit:=Time.get_ticks_msec()+37000
	while Time.get_ticks_msec()<limit:
		var dist:=s.freight.boat.distance_to(target)
		if dist<.6:break
		if host==host_drives:
			var dirn:=s.freight.boat.direction_to(target)*clampf(dist/2.,.18,1.)
			s.move_local(dirn,1./60.)
		await physics_frame
	if host==host_drives:s.move_local(Vector2.ZERO,.06)
	ck(s.freight.boat.distance_to(target)<1.15,"actual sail to "+str(target))
	await create_timer(.48).timeout
func _run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=3:quit(2);return
	host=args[0]=="host";dir=args[1];var port:=int(args[2])
	m=load("res://Main.tscn").instantiate();root.add_child(m);m.set_physics_process(false);s=m.session
	if host:
		var save:=S.WorldStore.new(dir.path_join("throwaway"))
		s.open(true,"127.0.0.1",port,save,false,true,true)
		s.tank_units=3000;s.ocean_used_ml=3000;s._sync_trade_ocean_preview();s._send_world()
		mark("host")
	else:
		ck(await wait_for(func():return seen("host")),"host online")
		s.open(false,"127.0.0.1",port)
	ck(await wait_for(func():return s.positions.size()==2 and s.trade_mode and not s.connecting and s.tank_units==3000),"admitted both")
	if s.positions.size()!=2:quit(3);return
	for id in s.positions:
		if id!=1:gid=id
	if host:
		s.positions[1]=R.BOARD;s.positions[gid]=R.BOARD+Vector2(.20,0)
	ck(await wait_for(func():return Vector2(s.positions.get(gid,Vector2.INF)).distance_to(R.BOARD)<.5),"both at board")
	if not host:s.freight.local(&"trade")
	ck(await wait_for(func():return s.freight.ledger.phase==R.ACCEPTED),"guest accepted actual order")
	await create_timer(.25).timeout
	if host:s.freight.local(&"trade")
	ck(await wait_for(func():return s.freight.ledger.cargo_ml==3000 and s.tank_units==0),"load 3L exactly once")
	if host:
		var saved:=s.store.load_latest(S.START_WATER)
		ck(saved.get("sea_freight_v1",{}).get("cargo_ml")==3000 and saved.get("tank_units")==0,"real WorldStore saves one tank+hold transaction")
	await create_timer(.25).timeout
	if host:s.freight.local(&"board")
	ck(await wait_for(func():return s.freight.helm==1),"host at helm")
	if not host:s.freight.local(&"board")
	ck(await wait_for(func():return s.freight.mate==gid),"guest aboard")
	await barrier("ready")
	await steer(R.MOUTH)
	var dest:Vector2=R.port(s.freight.ledger).dock
	await steer(dest)
	await barrier("dock")
	if not host:s.freight.local(&"trade")
	ck(await wait_for(func():return s.freight.ledger.phase==R.RETURN and s.tokens==13*R.UNIT and s.freight.ledger.cargo_ml==0),"actual guest delivers on correct island")
	if not host:s.freight.request.rpc_id(1,&"trade",1,R.LOADED)
	await create_timer(.25).timeout
	ck(s.tokens==13*R.UNIT and s.tank_units==0,"stale delivery cannot pay twice")
	if not host:s.close("")
	if host:
		ck(await wait_for(func():return s.positions.size()==1),"disconnected")
		ck(s.freight.boat.distance_to(dest)<1.5,"reconnect does not move cargo/boat")
		mark("offline")
	else:
		ck(await wait_for(func():return seen("offline")),"rejoin after disconnection")
		s.open(false,"127.0.0.1",port)
	ck(await wait_for(func():return s.positions.size()==2 and not s.connecting and s.freight.mate>1 and s.tokens==13*R.UNIT and s.freight.ledger.phase==R.RETURN),"reconnect preserved passenger and paid state")
	await barrier("rejoined")
	await steer(R.MOUTH);await steer(R.HOME)
	if host:s.freight.local(&"trade")
	ck(await wait_for(func():return s.freight.ledger.phase==R.EMPTY and s.freight.ledger.ticket==1),"closed loop at home with next offer")
	# Second port: swap at the physical home berth; guest drives actual network input.
	await create_timer(.3).timeout
	if host:s.freight.local(&"land")
	ck(await wait_for(func():return s.freight.helm>1 and s.freight.mate==0),"passenger takes helm")
	if host:
		s.tank_units=6000;s.ocean_used_ml=9000;s._sync_trade_ocean_preview();s._send_world()
		s.freight.local(&"board") # Guard may reject an instantaneous second press; resend after delay below.
	await create_timer(.3).timeout
	if host and s.freight.mate!=1:s.freight.local(&"board")
	ck(await wait_for(func():return s.freight.mate==1 and s.tank_units==6000),"host passenger; six-litre fixture")
	if not host:s.freight.local(&"trade")
	ck(await wait_for(func():return s.freight.ledger.phase==R.ACCEPTED),"guest takes second order")
	await create_timer(.25).timeout
	if not host:s.freight.local(&"trade")
	ck(await wait_for(func():return s.freight.ledger.phase==R.LOADED and s.tank_units==0),"second load")
	await create_timer(.25).timeout
	if host:s.freight.local(&"unload")
	ck(await wait_for(func():return s.freight.ledger.phase==R.ACCEPTED and s.tank_units==6000 and s.freight.ledger.cargo_ml==0),"home return restores all tank water")
	await create_timer(.25).timeout
	if host:s.freight.local(&"trade")
	ck(await wait_for(func():return s.freight.ledger.phase==R.LOADED and s.tank_units==0),"reload once")
	await barrier("second_ready")
	await steer(R.MOUTH,false);await steer(R.port(s.freight.ledger).dock,false)
	await barrier("second_dock")
	if host:s.freight.local(&"trade")
	ck(await wait_for(func():return s.freight.ledger.phase==R.RETURN and s.tokens==41*R.UNIT and s.ocean_used_ml==9000),"second order, real guest steering, exact payout and depletion")
	await steer(R.MOUTH,false);await steer(R.HOME,false)
	if not host:s.freight.local(&"trade")
	ck(await wait_for(func():return s.freight.ledger.phase==R.EMPTY and s.freight.ledger.ticket==2),"second trip closed")
	await barrier("done")
	print("FREIGHT ENET ",args[0]," checks=",total," failures=",bad)
	s.close("");quit(0 if bad==0 else 1)
