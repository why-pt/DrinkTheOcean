extends SceneTree
# V23 mirrors produced by isolated A1R2 Washer ENet QA, copied to unique scratch.
const S=preload("res://network/session.gd")
const W=preload("res://gameplay/washer/washer_state.gd")
const R=preload("res://voyage/routes.gd")
const C=preload("res://resort_wear/wardrobe.gd")
var h:S
var checks:=0
var bad:=0
func ck(ok:bool,label:String)->void:
	checks+=1
	if not ok:bad+=1;printerr("FAIL: ",label)
func _initialize()->void:_run.call_deferred()
func guard_wait()->void:
	var until:=Time.get_ticks_msec()+230
	while Time.get_ticks_msec()<until:await process_frame
func _run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=3:quit(2);return
	var source:=args[0];var dir:=args[1];var port:=int(args[2])
	var prefix:=dir.path_join("copy")
	var old_hashes:=[]
	for i in 2:
		var name:="%s.v23.%d.save"%[source,i]
		var copy:="%s.v23.%d.save"%[prefix,i]
		ck(FileAccess.file_exists(name) and DirAccess.copy_absolute(name,copy)==OK,"fixture copied")
		old_hashes.append(FileAccess.get_sha256(copy))
	var store:=S.WorldStore.new(prefix)
	var old:=store.load_latest(S.START_WATER)
	ck(not old.is_empty() and old.version==23 and not store.has_current_pair(),"A1R2 fixture recognized as V23")
	if old.is_empty():quit(3);return
	h=S.new();h.name="Session";root.add_child(h)
	h.open(true,"127.0.0.1",port,store,true,true,true)
	ck(h.peer!=null and h.trade_mode and h.tank_units==old.tank_units and h.tokens==old.tokens,"preserved real V23 balances")
	ck(h.washer_save()==old[W.SAVE] and h.wardrobe==C.initial() and h.freight.ledger==R.initial(),"washer carried forward, new features default")
	h.set_physics_process(false)
	h.tokens=100*S.TradeRules.SUBUNITS_PER_TOKEN
	var original:=h.tokens
	h.positions[1]=S.Balance.TRADE_SHOP
	var prev_row:=h.wardrobe.duplicate()
	h.store=S.WorldStore.new(dir.path_join("absent/failure"))
	h.purchase_local("wardrobe_2",C.stamp(h.wardrobe,0))
	ck(h.tokens==original and h.wardrobe==prev_row,"wardrobe failed write rollback")
	h.store=store
	h.purchase_local("wardrobe_2",C.stamp(h.wardrobe,0))
	ck(h.costume_id(0)==2 and h.tokens==original-55*S.TradeRules.SUBUNITS_PER_TOKEN,"wardrobe saved once, exact fee")
	var paid:=h.tokens
	h.purchase_local("wardrobe_2",C.stamp(prev_row,0))
	ck(h.tokens==paid and h.costume_id(0)==2,"old wardrobe stamp rejected")
	h.washer.layers=6
	var expected:=C.adjusted_rate(S.Growth.ad_arrival_percent(int(h.market.ad))+S.Tourism.bonus_percent(h.tourism)+S.Infrastructure.arrival_bonus_percent(h.resort)+S.Attractions.arrival_bonus_percent(h.attractions)+S.BuildLots.arrival_bonus_percent(h.plot_lots),h.wardrobe,false,h.washer.buyer_rate())
	ck(h._visitor_arrival_percent()==expected,"cleanliness applied exactly once with wardrobe")
	ck(h.tank_units>=3000,"real washer fixture stock available")
	h.positions[1]=R.BOARD
	h.freight.local(&"trade")
	await guard_wait()
	h.freight.local(&"trade")
	ck(h.freight.ledger.phase==R.LOADED and h.freight.ledger.cargo_ml==3000 and h.tank_units==old.tank_units-3000,"shipment uses real tank stock")
	await guard_wait()
	h.freight.local(&"board")
	ck(h.freight.aboard(1) and not h.washer_operator_ready(1),"washer cannot run while aboard")
	# Place actor at workstation only to test domain guards, not as evidence of actual route.
	h.positions[1]=S.Balance.TRADE_SHOP
	h.purchase_local("wardrobe_0",C.stamp(h.wardrobe,0))
	ck(h.costume_id(0)==2 and h.tokens==paid,"wardrobe denied from deck")
	h.freight.boat=R.MOUTH;h.freight._place()
	ck(h._save_session_world(),"combined state saved in transit")
	var v24:=store.load_latest(S.START_WATER)
	ck(v24.version==24 and v24[W.SAVE][0]==6 and v24[C.KEY]==h.wardrobe and v24.sea_freight_v1.cargo_ml==3000 and v24.tank_units==old.tank_units-3000,"all modules one V24 snapshot")
	for i in 2:ck(FileAccess.get_sha256("%s.v23.%d.save"%[prefix,i])==old_hashes[i] and FileAccess.file_exists("%s.v24.%d.save"%[prefix,i]),"V23 byte-identical with V24 pair")
	h.store=null;h.close("")
	h.open(true,"127.0.0.1",port,store,true,true,true)
	ck(h.peer!=null and h.washer.layers==6 and h.freight.aboard(1) and h.freight.boat==R.MOUTH and h.costume_id(0)==2 and h.tokens==paid,"restart restores all three features")
	h.set_physics_process(false)
	h.store=null;h.close("")
	# Reject a malformed V24 wardrobe rather than silently paying for a reset.
	var bad_copy:=v24.duplicate(true);bad_copy[C.KEY]=[0,2,1,0]
	var file:=FileAccess.open("%s.v24.%d.save"%[prefix,int(v24.revision)%2],FileAccess.WRITE);file.store_var(bad_copy);file.close()
	var fallback:=store.load_latest(S.START_WATER)
	ck(not fallback.is_empty() and fallback.version==24 and fallback.revision<v24.revision,"malformed V24 uses alternate V24")
	print("P18_JOIN checks=",checks," failures=",bad)
	quit(1 if bad else 0)
