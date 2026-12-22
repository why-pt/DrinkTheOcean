extends SceneTree
# Run this same outside-project script against both frozen .6 and prospective .7.
const Session = preload("res://network/session.gd")
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var hosting := args[0]=="host"
	var port := int(args[1])
	var modern := args[2]=="modern"
	var s := Session.new()
	s.name = "Session"
	root.add_child(s)
	s.set_physics_process(false)
	if s.has_method("postcard_is_available") != modern:
		quit(4)
		return
	s.open(hosting,"127.0.0.1",port,null,false,hosting,true)
	if s.peer == null:
		quit(3)
		return
	if hosting:
		print("HOST_READY variant=",args[2]," wire=", Session.PROTOCOL)
		for i in 200:
			if s.positions.size()==2:
				break
			await create_timer(.02).timeout
		if s.positions.size()!=2:
			printerr("No peer admitted")
			quit(2)
			return
		var guest := int(s.positions.keys()[1])
		s.positions[guest]=Session.Balance.TRADE_TANK
		s.cargo[1]=500
		s.tokens=33333
		s._send_world(false)
		for i in 220:
			if s.tank_units==500 and s.cargo[1]==0:
				print("HOST CONFIRMED ordinary legacy guest pour")
				quit(0)
				return
			s.apply_positions.rpc(s.positions,{},[])
			await create_timer(.02).timeout
	else:
		for i in 200:
			if s.trade_mode and not s.positions.is_empty() and s.tokens==33333:
				if modern and s.call("postcard_is_available"):
					printerr("Unexpected capability advert from old host")
					quit(5)
					return
				break
			await create_timer(.02).timeout
		if not s.trade_mode or s.positions.is_empty():
			printerr("Client did not get normal world state")
			quit(2)
			return
		s.interact_local()
		for i in 100:
			if s.tank_units == 500 and s.cargo[1]==0:
				print("CLIENT ",args[2]," confirmed normal world, offer/coordinate and pour compatibility")
				quit(0)
				return
			await create_timer(.02).timeout
	printerr("Ordinary trade interaction timeout")
	quit(3)
