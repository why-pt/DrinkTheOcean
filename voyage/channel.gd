extends Node
## A child of Session. No peer can submit amounts, rewards, seats or transforms.
const Routes=preload("res://voyage/routes.gd")
const SAVE_KEY:="sea_freight_v1"
var ledger:=Routes.initial()
var boat:=Routes.HOME
var velocity:=Vector2.ZERO
var heading:=Vector2(0,-1)
var helm:=0
var mate:=0
var waiting_helm:=-1
var waiting_mate:=-1
var sequence:=0
var _rx:=-1
var _clock:=0.0
var _guard:Dictionary={}
var hazard_script:Script
var hazard:Dictionary={}
var s:Node

func _ready()->void:
	s=get_parent()
	if ResourceLoader.exists("res://voyage/hazards.gd"):
		hazard_script=load("res://voyage/hazards.gd")
	reset(null)

func anchor()->Dictionary:
	return {"at":boat,"face":heading,"helm":s.slot(helm) if helm>0 else waiting_helm,"mate":s.slot(mate) if mate>0 else waiting_mate,"hazard":_hazards()}

func rejoin(id:int)->void:
	var seat:int=s.slot(id)
	if helm==0 and waiting_helm==seat:
		helm=id;waiting_helm=-1
	elif mate==0 and waiting_mate==seat:
		mate=id;waiting_mate=-1
	if helm==0 and mate>0:
		helm=mate;mate=0
		waiting_mate=waiting_helm;waiting_helm=-1
	if aboard(id):_place()

func reset(saved:Variant,location:Variant=null)->void:
	ledger=saved.duplicate(true) if Routes.valid(saved) else Routes.initial()
	boat=Routes.HOME;velocity=Vector2.ZERO;heading=Vector2(0,-1)
	helm=0;mate=0;sequence=0;_rx=-1;_clock=0.;_guard.clear()
	hazard=hazard_script.call("initial") if hazard_script!=null else {}
	waiting_helm=-1;waiting_mate=-1
	if Routes.valid_anchor(location):
		boat=location.at;heading=location.face;waiting_helm=location.helm;waiting_mate=location.mate
		if not location.hazard.is_empty():hazard=location.hazard.duplicate(true)

func aboard(id:int)->bool:
	return id>0 and (id==helm or id==mate)

func _board_reach(id:int)->bool:
	if not s.positions.has(id):return false
	var at:=Vector2(s.positions[id])
	return Routes.GANGWAY.has_point(at) and at.distance_to(Routes.BOARD)<1.50 and not s.actor_airborne(id)

func _set_feet(id:int,at:Vector2,y:float)->void:
	s.positions[id]=at
	s.feet_y[id]=y
	s._vertical_speed.erase(id)

func _place()->void:
	var right:=Vector2(-heading.y,heading.x)
	var y:float=s.trade_sea_surface_y()+.36
	if helm>0 and s.positions.has(helm):_set_feet(helm,boat+right*.29-heading*.10,y)
	if mate>0 and s.positions.has(mate):_set_feet(mate,boat-right*.30+heading*.29,y)

func forget(id:int)->void:
	_guard.erase(id)
	if not aboard(id):return
	if id==helm:
		if mate>0:
			helm=mate;mate=0;waiting_mate=s.slot(id)
		else:
			helm=0;waiting_helm=s.slot(id)
	else:
		mate=0;waiting_mate=s.slot(id)
	# Dropping a connection NEVER moves freight and never finishes a return.
	velocity=Vector2.ZERO
	publish()

func _can(id:int)->bool:
	return s.peer!=null and s.multiplayer.is_server() and s.trade_mode and s.positions.has(id) and not s.booth_users.has(s.slot(id))

func local(command:StringName)->void:
	if s.peer==null or s.connecting or not s.trade_mode:return
	if s.multiplayer.is_server():_apply(1,command,int(ledger.ticket),int(ledger.phase))
	else:request.rpc_id(1,command,int(ledger.ticket),int(ledger.phase))

@rpc("any_peer","call_remote","reliable")
func request(command:StringName,ticket:int,phase:int)->void:
	if not multiplayer.is_server():return
	_apply(multiplayer.get_remote_sender_id(),command,ticket,phase)

