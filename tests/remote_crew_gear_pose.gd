extends SceneTree
const Hero = preload("res://gameplay/trade_avatar.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var main_worst := 0.0
	var left_worst := 0.0
	var variants := []
	for tier in 10: variants.append(Vector2i(tier,0))
	for kit in range(1,4): variants.append(Vector2i(1,kit))
	for seat in 2:
		var avatar := Hero.new()
		root.add_child(avatar)
		avatar.set_crew_slot(seat)
		for variant: Vector2i in variants:
			avatar.set_remote_tool(variant.x,variant.y,500,700)
			for action in [0,1,2]:
				if action>0:
					avatar.show_confirmed_action(action,Vector2(0,-1.2))
				for frame in 15:
					avatar.follow(Vector3.ZERO,1.0/60)
				var item: Node3D = avatar._carry
				var right := item.to_global(item.grip()).distance_to(avatar._hand_world(1))
				var left := item.to_global(item.support()).distance_to(avatar._hand_world(0)) if item.two_hands() else 0.0
				main_worst=maxf(main_worst,right)
				left_worst=maxf(left_worst,left)
				if right>.001 or left>.11:
					failures+=1
					printerr("invalid hold ",seat," ",variant," ",action," right ",right," left ",left)
		avatar.free()
	print("REMOTE CREW PRECISE PRIMARY PARTNER GRIP worst=",main_worst,
		"; auxiliary support worst=",left_worst,"; cases=",2*variants.size()*3,"; failed=",failures)
	quit(0 if failures==0 else 1)
