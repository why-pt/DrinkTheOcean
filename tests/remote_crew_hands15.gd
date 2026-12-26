extends SceneTree
# Pure visual contracts plus main-thread rigs across two skins, fourteen loads,
# and travel/landing/gesture. No game/profile writes or network mutation.
const Hero=preload("res://gameplay/trade_avatar.gd")
const A=preload("res://gameplay/remote_crew_actions.gd")
var failures:int
var checks:int
var gap:float
func _initialize()->void: go.call_deferred()
func ck(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=15: printerr("FAIL: ",what)
func go()->void:
	var variants:Array[Vector2i]=[]
	for tier in 10:variants.append(Vector2i(tier,0))
	for kit in range(1,4):variants.append(Vector2i(1,kit))
	variants.append(Vector2i(-1,0))
	for seat in 2:
		var avatar:=Hero.new();root.add_child(avatar);avatar.set_crew_slot(seat)
		for v in variants:
			avatar.set_remote_tool(maxi(0,v.x),v.y,500,700,v.x==-1)
			avatar._action=0
			avatar._weight=0
			avatar._speed_weight=0
			avatar._jump=0
			avatar._landing=0
			avatar._pose()
			if v.x>=0 and not avatar._carry.hangs_by_handle():
				# A perfect relative grip is still broken if the item is inside
				# a bib. Entire carried mesh must clear entire torso in idle,
				# not just an arbitrarily selected representative point.
				var torso:=avatar._torso as MeshInstance3D
				var prop:=avatar._carry._body as MeshInstance3D
				var box:AABB=torso.global_transform.affine_inverse()*prop.global_transform*prop.get_aabb()
				ck(torso.get_aabb().position.z-box.end.z>.005,"item clears full clothed torso "+str(v))
			for kind in [0,A.SCOOP,A.POUR,A.COUNTER,A.VALVE,A.TERMINAL,A.SHOP]:
				avatar.show_confirmed_action(kind,Vector2(.5,.2))
				for step in 36:
					var speed:=0. if step<5 else (1.25 if step<12 else (3.4 if step<20 else .22))
					var at:=avatar.position+Vector3(speed/60.,.03 if step in [21,22] else 0.,0.)
					avatar.follow(at,1./60.,step in [21,22])
					var gear:Node3D=avatar._carry
					var hand:int=0 if gear.is_compass() else 1
					var e:float=avatar._hand_world(hand).distance_to(gear.to_global(gear.grip()))
					if gear.two_hands(): e=maxf(e,avatar._hand_world(0).distance_to(gear.to_global(gear.support())))
					gap=maxf(gap,e)
					ck(e<.001,"cuff contact "+str(v)+" state "+str(kind))
					ck(not avatar._forearms[0].visible and not avatar._forearms[1].visible,"no stacked mittens")
					ck(avatar._empty_right.visible==gear.is_compass(),"free hand only for compass")
					ck((avatar._forearms[1].global_position-avatar._arms[1].global_position).length()<.246,"upper limb unchanged")
		avatar.free()
	var base:=PackedInt64Array([5,0,1,80,2,1,0,1,1,0,0])
	for who in 2:
		ck(A.station(base,PackedInt64Array([0,5,1,80,2,1,0,1,1,0,0]),who)==A.COUNTER,"till collection")
		ck(A.station(base,PackedInt64Array([7,0,2,80,2,1,0,1,1,0,0]),who)==A.NONE,"automatic sale ignored")
		ck(A.station(base,PackedInt64Array([5,0,1,79,2,1,0,1,1,0,0]),who)==A.NONE,"automatic wear ignored")
		ck(A.station(base,PackedInt64Array([5,0,1,100,3,1,0,1,1,0,0]),who)==A.NONE,"filter refill not manual")
		ck(A.station(base,PackedInt64Array([5,0,1,100,2,1,0,1,1,0,0]),who)==A.VALVE,"actual pressure restoration")
		ck(A.station(PackedInt64Array(),base,who)==A.NONE,"join baseline silent")
		ck(A.station(base,base,who)==A.NONE,"repeat receipt silent")
	ck(A.isolated_actor(Vector2.ZERO,Vector2(4,4),Vector2(.1,0),Vector2(4,3),Vector2.ZERO,1.),"one actor admitted")
	ck(not A.isolated_actor(Vector2.ZERO,Vector2(.9,0),Vector2(.1,0),Vector2(4,3),Vector2.ZERO,1.),"nearby second crew not guessed")
	ck(not A.isolated_actor(Vector2.ZERO,Vector2(4,4),Vector2(.1,0),Vector2(.4,0),Vector2.ZERO,1.),"transition/movement not guessed")
	ck(not A.isolated_actor(Vector2.ZERO,Vector2(4,4),Vector2.INF,Vector2(4,3),Vector2.ZERO,1.),"new peer not guessed")
	print("REMOTE15 visual contracts checks=",checks," failed=",failures," largest_wrist_gap_m=",gap)
	quit(0 if failures==0 else 1)

