extends RefCounted
## Pocket compass, local guidance ONLY. No new quest state, movement, input, RPC or save.
## position = final world XZ, waypoint = next useful direction, distance = direct metres.
## satisfied = at an eligible location; it never completes or performs the objective.
const S=preload("res://network/session.gd")
const Base=S.Balance.TradeBase
const Shore=S.ShoreIntake
const First=preload("res://gameplay/first_water_shift.gd")
const North=preload("res://gameplay/north_biomes.gd")
const Far=preload("res://gameplay/far_walk_dressing.gd")
const West=preload("res://gameplay/isle_west_ring.gd")
const Photo=S.Postcard
const Odd=S.OddOrders
const Acts=S.Activities
var _intro:=First.new()
var _coast:=preload("res://gameplay/shore_navigation.gd").new()
var _trails:=AStar2D.new()
var _to_id := -1
var _remaining := {}
# Local compass solver caches only static geometry. No target is saved, replicated
# or entrusted with the user's position; actual action eligibility is in Session.
var _surface := 0.0
var _obstacles: Array = []


func resolve(s:S, slot:int, at:Vector2, selected:StringName=&"")->Dictionary:
	if s==null or s.peer==null or s.connecting or not s.trade_mode or not at.is_finite() or slot<0 or slot>=s.cargo.size():
		return {}
	# Transient invalid spawn/detached camera: do not advertise a made-up bearing.
	if at!=at.clamp(S.OpenMap.VIEW_MIN,S.OpenMap.VIEW_MAX):return {}
	_surface=s.trade_sea_surface_y()
	_obstacles.clear()
	# Narrow queries only test the next local bend; reject distant shapes once
	# per reading, retaining discs/rotated-box circumradii for conservative culling.
	for ob:Dictionary in s._trade_obstacles():
		var extent:float=float(ob.radius) if ob.has("radius") else Vector2(ob.get("half",Vector2.ZERO)).length()
		if Vector2(ob.center).distance_squared_to(at)<=pow(15.25+extent,2):_obstacles.append(ob)
	var quote:=s.trade_quote_ml() if s.trade_queue_visible>0 else 0
	var full_till:=quote>0 and s.register_tokens > s.trade_till_capacity()-s.trade_price_units()
	var sale:=quote>0 and s.tank_units>=quote and not full_till and s.trade_head_ready()
	var pourable:=int(s.cargo[slot])>0 and s.tank_units<s.tank_capacity()
	var key:=selected
	if key==&"" or key==&"auto":
		if s.odd_remaining_ms>0 and not bool(s.odd_orders.timed_done):
			key=&"odd_timed"
		elif s.courier_remaining_ms>0 and s.courier_done<Acts.COURIER_SURVEY_INDICES.size():
			key=&"courier"
		else:
			var first:=_intro.guide(s,slot,at,Vector2.UP,false,sale,pourable,full_till)
			key=StringName(first.get("stage",""))
			if key==&"":
				if pourable:key=&"tank"
				elif sale:key=&"sale"
				elif s.register_tokens>0:key=&"collect"
				elif s.trade_vessel_can_fill(slot):key=&"water"
				elif s.trade_can_recover_guest_water():key=&"recover"
				elif s.trade_queue_visible>0 and s.tank_units>=quote and quote>0:key=&"wait"
				else:return {}
	match key:
		&"water", &"recover":
			return _water(s,slot,at,key,"Мокрая кромка" if key==&"water" else "Вернуть воду напарника")
		&"tank":
			if not pourable: return {}
			var nearby:=at.distance_to(Base.TANK)<=S.Balance.TRADE_INTERACT_RADIUS
			return _result(key,at,Base.TANK_FRONT,"Бак · возьмите сосуд" if nearby and s.trade_holding_compass(slot) else "Бак · перелить воду",nearby)
		&"sale",&"collect",&"wait":
			if (key==&"sale" and not sale) or (key==&"collect" and s.register_tokens<=0) or (key==&"wait" and (quote<=0 or sale)):return {}
			var name_:= "Касса · продать воду" if key==&"sale" else ("Касса · забрать выручку" if key==&"collect" else "Касса · покупатель подходит")
			return _result(key,at,Base.WATER_TO_MARKET.back(),name_,at.distance_to(Base.REGISTER)<=S.Balance.TRADE_INTERACT_RADIUS)
		&"workshop":
			return _result(key,at,Base.TANK_TO_WORKSHOP.back(),"Мастерская",at.distance_to(Base.WORKSHOP)<=S.Balance.TRADE_INTERACT_RADIUS)
		&"pipe":
			if not S.Growth.valid_route(int(s.market.route)) or (s.market_pipe_complete() and int(s.market.pressure)>=100):return {}
			var dest:=s.market_work_position()
			if not dest.is_finite():return {}
			var flush:=s.market_pipe_complete()
			var title:="Промывка труб" if flush else "Труба · секция %d/4" % (int(s.market.built)+1)
			return _result(key,at,dest,title,at.distance_to(dest)<=S.PIPE_TOUCH_RADIUS and (flush or s.tokens>=s.market_work_cost()*S.TradeRules.SUBUNITS_PER_TOKEN))
		&"courier":
			if not s.buckets.has(true) or s.courier_done<0 or s.courier_done>=Acts.COURIER_SURVEY_INDICES.size():return {}
			var active:=s.courier_remaining_ms>0
			var dest:=Acts.courier_destination(s.courier_done) if active else Acts.COURIER_ORIGIN
			var name_:="Посылка: %s"%Acts.DISTRICT_NAMES[Acts.COURIER_SURVEY_INDICES[s.courier_done]] if active else "Курьерская стойка"
			return _result(key,at,dest,name_,at.distance_to(dest)<=Acts.TOUCH_RADIUS)
		&"odd_timed":
			if not s.buckets.has(true) or bool(s.odd_orders.timed_done):return {}
			if s.odd_remaining_ms<=0:return _result(key,at,Odd.BOARD_AT,"Заказ: Уха без рыбы",at.distance_to(Odd.BOARD_AT)<=Odd.BOARD_RADIUS)
			if int(s.cargo[slot])>=Odd.TIMED_TARGET_ML:return _result(key,at,Odd.DELIVERY_AT,"Уха · доставить 3 л",at.distance_to(Odd.DELIVERY_AT)<=Odd.DELIVERY_RADIUS)
			if s.trade_carry_capacity(slot)>=Odd.TIMED_TARGET_ML and s.trade_vessel_can_fill(slot):return _water(s,slot,at,key,"Уха · набрать 3 л")
			var other:=1-slot
			if s.positions.size()>1 and int(s.cargo[other])>=Odd.TIMED_TARGET_ML:
				return _result(key,at,Odd.DELIVERY_AT,"Уха · 3 л у напарника",false)
			if s.trade_carry_capacity(slot)<Odd.TIMED_TARGET_ML:
				return _result(key,at,Base.TANK_TO_WORKSHOP.back(),"Уха · нужна тара на 3 л",at.distance_to(Base.WORKSHOP)<=S.Balance.TRADE_INTERACT_RADIUS)
			if pourable and s.trade_ocean_can_draw():
				return _result(key,at,Base.TANK_FRONT,"Уха · освободите тару у бака",at.distance_to(Base.TANK)<=S.Balance.TRADE_INTERACT_RADIUS)
			return {}
		&"odd_bulk":
			if not s.buckets.has(true) or Odd.bulk_complete(int(s.odd_orders.bulk_ml)):return {}
			if int(s.cargo[slot])<=0:return _water(s,slot,at,key,"Чай · набрать воду")
			return _result(key,at,Odd.BOARD_AT,"Чай · отнести воду",at.distance_to(Odd.BOARD_AT)<=Odd.BOARD_RADIUS)
		&"postcard":
			if not s.postcard_is_available(): return {}
			var near:=-1
			for i in Photo.SITE_COUNT:
				if not Photo.has_shot(s.postcard_mask(),i) and (near<0 or at.distance_squared_to(Photo.STANDS[i])<at.distance_squared_to(Photo.STANDS[near])):near=i
			if near<0:return {}
			return _result(key,at,Photo.STANDS[near],"Фото: %s"%Photo.LABELS[near],Photo.marker_near(at)==near)
		&"survey":
			if not s.buckets.has(true):return {}
			var near:=-1
			for i in Acts.SURVEYS.size():
				if (s.survey_mask & (1<<i))==0 and (near<0 or at.distance_squared_to(Acts.SURVEYS[i])<at.distance_squared_to(Acts.SURVEYS[near])):near=i
			if near<0:return {}
			return _result(key,at,Acts.SURVEYS[near],"Веха: %s"%Acts.DISTRICT_NAMES[near],Acts.survey_index_near(at)==near)
	return {}

