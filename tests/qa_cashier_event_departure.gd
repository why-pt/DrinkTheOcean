extends SceneTree
## CHK-EVENT-01. Run via --script using an isolated OS game-data directory.
## Real Main, real trade Session, no save file or changes to the user's world.
## Fixtures select a normal supported child order and its deterministic optional offer.
const Session = preload("res://network/session.gd")
const Rules = preload("res://economy/buyer_event_rules.gd")
const ORDER := 12
func _initialize() -> void: call_deferred("run")
func fail(n:int, note:String)->void:
	printerr("CHK-EVENT-01 FAILED [",n,"]: ",note);quit(n)
func run() -> void:
	var main=load("res://Main.tscn").instantiate()
	root.add_child(main)
	var s:Session=main.session
	var port:=int(OS.get_environment("CHECKOUT_QA_PORT"))
	s.open(true,"127.0.0.1",port if port>0 else 46725,null,false,true)
	if not s.peer: fail(2,"could not start isolated local test");return
	main.set_physics_process(false);s.set_physics_process(false)
	var island=main.trade_island
	# The test explicitly steps just this node so that state can be checked between frames.
	island.set_process(false)
	s.positions[1]=Session.Balance.TRADE_REGISTER
	s.buckets=[true,false];s.trade_tool_tiers[0]=1;s.intro_grant_paid=true
	for candidate in range(1,2000):
		if Rules.event_for_order(candidate,ORDER,8,true)==Rules.EventKind.KID_GIFT:
			s.event_seed=candidate;break
	s.served_count=ORDER;s.arrival_snapshot=Session.BuyerArrivalRules.initial(ORDER);s.arrival_snapshot.version=1
	s.ocean_used_ml=25000;s.tank_units=6000;s._sync_trade_ocean_preview();s._send_world()
	if not island.waiting.has(ORDER): fail(3,"expected child was not visible at the cashier");return
	var actor=island.waiting[ORDER]
	s.interact_local()
	if s.event_kind!=Rules.EventKind.KID_GIFT or s.served_count!=ORDER+1 or island.offer_guest!=actor:
		fail(4,"ordinary paid sale did not produce the child offer");return
	s.decline_gift_local(ORDER)
	if s.event_kind!=Rules.EventKind.NONE or not island.walking_out.has(actor):
		fail(5,"optional prompt dismissal did not release its actor");return
	var departure:Variant=island.walking_out.get(actor)
	print("CHK-EVENT-01 checkout sale/gift dismissed; route record type: ",type_string(typeof(departure)))
	# In the faulty historical version the public transition has queued a float.
	# Fail before stepping the illegal record; a native process crash is unnecessary.
	if not departure is Dictionary:
		fail(6,"expected Dictionary of waypoints, got "+type_string(typeof(departure)));return
	if not departure.get("route") is PackedVector2Array or departure.route.is_empty():
		fail(7,"expected a non-empty path for a leaving customer");return
	for frame in 360:
		island._process(1.0/30.0)
		if not island.walking_out.has(actor): break
	if island.walking_out.has(actor) or actor.get_parent()!=null or not actor.is_queued_for_deletion():
		fail(8,"original actor did not finish leaving");return
	if s.served_count!=ORDER+1 or s.tank_units!=5500:
		fail(9,"playing departure changed the original transaction");return
	s.close("");print("CHK-EVENT-01 PASS: same actor walked out; no duplicate sale");quit()
