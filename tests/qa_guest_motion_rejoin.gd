extends SceneTree
# Two actual Godot processes sharing only ready/done marker files in a private temp dir.
const S = preload("res://network/session.gd")
var s: S
var host := false
var port := 39642
var dir: String
var failed := false
func _initialize() -> void:
	_run.call_deferred()
func ck(v: bool, label: String) -> void:
	if not v:
		failed = true
		printerr("CHECK FAIL ", label)
func mark(tag: String) -> void:
	var f := FileAccess.open(dir.path_join(tag),FileAccess.WRITE)
	f.store_string("1")
	f.close()
func seen(tag: String) -> bool:
	return FileAccess.file_exists(dir.path_join(tag))
func until(pred: Callable, sec: float=12.) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec()-start < sec*1000:
		if pred.call():
			return true
		await process_frame
	return false
func stage_jobs(count: int) -> void:
	# A snapshot-load fixture: up to seven heading to market; the rest are
	# walking home. Both types of track are simulated and published by Session.
	s.tourism.cabins=10
	s.tourism.port=10
	s.buckets[0]=true
	s._resident_jobs.clear()
	s._resident_demand = S.ResidentDemand.initial()
	s.residents.clear()
	for i in count:
		s.residents.append(i%10)
	S.ResidentDemand.sync_settled_styles(s._resident_demand,s.residents)
	var at := S.ResidentRoute.APPROACH
	for i in count:
		var returning := i>=7
		var point := at + Vector2(0,0.005*i)
		var stage := S.ResidentDemand.Stage.RETURNING if returning else S.ResidentDemand.Stage.WALKING
		if i==0:
			stage=S.ResidentDemand.Stage.READY
		elif i==1:
			stage=S.ResidentDemand.Stage.QUEUED
			s._resident_demand.residents[i].order=s.served_count
		s._resident_demand.residents[i].stage=stage
		s._resident_demand.residents[i].travel_ms=20000
		var path := {"points":PackedVector2Array([point,point+Vector2(1.65,-0.5)]),"index":1,"at":point,"distance":2.,"travel_ms":20000,"via":0,"arrived":false,"blocked":false}
		s._resident_jobs[i]={"path":path,"at":point,"angle":0.0,"seq":0,"return":returning,"blocked_s":0.0,"holding":-1}
	s._host_update_market_snapshot()
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	host=args[0]=="host"
	dir=args[1]
	port=int(args[2])
	var main=load("res://Main.tscn").instantiate()
	root.add_child(main)
	s=main.session
	var old_id=0
	var cycles:=clampi(int(OS.get_environment("EVREI_MOTION_QA_CYCLES")),3,20)
	var mode:=OS.get_environment("EVREI_MOTION_QA_MODE")
	var cap=s.get_node_or_null("IslandResidentMarket/CompactMotion1")
	if host:
		s.open(true,"127.0.0.1",port,null,false,true,true)
		mark("host")
	else:
		ck(await until(func():return seen("host")),"host ready")
	for iter in cycles:
		if not host:
			s.open(false,"127.0.0.1",port)
		var admitted := await until(func():return s.positions.size()==2 and s.trade_mode and not s.connecting)
		ck(admitted,"admitted %d"%iter)
		if not admitted: break
		if not host:
			mark("admitted%d"%iter)
		if host:
			ck(await until(func():return seen("admitted%d"%iter)),"guest received position")
			s.set_physics_process(false)
			var ids:=s.positions.keys()
			var id:int=ids[1] if ids[0]==1 else ids[0]
			ck(id!=old_id,"fresh peer ID at reconnect")
			old_id=id
			if mode=="compact":
				ck(cap!=null and await until(func():return cap.subscriber==id),"new host negotiated only current guest")
			elif mode=="legacy" and cap!=null:
				ck(cap.subscriber==0,"legacy guest not opted into new transport")
			stage_jobs(12 if iter%3!=2 else 30)
			var target_count:=s.residents.size()
			s._send_world(false)
			# Wait for the reliable baseline; verify an independent movement pulse then arrives.
			ck(await until(func():return seen("base%d"%iter)),"guest got baseline")
			for j in 3:
				s._tick_resident_market(.12)
				await create_timer(.11).timeout
			ck(s.resident_market_tracks.size()==target_count,"all host tracks stay active")
			ck(await until(func():return seen("received%d"%iter)),"real RPC got to guest")
			ck(await until(func():return s.positions.size()==1),"guest left")
			ck(not s.directions.has(id) and not s.feet_y.has(id) and not s._vertical_speed.has(id),"stale actor removed")
			if cap!=null:
				ck(cap.subscriber==0,"disconnected subscriber cleared before reuse")
			s.set_physics_process(true)
			mark("left%d"%iter)
		else:
			if mode=="compact":
				ck(cap!=null and cap.requested,"new guest received offer")
			elif mode=="legacy" and cap!=null:
				ck(not cap.requested,"legacy host sends no capability")
			var target_count:=12 if iter%3!=2 else 30
			ck(await until(func():return s.resident_market_tracks.size()==target_count),"reliable baseline count")
			var seen_motion:=[false]
			var got:=func():seen_motion[0]=true
			s.resident_market_changed.connect(got)
			mark("base%d"%iter)
			ck(await until(func():return seen_motion[0]),"unreliable motion received")
			s.resident_market_changed.disconnect(got)
			ck(s.resident_market_tracks.size()==target_count,"lossless resident count")
			for id in target_count:
				var entry:Dictionary=s.resident_market_tracks.get(id,{})
				ck(entry.get("at",Vector2.INF).is_finite(),"finite position")
				ck(entry.get("stage",0)==(3 if id>=7 else (2 if id<2 else 1)),"correct NPC phase")
				ck(entry.get("queued",null)==(id==1),"correct waiting/queued distinction")
				ck(is_finite(float(entry.get("heading",INF))),"preserved heading")
			mark("received%d"%iter)
			await create_timer(.20).timeout
			s.close("")
			if cap!=null:
				ck(not cap.requested,"guest cleared capability for next host")
			ck(await until(func():return seen("left%d"%iter)),"host ready for rejoin")
	print("RESIDENT COOP REJOIN ",args[0]," cycles=",cycles," ", "FAIL" if failed else "PASS")
	if s.peer!=null:
		s.close("")
	quit(1 if failed else 0)
