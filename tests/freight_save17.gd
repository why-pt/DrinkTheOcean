extends SceneTree
# Synthetic save generations under throwaway -- never actual worlds.
const R=preload("res://voyage/routes.gd")
const S=preload("res://network/session.gd")
var bad:=0
var checks:=0
var s:S
func ck(pass_:bool,label:String)->void:
	checks+=1
	if not pass_:bad+=1;printerr("FAIL ",label)
func _initialize()->void:_run.call_deferred()
func guard_wait()->void:
	var until:=Time.get_ticks_msec()+230
	while Time.get_ticks_msec()<until:await process_frame

func _run()->void:
	var argv:=OS.get_cmdline_user_args()
	if argv.size()!=2:quit(2);return
	var prefix:String=argv[0]+"/fresh"
	var legacy:String=argv[0]+"/legacy"
	var port:=int(argv[1])
	s=S.new();s.name="Session";root.add_child(s)
	var current:=S.WorldStore.new(prefix)
	s.open(true,"127.0.0.1",port,current,false,true,true)
	ck(s.peer!=null and s.trade_mode,"fresh host")
	s.tank_units=6000;s.ocean_used_ml=6000;s._sync_trade_ocean_preview();s.tokens=17*R.UNIT
	ck(s._save_session_world(),"fresh save")
	var old:=current.load_latest(S.START_WATER)
	ck(not old.is_empty() and old.version==24 and old.sea_freight_v1==R.initial(),"new v24")
	s.close("")
	old.version=22
	old.erase("sea_freight_v1")
	old.erase("freight_berth_v1")
	old.erase(s.Washer.SAVE)
	old.erase(s.Wardrobe.KEY)
	var legacy_bytes:=PackedByteArray()
	for i in 2:
		var file:=FileAccess.open("%s.v22.%d.save"%[legacy,i],FileAccess.WRITE)
		file.store_var(old);file.close()
		var b:=FileAccess.get_file_as_bytes("%s.v22.%d.save"%[legacy,i])
		if i==0:legacy_bytes=b
		else:ck(b==legacy_bytes,"identical legacy fixtures")
	var migrated:=S.WorldStore.new(legacy)
	s.open(true,"127.0.0.1",port,migrated,true,true,true)
	ck(s.peer!=null and s.trade_mode and s.tank_units==6000 and s.tokens==17*R.UNIT and s.ocean_used_ml==6000,"exact v22 resumed")
	var c:=s.freight
	ck(c.ledger==R.initial() and c.boat==R.HOME,"legacy starts empty at berth")
	# Fixture at the real board and not aboard: unreachable offboard requests cannot trade.
	c.local(&"trade")
	ck(c.ledger.phase==R.EMPTY,"cannot accept remotely")
	s.positions[1]=R.BOARD
	await guard_wait()
	c.local(&"trade")
	ck(c.ledger.phase==R.ACCEPTED,"accept at gangway")
	await guard_wait()
	# Force a write failure to an absent synthetic directory. No real save touched.
	var actual_store=s.store
	s.store=S.WorldStore.new(argv[0]+"/absent/subdir/fail")
	c.local(&"trade")
	ck(c.ledger.phase==R.ACCEPTED and s.tank_units==6000 and s.tokens==17*R.UNIT and c.ledger.cargo_ml==0,"transaction rollback on failed save")
	s.store=actual_store
	await guard_wait()
	c.local(&"trade")
	ck(c.ledger.phase==R.LOADED and s.tank_units==3000 and c.ledger.cargo_ml==3000,"real load persists migration")
	ck(FileAccess.file_exists(legacy+".v24.0.save") and FileAccess.file_exists(legacy+".v24.1.save"),"paired migration")
	await guard_wait()
	c.local(&"board")
	ck(c.aboard(1) and c.helm==1,"host boarded")
	# Use known wet checkpoint to test *durable resume state*, rather than simulating route.
	c.boat=R.MOUTH;c.heading=Vector2(0,-1);c._place()
	var hz:Dictionary=c.hazard;c.hazard_script.call("advance",hz,0.2,c.boat,true)
	ck(s._save_session_world(),"save in transit")
	var saved:=migrated.load_latest(S.START_WATER)
	ck(saved.sea_freight_v1.cargo_ml==3000 and saved.freight_berth_v1.at==R.MOUTH and saved.freight_berth_v1.helm==0,"saved in-transit cargo and role")
	s.close("")
	var reopened:=S.WorldStore.new(legacy)
	s.open(true,"127.0.0.1",port,reopened,true,true,true)
	ck(s.peer!=null and c.aboard(1) and c.helm==1 and c.boat==R.MOUTH and c.ledger.cargo_ml==3000 and s.tank_units==3000 and s.tokens==17*R.UNIT and c.hazard==hz,"reopen loaded at sea")
	# Retry the same cargo load (wrong phase) and handoff (wrong island).
	c.local(&"trade")
	ck(c.ledger.phase==R.LOADED and s.tokens==17*R.UNIT,"no handoff at wrong island")
	await guard_wait()
	c.local(&"land")
	ck(c.aboard(1) and c.boat==R.MOUTH,"cannot leave at sea")
	s.close("")
	# Corrupt the newest synthetic copy; fallback to the other v24, never v22.
	var won:=S.WorldStore.new(legacy);var latest:=won.load_latest(S.START_WATER);var newest:="%s.v24.%d.save"%[legacy,int(latest.revision)%2]
	var f:=FileAccess.open(newest,FileAccess.WRITE);f.store_32(123);f.close()
	var after:=won.load_latest(S.START_WATER)
	ck(after.get("version")==24 and int(after.revision)<int(latest.revision),"corrupt newest falls back only to v24")
	for i in 2:ck(FileAccess.get_file_as_bytes("%s.v22.%d.save"%[legacy,i])==legacy_bytes,"legacy unchanged "+str(i))
	print("FREIGHT SAVE ",checks," checks; ",bad," failures")
	quit(1 if bad else 0)
