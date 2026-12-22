extends SceneTree

const S=preload("res://network/session.gd")
const G=preload("res://gameplay/crew_hands.gd")
var errors:=0

func ck(ok: bool, label: String) -> void:
	if not ok:
		errors+=1
		printerr(label)

func _initialize() -> void:
	call_deferred("_run")

func _seek(v: Node3D,t: float) -> void:
	v._action_time = t*v._action_duration
	v.position = v.REST_POS
	v.rotation_degrees = v.REST_ROTATION
	v._present_action(t)

func _run() -> void:
	var main=load("res://Main.tscn").instantiate()
	root.add_child(main)
	var session:S=main.session
	session.open(true,"127.0.0.1",44388,null,false,true,true)
	main.set_physics_process(false)
	main.set_process(false)
	session.set_physics_process(false)
	var v=main.trade_vessel
	var camera:Camera3D=main.view_camera
	ck(session.trade_mode and session.trade_quote_ml()==500,"actual trade Main starts unchanged 0.5 L order")
	ck(v.visible and v._contents_units==0 and v._action_kind==0,"idle starter contains no water or gesture")
	session.positions[1]=Vector2(3.2,1.1)
	session.interact_local()
	ck(v._action_kind==0,"E outside scoop/transfer yields no animation")
	session.positions[1]=S.DRINK_AT
	session.interact_local()
	ck(session.cargo[0]==0 and v._action_kind==0,"old Classic drink point is dry in trade")
	var edge:=S.ShoreIntake.edge_at_x(S.ShoreIntake.CENTER_X,session.trade_sea_surface_y())
	session.positions[1]=edge+Vector2(0,.27)
	ck(session.trade_can_draw_at(session.positions[1],0),"true moving shoreline admits a grounded coconut")
	session.interact_local()
	ck(session.cargo==[500,0] and session.ocean_used_ml==500 and v._action_kind>0 and v._contents_units==500,
		"real scoop updates authoritative cargo, then emits view-only gesture")
	_seek(v,.38)
	ck(v.position.y<v.REST_POS.y-.017 and v._display_ratio>0.0 and v._display_ratio<1.0,"scoop dips and visual fill eases")
	v._process(.05)
	var observed_time:float=v._action_time
	session.interact_local()
	ck(is_equal_approx(v._action_time,observed_time),"full vessel cannot reset scoop animation")
	_seek(v,1.0)
	v._process(.016)
	ck(v._action_kind==0 and absf(v._display_ratio-1.0)<.00001,"confirmed full vessel settles")
	session.positions[1]=S.Balance.TradeBase.TANK_FRONT
	session.interact_local()
	ck(session.cargo==[0,0] and session.tank_units==500 and session.ocean_used_ml==500 and v._action_kind<0,
		"real transfer triggers view-only pour, ocean is not debited again")
	_seek(v,.43)
	ck(v.rotation_degrees.x<v.REST_ROTATION.x-30.0 and v._display_ratio<.7 and v._display_ratio>0.0,
		"pour tilts and drains only visual fill")
	_seek(v,1.0)
	v._process(.016)
	var before_turn:Vector3=v.position
	for i in 36:
		camera.rotation.y+=.051
		camera.rotation.x+=.014
		v._process(1.0/60)
	ck(v.position.distance_to(before_turn)<.001,"fresh camera yaw/pitch does not generate walking sway")
	var moving:=0.0
	for i in 72:
		camera.position.x+=.040
		v._process(1.0/60)
		moving=maxf(moving,v.position.distance_to(v.REST_POS))
	ck(moving>.009 and moving<.015,"walking sway coherent and limited")
	for _i in 90:
		v._process(1.0/60)
	ck(v.position.distance_to(v.REST_POS)<.0001 and v._display_ratio==0.0,"both hands and vessel settle with no wrist state drift")
	var held_before:=session.scoop_equipped.duplicate()
	var wallet_before:=session.tokens
	var inventory_before:=[session.hand_slots(0),session.hand_slots(1)]
	for seat in 2:
		v.set_crew_slot(seat)
		for tier in 10:
			for kit in 4:
				v.set_tool_contents(tier,0,kit,S.TradeRules.TOOL_CAPACITIES_ML[tier])
				ck(v._hands._roots.size()==2,"every tool has a pair of dedicated hands")
				ck(v._hands._meshes.size()<=4,"only four batched poses cached")
				ck(v._hands._pose_key==tier+16*kit,"all equipment switches update the fitted pose")
				for hand in v._hands._roots:
					var draw:MeshInstance3D=hand.get_child(0)
					ck(hand.get_child_count()==1 and draw.mesh.get_surface_count()<=4,"bounded batched meshes")
	ck(G.grip_anchors(1,0)[1].xf.origin.is_equal_approx(G.BAIL_CENTER),"right grip centre is exact shared physical bail centre")
	ck(session.scoop_equipped==held_before and session.tokens==wallet_before and session.cargo==[0,0]
		and session.tank_units==500 and session.ocean_used_ml==500 and
		inventory_before==[session.hand_slots(0),session.hand_slots(1)],"camera-only checks never mutate either player, contents, money or ocean")
	session.close("")
	print("FIRST PERSON ACTIONS ","PASS" if errors==0 else "FAIL",": confirmed cargo, closed grips, camera yaw, render cache, both outfits/10 tiers/4 kits")
	quit(0 if errors==0 else 1)
