extends SceneTree

const Map = preload("res://gameplay/open_map.gd")
const Route = preload("res://gameplay/resident_market_route.gd")
const Demand = preload("res://economy/resident_market_demand.gd")
const Harbor = preload("res://gameplay/harbor_obstacles.gd")
const Resort = preload("res://gameplay/resort_obstacles.gd")
const Lots = preload("res://economy/isle_build_lots.gd")
const TIDE := Map.TIDE_FULL+0.12
var errors := 0

func ck(ok: bool,msg: String) -> void:
	if not ok:
		errors += 1
		printerr(msg)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var len_lo := 999.0
	var len_hi := 0.0
	var tested := 0
	for rank in range(2,11):
		var state := {"port":rank,"beach":rank,"cabins":rank}
		var props: Array = Harbor.obstacles({"ad":rank},state)+Resort.obstacles(state,{"statue":rank,"fountain":rank,"tower":rank},rank)
		props.append_array(Lots.movement_shapes([4,3,2]))
		@warning_ignore("integer_division")
		var homes := clampi(rank/2,1,4)
		for id in range(homes):
			var source := Route.home_anchor(id,homes)
			var job := Route.make_plan(id,homes,source,TIDE,props)
			ck(not job.is_empty(),"connected resident %d at rank %d"%[id,rank])
			if job.is_empty():
				for alt in 2:
					var raw := Route._design_route(id,homes,alt)
					for leg in range(1,raw.size()):
						if not Route._validate_leg(raw[leg-1],raw[leg],TIDE,props):
							print("first blocked variant ",alt, raw[leg-1], raw[leg])
							break
				continue
			tested += 1
			len_lo = minf(len_lo,float(job.distance))
			len_hi = maxf(len_hi,float(job.distance))
			for pass_id in 2:
				for _step in 1000:
					Route.advance(job,0.12,TIDE,props)
					if job.arrived or job.blocked:
						break
				ck(job.arrived and not job.blocked and Vector2(job.at).distance_to(Route.APPROACH if pass_id==0 else source)<0.003,
					"walk physically completed at the expected marker/home: %d rank %d dir %d"%[id,rank,pass_id])
				if pass_id==0:
					job = Route.make_return(job,Vector2(job.at))
					if job.is_empty():
						ck(false,"checked route generated physical return")
						break
	var max_state := {"port":10,"beach":10,"cabins":10}
	var max_props := Harbor.obstacles({"ad":10},max_state)+Resort.obstacles(max_state,{"statue":10,"fountain":10,"tower":10},10)+Lots.movement_shapes([4,3,2])
	for id in 30:
		var jittered_home := Route.home_anchor(id,4)
		ck(not Route.make_plan(id,4,jittered_home,TIDE,max_props).is_empty(),"jittered home/rank 10 route for resident %d"%id)
	# Drive a real trip through the demand, route, and existing-order ticket boundary.
	var stitched := Demand.initial()
	Demand.add_settled(stitched,7,9)
	for _i in 3:
		Demand.advance(stitched,60000,false)
	var req := Demand.route_requests(stitched)[0]
	var path := Route.make_plan(int(req.id),4,Route.home_anchor(int(req.id),4),TIDE,max_props)
	ck(not path.is_empty(),"market candidate has an actual path")
	if not path.is_empty():
		ck(Demand.start_route(stitched, int(req.id), int(req.seq),int(path.travel_ms)),"real simulated journey starts")
		for i in 1000:
			Route.advance(path,0.12,TIDE,max_props)
			Demand.advance(stitched,120,false)
			if path.arrived:
				break
			ck(Demand.reserve_next(stitched,9,0,true,true,true).is_empty(),"cannot offer before market approach")
		ck(path.arrived and Demand.arrive_at_market(stitched,int(req.id),int(req.seq),path.at,Route.APPROACH),"actual reached resident is admissible")
		var sale := Demand.reserve_next(stitched,9,1,true,true,true)
		ck(not sale.is_empty() and sale.order==10 and sale.style==9,"one integrated resident at real FIFO tail")
		var checkout_head := Route.TradeBase.QUEUE_HEAD
		var return_job := Route.make_return(path,checkout_head)
		ck(not return_job.is_empty(),"return path can start at the actual head, not only the gate")
		if not return_job.is_empty():
			for i in 1000:
				Route.advance(return_job,0.12,TIDE,max_props)
				if return_job.arrived or return_job.blocked:
					break
			ck(return_job.arrived and not return_job.blocked,"actual checkout-to-home path stays physically clear")
	# Block a corridor newly after planning; the traveller may not skip even after 2 minutes.
	var home := Route.home_anchor(0,4)
	var obstructed := Route.make_plan(0,4,home,TIDE,[])
	ck(not obstructed.is_empty(),"unobstructed test route loaded")
	if not obstructed.is_empty():
		var blocked_at: Vector2 = obstructed.points[1]
		var new_props := [{"center":blocked_at,"half":Vector2(0.7,0.7),"top":3.0}]
		for step in 1500:
			Route.advance(obstructed,0.12,TIDE,new_props)
		ck(not obstructed.arrived and obstructed.blocked,"dynamic blocked path respected indefinitely")
		ck(Route.make_return(obstructed,Route.APPROACH).is_empty(),"would-be client cannot pretend to have walked the full path")
	ck(Route.make_plan(0,4,Route.APPROACH,TIDE,[]).is_empty(),"cannot start a distant path at the ticket counter")
	print("ACTUAL RESIDENT ROUTES: ",tested," home/rank paths and return + 30 jittered origins + integrated ticket; ",roundf(len_lo*100)/100.0,"–",roundf(len_hi*100)/100.0," m; errors ",errors)
	quit(0 if errors==0 else 1)
