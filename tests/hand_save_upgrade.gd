extends SceneTree
# Cold process runner: .10 PCK writes a legacy data pair in its own empty
# XDG_DATA_HOME. Copy only its three world files to another temp root before
# running the .11 process with 'new'. This is a fixed QA slot, not a real world.
const S=preload("res://network/session.gd")
const Cat=preload("res://saves/world_catalog.gd")
const TITLE:="Тест переноса личных слотов"
var failures:=0
var checks:=0
func ck(ok:bool,what:String)->void:
	checks+=1
	if not ok: failures+=1;printerr("FAIL: ",what)
func _initialize()->void:run.call_deferred()
func run()->void:
	var mode:String=OS.get_cmdline_user_args()[0]
	var m=load("res://Main.tscn").instantiate();root.add_child(m)
	var s=m.session
	m.set_physics_process(false);s.set_physics_process(false)
	var cat=Cat.new()
	var oldbase:String=cat.prefix(0)
	var st=S.WorldStore.new(oldbase)
	for port in m.lobby._ports:port.value=35500+OS.get_process_id()%10000
	if mode=="old":
		ck(not st.occupied(),"refuse overwriting any existing island")
		if failures:quit(1);return
		m.lobby._new_title.text=TITLE;m.lobby._new_title.text_submitted.emit(TITLE)
		s.guest_profile="abcdeffedcba123498760123456789ab"
		s.trade_tool_tiers=[2,1];s.buckets=[true,true];s.scoop_masks=[3,1];s.scoop_equipped=[2,1];s.cargo=[2111,413];s.tokens=456218
		s.tourism={"port":10,"beach":10,"cabins":10};s.resident_ship_level=3
		for i in 2000:
			s._tick_resident_ferry(.125)
			if s.residents.size()>=2 and not s.ferry_cycle.boat.is_empty():break
		s._day_clock.start_host(76432123);s._postcard=s.Postcard.initial(1);s.market={"stall":3,"ad":2,"route":1,"built":4,"filter":2,"pressure":63}
		root.close_requested.emit()
		var old=st.load_latest(s.START_WATER)
		ck(m._close_accepted and old.version==21 and old.cargo==[2111,413] and old.scoop_equipped==[2,1] and old.residents.size()>=2 and not old.ferry_state.boat.is_empty(),"real v21 .10 snapshot written")
	else:
		var old=st.load_latest(s.START_WATER)
		ck(st.occupied() and old.get("version")==21 and cat.title(0)==TITLE,"catalog discovers v21 title/pair without touching")
		if failures:quit(1);return
		var originals:Dictionary={}
		for ext in [".v21.name",".v21.0.save",".v21.1.save"]:
			originals[ext]=FileAccess.get_sha256(oldbase+ext)
		m.lobby._tabs.current_tab=1;m.lobby._resume.pressed.emit()
		ck(s.peer!=null and s.trade_mode,"click Continue")
		ck(s.hand_slots(0)==[1,2,3,0,0] and s.hand_active_slot(0)==3 and s.hand_slots(1)==[1,2,0,0,0] and s.hand_active_slot(1)==2,"per-seat old ownership and physically equipped tools migrated into assigned slots")
		ck(s.cargo==[2111,413] and s.tokens==456218 and s.trade_carry_capacity(1)==2250 and s.trade_carry_capacity(0)==8000,"no hidden loss or resize on migration")
		ck(s.guest_profile==old.guest_profile and s.positions[1]==Vector2(-3.95,-.35),"old binding and valid world start")
		s.hand_slot_local(0)
		root.close_requested.emit();ck(m._close_accepted,"safe close after compass selection")
		var newer=st.load_latest(s.START_WATER)
		ck(newer.get("version")==22 and newer.revision==old.revision+1 and newer.hand_layout[0]==0,"new generation records held compass")
		for k in old:
			if k not in ["version","revision"]:ck(old[k]==newer[k],"state retained "+str(k))
		for ext in originals:
			ck(FileAccess.get_sha256(oldbase+ext)==originals[ext],"original untouched "+ext)
		ck(cat.scan(s.START_WATER).next_id==1 and cat.title(0)==TITLE,"same named island; no phantom slot")
		var newest:=FileAccess.open(st._path(st.revision%2),FileAccess.WRITE);newest.store_string("bad");newest.close()
		var recovered=st.load_latest(s.START_WATER)
		ck(recovered==newer,"first migrated revision has an independently readable backup")
	print("HOTBAR_SAVE_COLD ",mode," checks=",checks," failures=",failures)
	quit(1 if failures else 0)