func _notice(id:int,message:String)->void:
	if id==1:s.status.emit(message)
	else:notice.rpc_id(id,message)

@rpc("authority","call_remote","reliable")
func notice(message:String)->void:
	s.status.emit(message)

func _apply(id:int,cmd:StringName,ticket:int,phase:int)->void:
	if not _can(id) or ledger.ticket!=ticket or ledger.phase!=phase:return
	var now:=Time.get_ticks_msec()
	if now-int(_guard.get(id,-1000))<180:return
	_guard[id]=now
	if cmd==&"bell" or cmd==&"lamp":
		if aboard(id) and hazard_script!=null:
			hazard_script.call("defend",hazard,cmd)
			publish()
		return
	if cmd==&"board":
		if aboard(id):return
		if not _board_reach(id):return
		var remote:=boat.distance_to(Routes.HOME)>Routes.HOME_RADIUS
		if remote and (helm!=0 or mate!=0 or id!=1):return
		# Only the host at the original harbor can rescue an unmanned skiff; the
		# person redeploys, not the cargo. No berth, payment, or route is skipped.
		if helm==0:
			helm=id;waiting_helm=-1
			if waiting_mate==s.slot(id):waiting_mate=-1
		elif mate==0:
			mate=id;waiting_mate=-1
		else:return
		s.directions[id]=Vector2.ZERO
		_place()
		publish()
		return
	if cmd==&"land":
		if not aboard(id) or boat.distance_to(Routes.HOME)>Routes.HOME_RADIUS:return
		if id==helm:
			helm=mate;mate=0;waiting_helm=-1
		else:mate=0;waiting_mate=-1
		velocity=Vector2.ZERO
		if helm==0:boat=Routes.HOME;heading=Vector2(0,-1);waiting_mate=-1
		_set_feet(id,Routes.BOARD, s.OpenMap.foot_y(Routes.BOARD))
		s.directions[id]=Vector2.ZERO
		publish()
		return
	if cmd!=&"trade" and cmd!=&"unload":return
	var at_board:=_board_reach(id) or (aboard(id) and boat.distance_to(Routes.HOME)<=Routes.HOME_RADIUS)
	var proposal:Dictionary
	if cmd==&"unload":
		proposal=Routes.unload(ledger,ticket,phase,boat,at_board,int(s.tank_units),int(s.tank_capacity()),int(s.tokens))
		if proposal.is_empty() and phase==Routes.LOADED and at_board and boat.distance_to(Routes.HOME)<=Routes.HOME_RADIUS:
			_notice(id,"Для возврата груза не хватает места в баке.")
	else:
		proposal=Routes.propose(ledger,ticket,phase,boat,aboard(id),at_board,int(s.tank_units),int(s.tokens),int(s.MAX_TRADE_COUNTER))
	if proposal.is_empty():
		if phase==Routes.ACCEPTED and at_board:_notice(id,"Для заказа не хватает воды в баке: нужно %d л." % (int(Routes.port(ledger).ml)/1000))
		return
	var before:=ledger
	var old_buffer:int=s.market_pipe_ready_ml
	var old_tank:int=s.tank_units
	var old_wallet:int=s.tokens
	ledger=proposal.state
	s.tank_units=int(proposal.tank)
	s.market_pipe_ready_ml=mini(old_buffer,s.tank_units)
	s.tokens=int(proposal.wallet)
	if not s._save_session_world():
		ledger=before;s.tank_units=old_tank;s.tokens=old_wallet;s.market_pipe_ready_ml=old_buffer
		_notice(id,"Рейс не записан: вода и оплата остались без изменений.")
		return
	s._send_world(false)
	publish()

