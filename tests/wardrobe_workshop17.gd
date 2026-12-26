extends SceneTree
# Uses the real Workshop button -> shop -> Session -> authoritative world snapshot.
# Disposable loopback sessions, no WorldStore, no player saves. Run --headless.
const S=preload("res://network/session.gd")
const W=preload("res://resort_wear/wardrobe.gd")
const Shop=preload("res://gameplay/trade_shop.gd")
const Hero=preload("res://gameplay/trade_avatar.gd")
var bad:=0
var checks:=0

func ck(ok:bool,n:String)->void:
	checks+=1
	if not ok:
		bad+=1
		printerr("FAIL: ",n)

func _initialize()->void:
	run.call_deferred()

func until(pred:Callable)->bool:
	for i in 200:
		if pred.call():return true
		await create_timer(.02).timeout
	return false

func shop_for(parent:Node,session:Node)->Control:
	var shop:=Shop.new()
	parent.add_child(shop);shop.setup(session);shop.show_shop()
	shop._panel._wardrobe_tab.pressed.emit()
	return shop

func run()->void:
	var h:=S.new()
	h.name="Session";root.add_child(h)
	var port:=49000+OS.get_process_id()%1000
	h.open(true,"127.0.0.1",port,null,false,true,true)
	var sub:=Node.new();sub.name="WardrobePeer";root.add_child(sub)
	set_multiplayer(SceneMultiplayer.new(),sub.get_path())
	var g:=S.new();g.name="Session";sub.add_child(g);g.open(false,"127.0.0.1",port)
	ck(await until(func():return not g.connecting and h.positions.size()==2 and g.positions.size()==2 and g.wardrobe_supported),"guest receives wardrobe")
	if not bad:
		h.set_physics_process(false);g.set_physics_process(false)
		var guest_id:=g.multiplayer.get_unique_id()
		var base:=h._visitor_arrival_percent()
		var unit:=int(S.TradeRules.SUBUNITS_PER_TOKEN)
		var protected_state:=[h.tank_units,h.cargo.duplicate(),h.served_count,h.residents.duplicate(),h.register_tokens,h.ocean_used_km3,h.ocean_used_ml]
		# Fixture money only. Place host at workbench, guest far away.
		h.tokens=90*unit;h.positions[1]=S.Balance.TRADE_SHOP
		h.positions[guest_id]=S.Balance.TRADE_SHOP+Vector2(12.,0.);h._send_world(false)
		ck(await until(func():return g.tokens==90*unit),"shared wallet initial")
		var sh=shop_for(root,h);var sg=shop_for(sub,g)
		ck(sh._panel._wardrobe_grid.visible and sg._panel._wardrobe_grid.visible,"both physical workshop tabs reachable")
		sh._panel._cards["wardrobe_1"].button.pressed.emit()
		ck(await until(func():return h.costume_id(0)==1 and g.costume_id(0)==1 and g.tokens==66*unit),"host sailor paid once and appears on guest")
		sg._panel._cards["wardrobe_2"].button.pressed.emit()
		await create_timer(.2).timeout
		ck(h.costume_id(1)==0 and h.tokens==66*unit,"guest cannot buy away from shop")
		h.positions[guest_id]=S.Balance.TRADE_SHOP
		h.tokens=54*unit;h._send_world(false)
		ck(await until(func():return g.tokens==54*unit),"fixture low funds reached remote")
		ck(sg._panel._cards["wardrobe_2"].button.disabled,"unaffordable outfit disabled in real UI")
		g.purchase_local("wardrobe_2",W.stamp(g.wardrobe,1))
		await create_timer(.2).timeout
		ck(h.costume_id(1)==0 and h.tokens==54*unit,"unaffordable purchase rejected by host")
		h.tokens=66*unit;h._send_world(false)
		ck(await until(func():return g.tokens==66*unit),"fixture restored sufficient money")
		var stamp:=W.stamp(h.wardrobe,1)
		sg._panel._cards["wardrobe_2"].button.pressed.emit()
		g.purchase_local("wardrobe_2",stamp)
		ck(await until(func():return g.costume_id(1)==2 and h.costume_id(1)==2 and g.tokens==11*unit),"guest duplicate click has one debit")
		ck(h._visitor_arrival_percent()==base+15,"active best bonus, not sum")
		ck(sg._panel._cards["wardrobe_2"].button.disabled and sg._panel._cards["wardrobe_2"].button.text=="Надето","owned card label")
		sg._panel._cards["wardrobe_0"].button.pressed.emit()
		ck(await until(func():return h.costume_id(1)==0 and g.costume_id(1)==0 and h._visitor_arrival_percent()==base+8),"unequip free and timer recomputed")
		sg._panel._cards["wardrobe_2"].button.pressed.emit()
		ck(await until(func():return h.costume_id(1)==2 and g.tokens==11*unit),"owned equip free")
		for seat in 2:
			var avatar:=Hero.new();root.add_child(avatar);avatar.set_crew_slot(seat);avatar.set_costume(g.costume_id(seat))
			ck(avatar._head.has_node("WardrobeDecoration/Brim") and avatar._torso.has_node("WardrobeDecoration/Clasp"),"both actual GLB avatar attachments")
			avatar.set_costume(0);ck(avatar._head.get_node("WardrobeDecoration").get_child_count()==0,"no stale hat")
			avatar.free()
		sg.hide_shop();sh.hide_shop();g.close("reconnect")
		ck(await until(func():return h.positions.size()==1 and h._visitor_arrival_percent()==base+8),"absent costume no longer counts")
		g.open(false,"127.0.0.1",port)
		ck(await until(func():return not g.connecting and g.costume_id(1)==2 and g.tokens==11*unit),"rejoin restores costume, no second charge")
		ck(protected_state==[h.tank_units,h.cargo,h.served_count,h.residents,h.register_tokens,h.ocean_used_km3,h.ocean_used_ml],"no sale, water, ferry or resident side effects")
	g.close("");h.close("")
	print("WORKSHOP17_CHECKS ",checks," failures=",bad);quit(1 if bad else 0)
