extends SceneTree
# No save slot, sockets or GPU. Run in isolated staging only.
const R=preload("res://voyage/routes.gd")
const S=preload("res://network/session.gd")
var total:=0
var bad:=0
func ck(pass_:bool,label:String)->void:
	total+=1
	if not pass_:bad+=1;printerr("FAIL ",label)
func _initialize()->void:
	var ledger:=R.initial()
	var tank:=9000
	var wallet:=0
	var sold:=0
	ck(R.valid_anchor(R.initial_anchor()),"valid anchor")
	for i in R.PORTS.size():
		var p:=R.port(ledger)
		var fresh:Dictionary=R.propose(ledger,int(ledger.ticket),R.EMPTY,R.HOME,false,true,tank,wallet,S.MAX_TRADE_COUNTER)
		ck(not fresh.is_empty(),"accept")
		ledger=fresh.state
		ck(R.propose(ledger,int(ledger.ticket),R.ACCEPTED,R.HOME,false,true,int(p.ml)-1,wallet,S.MAX_TRADE_COUNTER).is_empty(),"no partial load")
		var loaded:=R.propose(ledger,int(ledger.ticket),R.ACCEPTED,R.HOME,false,true,tank,wallet,S.MAX_TRADE_COUNTER)
		ck(not loaded.is_empty(),"load")
		ledger=loaded.state;tank=loaded.tank
		ck(tank+int(ledger.cargo_ml)+sold==9000,"conservation")
		ck(R.unload(ledger,int(ledger.ticket),R.LOADED,R.HOME,true,12000,12000,wallet).is_empty(),"no overflowing unload")
		ck(R.unload(ledger,int(ledger.ticket),R.LOADED,p.dock,true,tank,12000,wallet).is_empty(),"no unloading abroad")
		var unloaded:=R.unload(ledger,int(ledger.ticket),R.LOADED,R.HOME,true,tank,12000,wallet)
		ck(unloaded.state.phase==R.ACCEPTED and unloaded.state.cargo_ml==0 and unloaded.tank==tank+int(p.ml) and unloaded.wallet==wallet,"undo unsold load conserves stock")
		ck(R.propose(ledger,int(ledger.ticket),R.LOADED,R.HOME,true,true,tank,wallet,S.MAX_TRADE_COUNTER).is_empty(),"need physical voyage")
		ck(R.propose(ledger,int(ledger.ticket)-1,R.LOADED,p.dock,true,false,tank,wallet,S.MAX_TRADE_COUNTER).is_empty(),"stale ticket")
		ck(R.propose(ledger,int(ledger.ticket),R.LOADED,p.dock,false,false,tank,wallet,S.MAX_TRADE_COUNTER).is_empty(),"no shore delivery")
		ck(R.propose(ledger,int(ledger.ticket),R.LOADED,p.dock,true,false,tank,S.MAX_TRADE_COUNTER-1,S.MAX_TRADE_COUNTER).is_empty(),"wallet overflow")
		for sea in [-.125,-.245,-.59,-1.0]:
			var pos:=R.HOME
			for endpoint:Vector2 in [R.MOUTH,p.dock,R.MOUTH,R.HOME]:
				for step in 2050:
					if pos.distance_to(endpoint)<.14:break
					var vel:=pos.direction_to(endpoint)*R.SPEED
					pos=R.travel(pos,vel,1./60.,sea)
				ck(pos.distance_to(endpoint)<.14,"real shoreline depth route %s at %.3f to %s" % [p.name,sea,endpoint])
		var done:=R.propose(ledger,int(ledger.ticket),R.LOADED,p.dock,true,false,tank,wallet,S.MAX_TRADE_COUNTER)
		ck(not done.is_empty(),"deliver")
		sold+=int(p.ml);ledger=done.state;wallet=done.wallet
		ck(R.propose(ledger,int(ledger.ticket),R.LOADED,p.dock,true,false,tank,wallet,S.MAX_TRADE_COUNTER).is_empty(),"no duplicate reward")
		ck(R.propose(ledger,int(ledger.ticket),R.RETURN,p.dock,true,true,tank,wallet,S.MAX_TRADE_COUNTER).is_empty(),"return cannot be completed abroad")
		var returned:=R.propose(ledger,int(ledger.ticket),R.RETURN,R.HOME,true,true,tank,wallet,S.MAX_TRADE_COUNTER)
		ck(not returned.is_empty(),"return")
		ledger=returned.state
		ck(tank+int(ledger.cargo_ml)+sold==9000,"conservation after delivery")
	ck(wallet==410000 and sold==9000 and tank==0,"correct ledger after two distinct ports")
	print("FREIGHT RULES ",total," checks; ",bad," failures")
	quit(1 if bad else 0)
