extends SceneTree
# Two real ENet peers sharing one deterministic local fixture.
const S=preload("res://network/session.gd")
var checks:=0
var failures:=0
func ck(ok:bool,n:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL: ",n)
func _initialize()->void:run.call_deferred()
func until(pred:Callable)->bool:
	for i in 150:
		if pred.call():return true
		await create_timer(.02).timeout
	return false
func run()->void:
	var h=S.new(); h.name="Session"; root.add_child(h)
	var port:=38600+OS.get_process_id()%8000
	h.open(true,"127.0.0.1",port,null,false,true,true)
	var sub=Node.new();sub.name="Other";root.add_child(sub);set_multiplayer(SceneMultiplayer.new(),sub.get_path())
	var g=S.new();g.name="Session";sub.add_child(g);g.open(false,"127.0.0.1",port)
	ck(await until(func():return not g.connecting and g.positions.size()==2 and h.positions.size()==2 and g.trade_mode),"admission")
	if failures==0:
		# Two accepted hotkeys before *either* authority acknowledgement has
		# returned. This is a quick 0→1 glance, not a crafted network packet.
		h.hand_slot_local(0);h.hand_slot_local(1)
		g.hand_slot_local(0);g.hand_slot_local(1)
		await create_timer(.35).timeout
		ck(h.hand_active_slot(1)==1 and g.hand_active_slot(1)==1,"guest's last actual key wins")
		print("after rapid 0 then 1: host=",h.hand_active_slot(1)," guest=",g.hand_active_slot(1))
		ck(h.hand_active_slot(0)==1 and g.hand_active_slot(0)==1,"host rapid 0 then 1 replicated to guest")
		h.hand_slot_local(1);h.hand_slot_local(0);h.hand_slot_local(1)
		g.hand_slot_local(1);g.hand_slot_local(0);g.hand_slot_local(1)
		await create_timer(.30).timeout
		ck(h.hand_active_slot(0)==1 and h.hand_active_slot(1)==1 and g.hand_active_slot(0)==1 and g.hand_active_slot(1)==1,"1/0/1 simultaneous bursts, both final tools")
		if not failures:
			var guest_id:int=g.multiplayer.get_unique_id()
			var serial:int=h._hand_guest_serial
			g._hand_channel.quick_select.rpc_id(1,0,-1,int(g._hands[1].revision),serial)
			await create_timer(.15).timeout
			ck(h.hand_active_slot(1)==1 and g.hand_active_slot(1)==1,"already-processed serial has no effect")
			g._hand_channel.quick_select.rpc_id(1,0,1,int(g._hands[1].revision),serial+1)
			await create_timer(.15).timeout
			ck(h.hand_active_slot(1)==1,"expected item at key must match")
			var previous:int=g._hands[1].revision
			h.positions[guest_id]=S.Balance.TRADE_SHOP
			h._hand_request(guest_id,5,1,previous)
			ck(await until(func():return g.hand_slots(1)==[0,0,0,0,1]),"binding really changed at workshop")
			g._hand_channel.quick_select.rpc_id(1,0,-1,previous,serial+2)
			await create_timer(.15).timeout
			ck(h.hand_active_slot(1)==5,"outdated bindings reject even a new serial")
			g._hand_channel.request.rpc_id(1,2,1,previous)
			await create_timer(.15).timeout
			ck(h.hand_slots(1)==[0,0,0,0,1],"strict stale assign cannot override later binding")
			g.close("reconnect")
			ck(await until(func():return h.positions.size()==1),"actual left; old serial not used on next connection")
			g.open(false,"127.0.0.1",port)
			ck(await until(func():return not g.connecting and g.positions.size()==2 and g.hand_active_slot(1)==5),"same profile admitted to previous row")
			g.hand_slot_local(0);g.hand_slot_local(5);g.hand_slot_local(0)
			await create_timer(.30).timeout
			ck(h.hand_active_slot(1)==0 and g.hand_active_slot(1)==0 and h._hand_guest_serial==3,"fresh reconnect serial, final desired compass")
	g.close("");h.close("")
	print("RAPID_HOTKEYS checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
