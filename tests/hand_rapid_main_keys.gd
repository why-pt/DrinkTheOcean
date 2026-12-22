extends SceneTree
# Launch with separate host and guest processes (host|guest temporary-dir UDP-port).
# Headless exercises the exact captured Main input handler with real InputEventKeys,
# not the platform device's keyboard. No existing save or user data touched.
const S=preload("res://network/session.gd")
var m
var s:S
var host:=false
var dir:String
var checks:=0
var failed:=0
func _initialize()->void:_run.call_deferred()
func ck(ok:bool,what:String)->void:
	checks+=1
	if not ok:failed+=1;printerr("FAIL: ",what)
func key(n:int,captured:=true,echo:=false)->bool:
	var e:=InputEventKey.new();e.physical_keycode=KEY_0+n;e.keycode=e.physical_keycode;e.pressed=true;e.echo=echo
	return m._dispatch_hand_key(e,captured)
func wait_for(pred:Callable)->bool:
	var end:=Time.get_ticks_msec()+9000
	while Time.get_ticks_msec()<end:
		if pred.call():return true
		await process_frame
	return false
func mark(tag:String)->void:
	var f:=FileAccess.open(dir.path_join(tag),FileAccess.WRITE);f.store_string("1");f.close()
func barrier(tag:String)->void:
	mark(tag+("H" if host else "G"))
	ck(await wait_for(func():return FileAccess.file_exists(dir.path_join(tag+("G" if host else "H")))),"barrier "+tag)
func settled(active:int,phase:String)->void:
	await create_timer(.30).timeout
	ck(s.hand_active_slot(0)==active and s.hand_active_slot(1)==active,"%s: both last real hand keys win (actual %d/%d)"%[phase,s.hand_active_slot(0),s.hand_active_slot(1)])
func _run()->void:
	var a:=OS.get_cmdline_user_args()
	if a.size()!=3:quit(2);return
	host=a[0]=="host";dir=a[1];var port:=int(a[2])
	m=load("res://Main.tscn").instantiate();root.add_child(m);s=m.session
	if host:s.open(true,"127.0.0.1",port,null,false,true,true);mark("listen")
	else:
		ck(await wait_for(func():return FileAccess.file_exists(dir.path_join("listen"))),"host ready")
		s.open(false,"127.0.0.1",port)
	ck(await wait_for(func():return s.trade_mode and not s.connecting and s.positions.size()==2),"two actual players admitted")
	if s.positions.size()!=2:quit(2);return
	m.set_physics_process(false)
	var me:=s.slot(s.multiplayer.get_unique_id())
	await barrier("start")
	s.set_physics_process(false)
	# No game loop or RPC acknowledgement between these two input events.
	ck(key(0) and key(1),"accepted row 0 then row 1 in the same frame")
	await barrier("blink");await settled(1,"rapid 0-1")
	await barrier("again")
	ck(key(1) and key(0) and key(1),"accepted row 1, 0, 1 in the same frame")
	await barrier("burst");await settled(1,"rapid 1-0-1")
	var rev:int=s._hands[me].revision
	for i in 4:key(1)
	await barrier("same");await create_timer(.15).timeout
	ck(s._hands[me].revision==rev,"same-key repeat does not change item or state revision")
	m.session_panel_open=true
	for i in 6:ck(not key(i),"pause menu absorbs slot "+str(i))
	m.session_panel_open=false
	for i in 6:ck(not key(i,false) and not key(i,true,true),"no uncaptured/echo hotkey "+str(i))
	await barrier("menu");await settled(1,"modal/uncaptured/echo")
	ck(s.cargo==[0,0] and s.tank_units==0 and s.ocean_used_ml==0,"no hidden economy effects")
	print("RAPID_MAIN_KEYS ",a[0]," checks=",checks," failures=",failed," display=",DisplayServer.get_name())
	s.close("");quit(0 if failed==0 else 1)