func _water(s:S, slot:int, at:Vector2, key:StringName, title:String)->Dictionary:
	if key==&"recover":
		if slot!=0 or not s.trade_can_recover_guest_water():return {}
	elif not s.trade_vessel_can_fill(slot):return {}
	var level:=s.trade_sea_surface_y()
	var actual:=s.trade_intake_probe(at,slot)
	if actual.ok:
		var local_edge:Vector2=actual.edge
		return _result(key,at,local_edge,title+" · возьмите сосуд" if key!=&"recover" and s.trade_holding_compass(slot) else title,true)
	# At the two starting positions the sign and painted path remain a reliable
	# first lesson, not a geographical rule. Outside the yard pick a local bank.
	var beginner:=s.trade_intro_enabled and s.trade_tool_tier(slot)==0 and Base.in_start_base(at)
	if not beginner:
		var best:=_coast.guide(at,level,s.trade_scoop_kit(slot),s._trade_obstacles())
		if not best.is_empty():
			return {"target_key":key,"position":best.position,"waypoint":best.waypoint,"title":title,"distance":at.distance_to(best.position),"satisfied":false}
	var edge:=Shore.edge_at_x(Shore.CENTER_X,level)
	return _result(key,at,edge,title,false,true) if edge.is_finite() else {}

func _result(key:StringName, at:Vector2, dest:Vector2, title:String, here:bool, water:=false)->Dictionary:
	if not dest.is_finite():return {}
	return {"target_key":key,"position":dest,"waypoint":dest if here else _waypoint(at,dest,water),"title":title,"distance":at.distance_to(dest),"satisfied":here}

