extends SceneTree
# Test through the same Main and shop signals used at the physical workbench
# and laptop; do not capture mouse or use a saved slot. Equipment render-only.
const H=preload("res://gameplay/crew_hands.gd")
var bad:=0
var checks:=0
func ck(test:bool,n:String)->void:
	checks+=1
	if not test:bad+=1;printerr("FAIL: ",n)
func _initialize()->void: call_deferred("_test")
func _test()->void:
	root.unfocusable=true;root.gui_disable_input=true
	var main=load("res://Main.tscn").instantiate();root.add_child(main)
	main.game_settings.show()
	main.session.open(true,"127.0.0.1",36779,null,false,true,true)
	main.set_process(false);main.set_physics_process(false);main.session.set_physics_process(false)
	var v=main.trade_vessel;var cp=main.pocket_compass
	var money:int=main.session.tokens;var water:int=main.session.tank_units
	var before:Array=main.session.hand_slots(0).duplicate()
	var active:int=main.session.hand_active_slot(0)
	main.session.hand_slot_local(5)
	ck(main.session.hand_active_slot(0)==active,"unassigned hotkeys cannot produce an imaginary equipped object")
	var previous=cp._palm.get_node("LeftHand/FittedHandAndSleeve").mesh
	cp._palm.set_compass_grip()
	ck(previous==cp._palm.get_node("LeftHand/FittedHandAndSleeve").mesh,"dedicated compass pose is cached and stable")
	ck(not cp._palm.get_node("RightHand").visible and cp._palm._pose_key==-2,"single dedicated left palm under dial")
	for i in 2:
		v.set_crew_slot(i);cp.set_crew_slot(i)
		for j in 13:
			var kit:=maxi(0,j-9)
			var tier:=mini(j,9) if kit==0 else 3
			v.set_tool_contents(tier,0,kit,1000);v._process(.016)
			var pos:Vector3=v.position;var angles:Vector3=v.rotation_degrees
			# Signal from the real production panel; simulate no user input.
			if j%2==0:main.trade_shop.show_shop()
			else:main.trade_shop.open_laptop()
			ck(main.trade_shop.visible and v._station_use and cp._station_use,"real board and laptop UI signal")
			for k in 72:v._process(1./60.)
			ck(v.position.y<pos.y-.16 and not v.hand_action_busy(),"working pose lowers without trading "+str(j))
			main.trade_shop.hide_shop()
			for k in 90:v._process(1./60.)
			ck(v.position.distance_to(pos)<.0002 and v.rotation_degrees.distance_to(angles)<.005,"workbench close restores original tool without drift "+str(j))
			v.set_tool_contents(tier,1000,kit,1000);v._process(.10)
			ck(v.hand_action_busy() and v._action_kind==1 and v._display_ratio>=0.,"confirmed scoop rendered")
			v.set_tool_contents(tier,0,kit,1000)
			v._action_time=.45*v._action_duration;v._process(.001)
			if kit==2:ck(absf(v.rotation_degrees.x-angles.x)<12.,"pump points its inlet rather than tipping a can")
			if H.carry_one_handed(tier,kit):
				# An upright hanging vessel tips around its actual handle; the
				# base may swing back while the worker's grip advances and rises.
				# Keep the behavioral oracle on the physical pivot, not the old
				# high, rigid presentation origin.
				var handle:Vector3=H.grip_anchors(tier,kit)[1].xf.origin
				var level:=Basis(Vector3.RIGHT,v._body_pitch())
				var before_grip:=level*(pos+Basis.from_euler(angles*PI/180.)*handle)
				var after_grip:Vector3=level*(v.transform*handle)
				ck(after_grip.z<before_grip.z-.025 and after_grip.y>before_grip.y+.16 and v._action_kind==-1 and v._hands._roots[0].visible,"confirmed light pour raises and advances physical handle with working support")
			else:
				ck(v.position.z<pos.z-.035 and v._action_kind==-1,"confirmed pour reaches forward")
		for c in [false,true]:
			cp.set_equipped(true);cp.set_station_use(c)
			for k in 75:cp._update(1./60.)
			ck(cp.position.y<cp.REST.y-.19 if c else absf(cp.position.y-cp.REST.y)<.0001,"compass station pose")
		cp.set_station_use(false);cp.set_equipped(false)
	ck(main.session.tokens==money and main.session.tank_units==water and main.session.hand_slots(0)==before,"pose test mutated no authority")
	main.session.close("");print("PREVIEW15 VIEWMODEL ",checks," checks, ",bad," failures");quit(bad)