func tick(dt:float)->void:
	if helm==0:return
	var intent:Vector2=s.directions.get(helm,Vector2.ZERO)
	if not intent.is_finite():intent=Vector2.ZERO
	var p:=Routes.port(ledger)
	var sailing:=int(ledger.phase) in [Routes.LOADED,Routes.RETURN] and boat.distance_to(Routes.HOME)>4. and boat.distance_to(p.dock)>4.
	var factor:=1.
	if hazard_script!=null:
		hazard_script.call("advance",hazard,dt,boat,sailing)
		factor=clampf(float(hazard_script.call("speed_scale",hazard)),.4,1.)
	velocity=velocity.move_toward(intent.limit_length()*Routes.SPEED*factor,dt*(4.8 if intent.is_zero_approx() else 3.8))
	if not velocity.is_zero_approx():
		var planned_heading:=heading.rotated(clampf(heading.angle_to(velocity),-2.9*dt,2.9*dt))
		var next:=Routes.travel(boat,velocity,dt,s.trade_sea_surface_y())
		# Retain last safe heading at a pier rather than rotating the bow through it.
		# Away from the two pier rectangles this is exactly the original motion.
		if Routes.berth_pose_clear(boat,planned_heading) and Routes.berth_pose_clear(next,planned_heading):
			heading=planned_heading
		if not Routes.berth_pose_clear(next,heading):next=boat
		if next.is_equal_approx(boat):velocity=Vector2.ZERO
		boat=next
	_place()
	_clock+=dt
	if _clock>=.12:
		_clock=0.
		sequence+=1
		if s.positions.size()>1:motion.rpc(sequence,boat,heading,helm,mate,_hazards())

func _hazards()->Dictionary:
	return hazard_script.call("snapshot",hazard) if hazard_script!=null else {}

func publish()->void:
	sequence+=1
	if s.positions.size()>1:sync.rpc(sequence,ledger,boat,heading,helm,mate,_hazards())
	s.changed.emit()

@rpc("authority","call_remote","reliable")
func sync(serial:int,record:Dictionary,at:Vector2,face:Vector2,driver:int,passenger:int,h:Dictionary)->void:
	if not Routes.valid(record):return
	# Durable state is always reliable. Older reliable transform cannot rewind later motion.
	ledger=record.duplicate(true)
	_update(serial,at,face,driver,passenger,h)
	s.changed.emit()

@rpc("authority","call_remote","unreliable_ordered",2)
func motion(serial:int,at:Vector2,face:Vector2,driver:int,passenger:int,h:Dictionary)->void:
	_update(serial,at,face,driver,passenger,h)

func _update(serial:int,at:Vector2,face:Vector2,driver:int,passenger:int,h:Dictionary)->void:
	if serial<=_rx or not at.is_finite() or not face.is_finite():return
	_rx=serial;boat=at;heading=face;helm=driver;mate=passenger;hazard=h

func hint(id:int)->String:
	var p:=Routes.port(ledger)
	var on_deck:=aboard(id)
	if not on_deck and not _board_reach(id):return ""
	var here:=boat.distance_to(Routes.HOME)<=Routes.HOME_RADIUS
	var distance:=roundi(boat.distance_to(p.dock))
	var message:=""
	match int(ledger.phase):
		Routes.EMPTY:message="B: принять заказ · %s · %d л / %d жет." % [p.name,int(p.ml)/1000,p.pay]
		Routes.ACCEPTED:message="B: перелить из бака в грузовой трюм %d л" % (int(p.ml)/1000) if here else "Вернитесь за грузом на базу"
		Routes.LOADED:message="B: передать груз получателю" if boat.distance_to(p.dock)<=Routes.PORT_RADIUS and on_deck else "%s · %d м · груз %d л" % [p.name,distance,int(ledger.cargo_ml)/1000]
		Routes.RETURN:message="B: завершить рейс у базы" if here else "Обратно к базе · %d м" % roundi(boat.distance_to(Routes.HOME))
	if not here and int(ledger.phase) in [Routes.EMPTY,Routes.ACCEPTED]:message="Вернитесь к грузовому причалу за заказом"
	if here and int(ledger.phase)==Routes.LOADED:message+=" · Backspace: вернуть груз в бак"
	if on_deck:
		var hz:String=String(hazard_script.call("hint",hazard)) if hazard_script!=null and not hazard.is_empty() else ""
		if not hz.is_empty():message+="\n"+hz+" · Z: колокол · X: фонарь"
		return message+"\n"+("WASD: управлять лодкой" if id==helm else "Вы пассажир")+(" · Y: на причал" if here else "")
	if not here:return "Y: вернуться к оставленной лодке" if id==1 and helm==0 and mate==0 else "Лодка в рейсе"
	return message+"\nY: сесть в грузовую лодку"