func _track(chain:Array)->void:
	var last:=-1
	for pt:Vector2 in chain:
		var id:=_trails.get_closest_point(pt)
		if id<0 or pt.distance_squared_to(_trails.get_point_position(id))>.48*.48:
			id=_trails.get_available_point_id();_trails.add_point(id,pt)
		if last>=0 and id!=last and not _trails.are_points_connected(last,id):_trails.connect_points(last,id)
		last=id

func _init_paths()->void:
	for route in [Base.START_TO_SHORE,Base.WATER_TO_TANK,Base.WATER_TO_MARKET,Base.TANK_TO_WORKSHOP,Base.WORKSHOP_TO_BEACON,Base.ARRIVAL_TO_JUNCTION,Base.INLAND_SPUR,Base.COVE_SPUR]:_track(route)
	# Behind the queue, not a shortcut through the cashier counter.
	_track([Base.WATER_TO_MARKET.back(),Vector2(-1.41,6.63),Base.INLAND_SPUR[2]])
	for route in North.PATH_ANCHORS:_track(route)
	for route in Far.paths():_track(route)
	for route in West.paths():_track(route)
	_track([West.WEST_FORK,Vector2(-31.70,47.92)])

func _clear(a:Vector2,b:Vector2)->bool:
	var span:=a.distance_to(b)
	if span>15.0:return false
	var steps:=maxi(1,ceili(span/2.0))
	var v:=a
	for k in range(1,steps+1):
		var next:=a.lerp(b,float(k)/steps)
		if S.OpenMap.walk(v,next,_surface,_obstacles).distance_to(next)>.02:return false
		v=next
	return true

func _waypoint(at:Vector2,dest:Vector2,water:bool)->Vector2:
	if water and absf(at.x-Shore.CENTER_X)<1.50 and at.y<=Shore.NORTH_LIMIT+.45:return dest
	if at.distance_squared_to(dest)<3.15*3.15 and _clear(at,dest):return dest
	if _trails.get_point_count()==0:_init_paths()
	var to:=_trails.get_closest_point(dest)
	if _to_id!=to:
		_remaining.clear();_to_id=to
		for id:int in _trails.get_point_ids():
			var path:=_trails.get_point_path(id,to)
			if path.is_empty():continue
			var length:=0.0
			for i in range(1,path.size()):length+=path[i-1].distance_to(path[i])
			_remaining[id]=length
	var nearby:=_trails.get_closest_point(at)
	var options:Array[Vector3]=[]
	var reach:=maxf(2.4 if at.y<11 else 7.5,at.distance_to(_trails.get_point_position(nearby))+.5)
	for id:int in _remaining:
		var offset:=at.distance_to(_trails.get_point_position(id))
		if offset>reach:continue
		options.append(Vector3(offset+float(_remaining[id]),_remaining[id],id))
	# Shortest reachable continuation, tie-break in favour of forward progress.
	options.sort_custom(func(a:Vector3,b:Vector3)->bool: return a.y<b.y if absf(a.x-b.x)<.035 else a.x<b.x)
	for entry:Vector3 in options:
		var id:=int(entry.z)
		var q:=_trails.get_point_position(id)
		if not _clear(at,q):continue
		if id==to and (at.distance_to(q)<.80 or _clear(at,dest)):return dest
		var ahead:=_trails.get_point_path(id,to)
		if ahead.size()>1:
			var b:=ahead[1];var axis:=b-q
			var along:=(at-q).dot(axis)/axis.length_squared()
			if (at.distance_to(q)<.65 or (along>=0.0 and along<=1.0 and Geometry2D.get_closest_point_to_segment(at,q,b).distance_to(at)<.85)) and _clear(at,b):return b
		return q
	# Off a marked path: a compass can give a bearing, not promise collision-free autopilot.
	return dest
