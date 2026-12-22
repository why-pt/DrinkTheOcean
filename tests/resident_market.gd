extends SceneTree

const Demand = preload("res://economy/resident_market_demand.gd")
const Rules = preload("res://economy/trade_rules.gd")
const SHOP := Vector2(2.5,-1.0)
var errors := 0

func ck(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		printerr(message)

func _initialize() -> void:
	call_deferred("_run")

func one_ready() -> Dictionary:
	var s := Demand.initial()
	ck(Demand.add_settled(s,9,7),"valid settler")
	for _i in 3:
		Demand.advance(s,60000,false)
	var route := Demand.route_requests(s)[0]
	ck(Demand.start_route(s,9,route.seq,20000),"validated route")
	ck(not Demand.arrive_at_market(s,9,route.seq,SHOP,SHOP),"no instant order from elapsed timer spoof")
	Demand.advance(s,20000,false)
	ck(not Demand.arrive_at_market(s,9,route.seq,SHOP+Vector2(2.5,0),SHOP),"elapsed but not physically at stall")
	ck(Demand.arrive_at_market(s,9,route.seq,SHOP+Vector2(0.39,0),SHOP),"within counter radius")
	ck(not Demand.arrive_at_market(s,9,route.seq,SHOP,SHOP),"arrival cannot replay")
	return s

func _run() -> void:
	var sale_units := 0
	var intro_vol := 0
	for order in Rules.INTRO_ROSTER.size():
		var volume: int = Rules.BUYER_VOLUMES_ML[Rules.buyer_index(order,true)]
		sale_units += volume * Rules.PRICE_PER_ML
		intro_vol += volume
	ck(Rules.BUYER_VOLUMES_ML[Rules.buyer_index(0,true)] == 500,"first scripted 0.5 L remains unchanged")
	ck(sale_units + Rules.INTRO_GRANT_UNITS == Rules.TOOL_PRICES[0]*Rules.SUBUNITS_PER_TOKEN and intro_vol == 4000,"scripted visitor chain earns bucket even without any residents")
	var only_ready := one_ready()
	for i in 4:
		ck(Demand.reserve_next(only_ready,i,0,true,true,true).is_empty(),"resident cannot overtake scripted order %d"%i)
	ck(Demand.reserve_next(only_ready,4,0,true,false,true).is_empty(),"gate until bucket")
	ck(Demand.reserve_next(only_ready,4,0,true,true,false).is_empty(),"closed market does not sell")
	ck(Demand.reserve_next(only_ready,4,3,true,true,true).is_empty(),"queue cannot exceed cap")
	var ticket := Demand.reserve_next(only_ready,4,2,true,true,true)
	ck(ticket.order==6 and ticket.id==9 and ticket.style==7,"resident held at FIFO tail with persistent style")
	ck(Demand.ticket_at(only_ready,4).is_empty(),"head was not overwritten")
	ck(Demand.reserve_next(only_ready,4,2,true,true,true).is_empty(),"cannot reserve same ticket twice")
	ck(Demand.finish_committed_sale(only_ready,6,6).is_empty(),"sale does not finish before actual increment")
	ck(not Demand.finish_committed_sale(only_ready,6,7).is_empty(),"authorized committed sale finishes once")
	ck(Demand.finish_committed_sale(only_ready,6,7).is_empty(),"duplicate RPC cannot finish/earn again")
	ck(not Demand.returned_home(only_ready,9,ticket.seq,Vector2(4,4),Vector2.ZERO),"return needs location")
	ck(Demand.returned_home(only_ready,9,ticket.seq,Vector2.ONE*0.1,Vector2.ZERO),"physical return starts next cooldown")
	var empty := Demand.initial()
	Demand.advance(empty,60000,true)
	ck(Demand.route_requests(empty).is_empty() and Demand.reserve_next(empty,99,0,true,true,true).is_empty(),"cadence never invents settlers or tickets")
	ck(not Demand.record_meal(empty,42,1,Demand.Venue.CAFE,10,Vector2.ZERO,Vector2.ZERO),"meal never creates an NPC")
	var calm := Demand.initial()
	var hot := Demand.initial()
	Demand.add_settled(calm,3,2)
	Demand.add_settled(hot,3,2)
	var before := int(calm.residents[3].work)
	Demand.advance(calm,10000,false)
	Demand.advance(hot,10000,true)
	ck(int(calm.residents[3].work)-before==1000000 and int(hot.residents[3].work)-before==1250000,"heat adds exactly 25% resident thirst before cooldown cap")
	ck(not Demand.record_meal(calm,3,4,Demand.Venue.SPICY_KIOSK,10,Vector2(8,2),Vector2.ZERO),"fake kiosk route is rejected")
	ck(Demand.record_meal(calm,3,4,Demand.Venue.SPICY_KIOSK,10,Vector2.ZERO,Vector2.ZERO),"confirmed local meal adds thirst")
	var post_meal := int(calm.residents[3].work)
	ck(not Demand.record_meal(calm,3,4,Demand.Venue.SPICY_KIOSK,10,Vector2.ZERO,Vector2.ZERO),"duplicate meal ignored")
	ck(not Demand.record_meal(calm,3,5,Demand.Venue.CAFE,10,Vector2.ZERO,Vector2.ZERO),"meal cooldown prevents kiosk/plot stacking")
	ck(int(calm.residents[3].work)==post_meal,"ignored meals do not change thirst")
	for base in [80000,105000,135000]:
		for pop in [0,5,15,30]:
			var cold := simulate(pop,base,false,false)
			var warm := simulate(pop,base,true,true)
			ck(cold.sold>0 and warm.sold>0,"baseline stays solvent at population %d"%pop)
			if pop == 0:
				ck(cold.resident==0 and warm.resident==0,"no residents means no resident buyers")
			else:
				ck(cold.resident>0 and warm.resident>0,"real settled buyers reach market")
			print("BASE ",base," POP ",pop," calm ",cold," hot/meal ",warm)
	print("Resident market proof: ","PASS" if errors==0 else "FAIL (%d)"%errors)
	quit(0 if errors==0 else 1)

func simulate(pop: int, base: int, heat: bool, meals: bool) -> Dictionary:
	# 15-minute deterministic sensitivity model, NOT production telemetry.
	# 51–62 s each leg comes from the executed village-to-shore route proof.
	# Baseline + residents share the same 3 places, one 7 s service lane, and tank.
	var s := Demand.initial(base)
	for i in pop:
		Demand.add_settled(s,i,posmod(i*7+3,10))
	var waiting: Array[Dictionary] = []
	var head := 0
	var water := 12000
	var sold_res := 0
	var consumed_ml := 0
	var gathered_ml := 0
	var earnings := 0
	for t in range(1,901):
		var active_heat := heat and t>=75 and posmod(t-75,212)<64
		Demand.advance(s,1000,active_heat)
		for req: Dictionary in Demand.route_requests(s):
			Demand.start_route(s,int(req.id),int(req.seq),51000+posmod(int(req.id)*7,12)*1000)
		for r: Dictionary in s.residents.values():
			var at := int(r.id)
			var dt := int(s.clock)-int(r.since)
			if int(r.stage)==Demand.Stage.WALKING and dt>=int(r.travel_ms):
				Demand.arrive_at_market(s,at,int(r.seq),SHOP,SHOP)
			elif int(r.stage)==Demand.Stage.RETURNING and dt>=51000+posmod(at*7,12)*1000:
				Demand.returned_home(s,at,int(r.seq),Vector2.ZERO,Vector2.ZERO)
			elif meals and int(r.stage)==Demand.Stage.HOME and posmod(t+at*19,113)==0:
				Demand.record_meal(s,at,t,1+at%3,6,SHOP,SHOP)
		# Resident priority at the next vacant tail (not an extra slot).
		var new_ticket := Demand.reserve_next(s,head,waiting.size(),true,t>=48,true)
		if not new_ticket.is_empty():
			waiting.append(new_ticket)
		elif waiting.is_empty() or (waiting.size()<3 and t%4==0):
			var next := head+waiting.size()
			waiting.append({"id":-1,"order":next,"style":Rules.buyer_index(next,true)})
		var add := mini(440,12000-water)
		gathered_ml += add
		water += add
		if waiting.is_empty() or t%7!=0:
			continue
		var sale: Dictionary = waiting[0]
		var ml := int(Rules.BUYER_VOLUMES_ML[int(sale.style)])
		if water<ml:
			continue
		ck(sale.order==head,"full simulation maintains sequential FIFO")
		water -= ml
		consumed_ml += ml
		earnings += ml*Rules.PRICE_PER_ML + (Rules.INTRO_GRANT_UNITS if head==3 else 0)
		head += 1
		waiting.pop_front()
		if not Demand.finish_committed_sale(s,int(sale.order),head).is_empty():
			sold_res += 1
	ck(water==12000+gathered_ml-consumed_ml,"water ledger closes for whole simulation")
	return {"sold":head,"resident":sold_res,"water_l":snappedf(float(consumed_ml)/1000.0,0.01),"gross_tokens":snappedf(float(earnings)/float(Rules.SUBUNITS_PER_TOKEN),0.01)}
