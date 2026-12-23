extends SceneTree
# Verifies probes on actual Main, including models, 3D emitters and ordered cues.
const Raid = preload("res://events/ufo/ufo_raid.gd")
const S = preload("res://network/session.gd")
var passed := 0
var failed := 0
func _initialize() -> void: call_deferred("_test")
func ck(value: bool, label: String) -> void:
	if value: passed += 1
	else:
		failed += 1
		printerr("FAIL: ", label)
func _test() -> void:
	var main = load("res://Main.tscn").instantiate()
	root.add_child(main)
	var s: S = main.session
	s.open(true, "127.0.0.1", 45749, null, false, true, true)
	var v=main.trade_island.get_node("UfoTankRaid")
	ck(s.peer != null and main.trade_active and not v.visible, "idle at real entry")
	s.set_physics_process(false)
	main.set_physics_process(false)
	s.event_seed=3
	s.served_count=3
	s.tank_units=10000
	s._day_clock.start_host(Raid.START_AT-100)
	var observed := {}
	for i in 1060:
		s._tick_island(1.0/60)
		v._process(1.0/60)
		var phase: StringName=s.ufo_raid.phase
		if not s.ufo_raid.active() or observed.has(phase): continue
		observed[phase]=true
		ck(v.visible and v.craft != null and v.craft.visible,"visible actual craft: %s"%phase)
		ck(v.hum.playing and v.hum.stream is AudioStreamWAV and v.hum.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD,"3D continuous hover: %s"%phase)
		ck(v.hum.global_position.distance_to(v.craft.ship.global_position) < .001,"hover really tracks ship")
		if phase in [&"approach",&"drain",&"leave"]:
			ck(v.shout.playing and v.shout.stream is AudioStreamWAV and v.shout.max_distance==36,"audible Russian speech: %s"%phase)
			ck(v.shout.bus==&"SFX" and v.shout.get_parent()==v and v.shout is AudioStreamPlayer3D,"SFX bus and physical source")
		if phase==&"drain":
			ck(v.craft.crew.size()==2 and v.craft.crew[0].visible and v.craft.crew[1].visible,"two aliens on ground")
			ck(v.craft.beam.visible and v.craft.got_target and v.craft.packets.size()==5,"beam rises from tank")
			ck(v.pump.playing and v.pump.stream is AudioStreamWAV and v.pump.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,"audible looping pump")
	ck(observed.size()==4 and not v.visible and not s.ufo_raid.active(),"departure cleans up the scene")
	s.close("")
	main.free()
	print("UFO MAIN PRESENTATION ",passed,"/",passed+failed)
	quit(1 if failed else 0)
