extends SceneTree
## Tests the checked recovery boundary. Refuse to run malformed-record cases on
## a version without the boundary. All fixtures are local transient VISUAL state.
const Session = preload("res://network/session.gd")
var checks:=0
var errors:=0
func _initialize()->void: call_deferred("run")
func ck(ok:bool,what:String)->void:
	checks+=1
	if not ok: errors+=1;printerr("FAIL: ",what)
func run()->void:
	var main=load("res://Main.tscn").instantiate()
	root.add_child(main)
	var s:Session=main.session
	var island=main.trade_island
	if not island.has_method("_valid_buyer_plan"): printerr("SKIP: guarded build required");quit(2);return
	s.open(true,"127.0.0.1",46728,null,false,true,true)
	if not s.peer: printerr("cannot start isolated local test");quit(2);return
	main.set_physics_process(false);s.set_physics_process(false);island.set_process(false)
	s.positions[1]=Session.Balance.TRADE_REGISTER
	s.ocean_used_ml=2500;s.tank_units=2500;s._sync_trade_ocean_preview();s._send_world(false)
	var outgoing=island.waiting[0]
	s.interact_local()
	var incoming=island.waiting[1]
	ck(s.served_count==1 and island.walking_out.has(outgoing),"ordinary E settled before presentation fixture")
	var ledger:=[s.served_count,s.tank_units,s.tokens,s.register_tokens,s.ocean_used_ml]
	var route:=PackedVector2Array([Vector2(1,2),Vector2(2,3)])
	for bad in [null,0.0,{}, {"route":null,"index":0}, {"route":Array(route),"index":0}, {"route":route,"index":-1}, {"route":route,"index":3}, {"route":PackedVector2Array(),"index":0}, {"route":route,"index":0.5}]:
		ck(not island._valid_buyer_plan(bad),"invalid presentation record rejected by the safe boundary")
		island.walking_in[1]=bad
		island.walking_out[outgoing]=bad
		incoming.hide()
		island._process(.01)
		ck(not island.walking_in.has(1) and island.waiting[1]==incoming and incoming.visible,"same incoming actor placed in its paid ticket slot")
		ck(island._buyer_position(incoming).is_equal_approx(island._queue_slot(0)),"recovered incoming actor on the correct ground slot")
		ck(island._valid_buyer_plan(island.walking_out.get(outgoing)),"same departing actor repaired without duplication")
		ck(ledger==[s.served_count,s.tank_units,s.tokens,s.register_tokens,s.ocean_used_ml],"no changes to tickets, money or water")
	ck(island._valid_buyer_plan({"route":route,"index":route.size()}),"end cursor is a valid, completed route")
	for frame in 360:
		island._process(1.0/30)
		if not island.walking_out.has(outgoing): break
	ck(not island.walking_out.has(outgoing) and outgoing.get_parent()==null and outgoing.is_queued_for_deletion(),"repaired actor finished its exit once")
	ck(island.waiting.has(1) and island.waiting[1]==incoming,"following actor still present")
	s.close("");print("CASHIER_ROUTE_GUARD checks=",checks," failures=",errors);quit(0 if errors==0 else 1)
