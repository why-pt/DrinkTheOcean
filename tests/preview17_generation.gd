extends SceneTree
# Exact V22 test fixture only, copied into a uniquely named scratch profile.
const S=preload("res://network/session.gd")
const W=preload("res://gameplay/washer/washer_state.gd")
const Catalog=preload("res://saves/world_catalog.gd")
const Store=preload("res://saves/world_store.gd")
var checks:=0
var bad:=0

func _initialize()->void:
	run.call_deferred()

func ck(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		bad+=1
		printerr("FAIL: ",what)

func write_state(path:String,state:Dictionary)->void:
	var f:=FileAccess.open(path,FileAccess.WRITE)
	ck(f!=null,"write fixture")
	if f:
		f.store_var(state)
		f.close()

func run()->void:
	# All native test runs must pass a new scratch Godot profile and select
	# the release team's known synthetic V22 fixture prefix, never user saves.
	var fixture:=OS.get_environment("DTO_V22_FIXTURE")
	var dir:="user://p17_generation_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	if fixture.is_empty() or not OS.has_environment("DTO_QA_PROFILE"):
		printerr("missing isolated fixture/profile")
		quit(2)
		return
	ck(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))==OK,"scratch subdir")
	var cat:=Catalog.new(dir)
	var prefix:=cat.prefix(0)
	var st:=Store.new(prefix)
	var old_hashes:=[]
	for i in 2:
		var source:="%s.v22.%d.save"%[fixture,i]
		ck(FileAccess.file_exists(source),"known V22 mirror")
		var hash:=FileAccess.get_sha256(source)
		old_hashes.append(hash)
		ck(DirAccess.copy_absolute(source,ProjectSettings.globalize_path(st._v22_path(i)))==OK,"copy fixture into scratch only")
		ck(FileAccess.get_sha256(st._v22_path(i))==hash,"exact fixture bytes")
	var old_name:=prefix+".v22.name"
	var name_file:=FileAccess.open(old_name,FileAccess.WRITE)
	name_file.store_string("Historical Test Island")
	name_file.close()
	var name_hash:=FileAccess.get_sha256(old_name)
	ck(cat.title(0)=="Historical Test Island","legacy title")
	ck(st.occupied() and not st.has_current_pair(),"v22 catalog recognizes slot prior to migration")
	var old:=st.load_latest(S.START_WATER)
	if old.is_empty():
		quit(3)
		return
	ck(old.version==22 and old.tokens==1230000 and old.tank_units==500 and old.ocean_used_ml==500,"known historical values")
	ck(S.PROTOCOL==32 and Store.CURRENT_VERSION==24,"distinct compatible generation and deliberate new protocol")
	var s:=S.new()
	root.add_child(s)
	s.open(true,"127.0.0.1",45491,st,true,true,true)
	await process_frame
	ck(s.peer!=null and s.trade_mode,"host resumed known trade fixture")
	if s.peer==null:
		quit(3)
		return
	s.set_physics_process(false)
	ck(s.washer.layers==0,"legacy starts clean")
	s.washer.layers=6
	s.washer.rest_left=123.456
	ck(st.save_world(s),"first migration save")
	ck(st.has_current_pair(),"new generation exists")
	for i in 2:
		ck(FileAccess.file_exists(st._path(i)) and FileAccess.get_sha256(st._v22_path(i))==old_hashes[i],"mirrored new pair, untouched v22")
	var v23:=st.load_latest(S.START_WATER)
	if v23.is_empty():
		s.store=null
		s.close("")
		quit(3)
		return
	ck(v23.version==24 and v23[W.SAVE]==[6,123456],"persist exact washer layers and rest")
	ck(v23.tokens==old.tokens and v23.tank_units==old.tank_units and v23.ocean_used_ml==old.ocean_used_ml,"migration changes no balances")
	ck(cat.title(0)=="Historical Test Island" and FileAccess.get_sha256(old_name)==name_hash,"old title retained")
	var scan:=cat.scan(S.START_WATER)
	ck(scan.entries.size()==1 and scan.entries[0].available and scan.next_id==1,"one visible migrated world")
	s.store=null
	s.close("")
	s.open(true,"127.0.0.1",45491,st,true,true,true)
	await process_frame
	s.set_physics_process(false)
	ck(s.peer!=null and s.washer.layers==6 and absf(s.washer.rest_left-123.456)<.1,"reloaded real Session restores washer")
	s.store=null
	s.close("")
	# Corrupt latest first: fall back to same generation's alternate.
	var invalid:=v23.duplicate(true)
	invalid[W.SAVE]=[100,123456]
	write_state(st._path(st.revision%2),invalid)
	var alternate:=st.load_latest(S.START_WATER)
	ck(not alternate.is_empty() and alternate.version==24 and alternate[W.SAVE]==[6,123456],"corrupt latest falls back only to v24 mirror")
	invalid.erase(W.SAVE)
	for i in 2:
		write_state(st._path(i),invalid)
	ck(st.load_latest(S.START_WATER).is_empty(),"both current corrupt; no stale v22 resurrection")
	for i in 2:
		ck(FileAccess.get_sha256(st._v22_path(i))==old_hashes[i],"old mirror never overwritten")
		ck(FileAccess.get_sha256("%s.v22.%d.save"%[fixture,i])==old_hashes[i],"source fixture never overwritten")
	# Fresh Classic must not acquire/stash trade-only washer state.
	var classic:=Store.new(cat.prefix(1))
	s.open(true,"127.0.0.1",45492,classic,false,false,true)
	await process_frame
	s.set_physics_process(false)
	ck(s.peer!=null and not s.trade_mode,"new classic world")
	ck(classic.save_world(s),"classic V24 writes")
	var c:=classic.load_latest(S.START_WATER)
	ck(not c.is_empty() and c.version==24 and not c.has(W.SAVE),"Classic save does not contain washer")
	s.store=null
	s.close("")
	print("P18_FROM_V22 checks=",checks," failures=",bad)
	quit(1 if bad else 0)
