extends SceneTree
# Native full-scene test, no personal save or audio settings modified.
const Map=preload("res://gameplay/open_map.gd")
const Flux=preload("res://events/nessie/nessie_fx.gd")
var ok:=0
var bad:=0

func _initialize()->void:
	run.call_deferred()

func ck(condition:bool,what:String)->void:
	if condition:ok+=1
	else:
		bad+=1
		printerr("NESSIE FAIL: ",what)

func money(s:Node)->Array:
	return [s.tank_units,s.tokens,s.register_tokens,s.ocean_used_km3,s.ocean_used_ml,s.cargo.duplicate()]

func run()->void:
	var main:Node=load("res://Main.tscn").instantiate()
	root.add_child(main);await process_frame
	var n:Node=main.get_node("NessieEvent")
	var s:Node=main.session
	ck(n!=null,"real Main has encounter")
	if n==null or not n.has_method("host_begin_near"):
		ck(false,"encounter script loaded");quit(2);return
	n.set_physics_process(false)
	main.set_physics_process(false)
	ck(not n.host_begin_near() and n.snapshot().is_empty(),"lobby has no monster")
	s.open(true,"127.0.0.1",35678,null,false,false,true)
	ck(not n.host_begin_near(),"classic unchanged")
	s.close("");n._physics_process(.01)
	s.open(true,"127.0.0.1",35678,null,false,true,true)
	ck(not n.host_begin_near(9999),"cannot start for unknown player")
	s.positions[1]=Vector2(0,49)
	ck(not n.host_begin_near(),"never in inland basin")
	s.positions[1]=Vector2(-3.64,-4.75)
	var before:=money(s)
	ck(n.host_begin_near(),"actual shoreline can trigger")
	if not n.is_active():
		quit(3);return
	var first:Dictionary=n.snapshot()
	ck(first.id==1 and first.shot==0 and first.target_peer==1,"host authored initial state")
	ck(Map.ground_y(Vector2(first.origin.x,first.origin.z))<s.trade_sea_surface_y()-1.0,"body in sufficiently deep sea")
	ck(not n.host_begin_near(),"no overlapping encounter")
	n._physics_process(1.16)
	ck(n._spoken,"spoken/caption cue entered")
	ck(n._feedback.label.text.contains("Несси:") and n._feedback.label.get_theme_font_size("font_size")>=19 and n._feedback.visible,"readable 2D speech ribbon")
	n._feedback.tick(1.16,false)
	ck(not n._feedback.visible,"modal hides speech overlay")
	n._feedback.tick(1.16,true)
	ck(n._feedback.visible,"nonmodal shows speech overlay")
	ck(n.monster!=null and n.monster.pose_ready and n.monster.visible,"authored GLB neck, head and muzzle imported")
	for key in ["nessie_claim","nessie_grumble","nessie_spit","nessie_emerge","nessie_splash"]:
		var audio:AudioStream=n._stream(key)
		ck(audio is AudioStreamWAV and audio.get_length()>.1 and not audio.stereo,"bundled mono recording "+key)
	ck(n._voice is AudioStreamPlayer3D and n._voice.playing and n._voice.bus==&"SFX","3D Russian voice on SFX bus")
	ck(n._voice.stream==n._stream(n.CUES[int(n.snapshot().line)]),"same voice ID as host-selected caption")
	ck(n._voice.max_distance==n.CUE_RANGE and n._voice.global_position.distance_to(n.monster.get_mouth_position())<.2,"voice attenuates from mouth")
	ck(n._caption.visible and n._caption.text==n.LINES[int(n.snapshot().line)],"literal localized subtitle")
	n._physics_process(2.06)
	var shot:Dictionary=n.snapshot()
	ck(shot.shot==1 and shot.target_peer==1,"first actual shot")
	ck(shot.mouth.distance_to(shot.target)>1.5,"visible flight length")
	ck(Flux.arc(shot.mouth,shot.target,0.0).is_equal_approx(shot.mouth),"trajectory starts at mouth")
	ck(Flux.arc(shot.mouth,shot.target,1.0).is_equal_approx(shot.target),"trajectory ends at lock")
	n._physics_process(.31)
	ck(n.projectile.visible and n.projectile.bead.visible,"actual airborne mesh")
	var prior:Vector3=n.projectile.bead.global_position
	n._physics_process(.17)
	ck(prior.distance_to(n.projectile.bead.global_position)>.05,"projectile moves in world")
	s.positions[1]+=Vector2(1.5,0)
	ck(n.snapshot().target==shot.target,"can dodge locked position")
	n._physics_process(.36)
	ck(n._last_impact==1 and n.projectile.circle.visible,"visible impact and one splash")
	ck(n.snapshot().resolved==1 and n.snapshot().result=="dodge","host resolves dodge after actual live position changes")
	ck(n._feedback._status.contains("увернулись") and n._feedback._wet_until<0,"dodged feedback never wets screen")
	n._physics_process(.5)
	ck(n._last_impact==1,"impact not repeated")
	ck(n._feedback_shot==1,"verdict shown once")
	n._physics_process(3.0)
	var two:Dictionary=n.snapshot()
	ck(two.shot==2 and two.target_peer==1 and two.target!=shot.target,"second throw reacquires live position")
	if n.monster and n.monster.has_method("get_mouth_position"):
		ck(n.monster.get_mouth_position().distance_to(two.mouth)<.4,"muzzle lies on current art")
	n._physics_process(.9)
	ck(n.snapshot().resolved==2 and n.snapshot().result=="hit","motionless target receives host hit")
	ck(n._feedback._wet_until>n.snapshot().age and n._feedback.wet.visible,"target briefly receives water screen")
	n._physics_process(.85)
	ck(not n._feedback.wet.visible or not n._feedback.visible,"screen clears without lingering")
	n._physics_process(4.0)
	ck(not n.is_active() and not n.projectile.visible,"encounter leaves after two spits")
	ck(n._next>=150.0 and n._next<=300.0,"cooldown stops spam")
	ck(money(s)==before,"ocean/cash/tank/cargo untouched")
	# A raised roof proxy intersects an arc, while a low object does not.
	var a:=Vector3(0,2.0,-6.0)
	var b:=Vector3(0,1.0,0.0)
	var roof:Dictionary={"center":Vector2(0,-1.0),"half":Vector2(.6,.65),"bottom":1.1,"top":3.4}
	ck(n._stop_fraction(a,b,[roof])<1.0,"raised shelter clips water before target")
	var low:Dictionary=roof.duplicate()
	low.bottom=0.;low.top=.1
	ck(n._stop_fraction(a,b,[low])==1.0,"low prop does not swallow airborne shot")
	s.positions[1]=Vector2(0,49)
	ck(not n.host_begin_near(),"deep inland no encounter")
	# Autonomous timer is the true entry, independent of the test trigger.
	s.positions[1]=Vector2(-3.64,-4.75)
	n._next=0.01;n._physics_process(.02)
	ck(n.is_active() and n.snapshot().id==2,"timer starts next random event")
	n._physics_process(3.21)
	s.positions[1]=Vector2(0,49)
	n._physics_process(.84)
	ck(n.snapshot().result=="dodge","far relocated player never receives water hit")
	var before_verdict:String=n._feedback._status
	n._physics_process(.01)
	ck(n._feedback._status==before_verdict,"verdict remains deduplicated")
	s.close("");n._physics_process(.01)
	ck(not n.is_active() and not n._voice.playing,"close cleans audio and visual")
	main.queue_free();await process_frame
	print("NESSIE LOCAL ",ok," passed, ",bad," failed")
	quit(0 if bad==0 else 2)

