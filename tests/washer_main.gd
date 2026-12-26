extends SceneTree
## Runs the actual Main scene. q_held is delivered at the same seam used by physical Q;
## a desktop screenshot of the stream with the usual HUD is still a separate check.
const S = preload("res://network/session.gd")
const W = S.Washer
var count := 0
var bad := 0

func ck(ok: bool, note: String) -> void:
	count += 1
	if not ok:
		bad += 1
		printerr("FAIL ",note)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not String(ProjectSettings.get_setting("application/config/name","")).begins_with("DTO_WashQA_"):
		printerr("Main and player settings require an isolated QA project copy.")
		quit(2)
		return
	var main = load("res://Main.tscn").instantiate()
	root.add_child(main)
	var s: S = main.session
	var v = main.washer_view
	var port := OS.get_environment("EVREI_TEST_PORT").to_int()
	s.open(true,"127.0.0.1",port if port > 0 else 43826,null,false,true,true)
	main.set_physics_process(false)
	s.set_physics_process(false)
	ck(s.washer_available(),"admitted host")
	s._change_trade_ocean_used(6000)
	s.tank_units=6000
	s.market_pipe_ready_ml=6000
	s.washer.restore([3,120000])
	var at: Vector2=W.STATION+Vector2(-.8,.46)
	s.positions[1]=at
	var ground: float=s.actor_foot_y(1)
	main.view_camera.global_position=Vector3(at.x,ground+1.65,at.y)
	main.view_camera.look_at(v._frame+v.PADS[0])
	var q := s.trade_quote_ml()
	var sea := s.ocean_used_ml
	var wallet := s.tokens
	main._tick_register_washer(at,0.11,false,true)
	main._tick_register_washer(at,0.11,true,false)
	ck(s.tank_units==6000 and s.washer.layers==3,"modal/Q released cannot debit")
	ck(v._tag.visible and v._tag.text.contains("Q") and v._spots[0].visible,"normal prompt and chalk mark")
	main._tick_register_washer(at,0.12,true,true)
	main._tick_register_washer(at,0.02,true,false)
	ck(s.tank_units==5970 and s.washer.layers==2 and v._jet.visible,"accepted Q spends one pulse and renders physical jet")
	ck(v._hose_socket.distance_to(preload("res://gameplay/tank_dressing.gd").site()+Vector3(.23,.214,.64))<.002,"hose connected to existing low brass valve")
	ck(v._sound is AudioStreamPlayer3D and v._sound.bus==&"SFX" and v._sound.max_distance > 0.0,"positioned jet sound")
	ck(v._jet.global_position.distance_to(v._hinge)<1.9 and v._spots[0].scale.x<1.0,"beam remains at equipment, mark shrinks")
	s.washer.tick_host(.55)
	main._tick_register_washer(at,.12,true,true)
	s.washer.tick_host(.55)
	main._tick_register_washer(at,.12,true,true)
	s.washer.tick_host(.55)
	main._tick_register_washer(at,.12,true,false)
	ck(not v._jet.visible and not v._spots[0].visible and v._tag.text.contains("чисто"),"stain and stream cease")
	ck(s.tank_units==5910 and s.trade_quote_ml()==q and s.ocean_used_ml==sea and s.tokens==wallet,"exact 90 mL/mark, sale/ocean unchanged")
	s.close("")
	print("WASHER MAIN ",count-bad,"/",count)
	quit(1 if bad>0 else 0)
