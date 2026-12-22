extends SceneTree
# Uses the real Main, Trade Session and Window.push_input; positions/economy
# below are test fixtures and not saved. HUD keys receive no events themselves.
const Session = preload("res://network/session.gd")
const Balance = preload("res://economy/balance.gd")
var _main: Node3D
var _session: Session
var _hud: Control
var _failures := 0
var _checks := 0
var _out := ""
var _before := false

func _initialize() -> void:
	_run.call_deferred()

func _ck(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: ",label)

func _key(k: Key, pulse := true) -> void:
	var evt := InputEventKey.new()
	evt.physical_keycode = k
	evt.keycode = k
	evt.pressed = true
	root.push_input(evt)
	if not pulse:
		return
	var up := evt.duplicate() as InputEventKey
	up.pressed = false
	root.push_input(up)

func _settle() -> void:
	for i in 12:
		await process_frame

func _look(at: Vector2, target: Vector3) -> void:
	_session.positions[1] = at
	_session.feet_y.clear()
	_session._vertical_speed.clear()
	_main._refresh()
	_main.trade_message_until_ms = 0
	_main._refresh_trade_session_strip()
	var camera: Camera3D = _main.view_camera
	camera.global_position = Vector3(at.x,_session.actor_foot_y(1)+1.65,at.y)
	camera.look_at(target)

func _take(tag: String) -> void:
	if _out.is_empty() or DisplayServer.get_name()=="headless":
		return
	var filter := OS.get_environment("HUD_CAPTURE_ONLY")
	if not filter.is_empty() and not tag in filter.split(","):
		return
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await RenderingServer.frame_post_draw
	var filename := _out.path_join(tag+".png")
	var result := root.get_texture().get_image().save_png(filename)
	_ck(result==OK,"saved real Main "+tag)
	print("SHOT ",filename," ",root.size)
	RenderingServer.render_loop_enabled = false

func _key_shown(key_name: String, includes := "") -> bool:
	for row in _hud._keys.get_children():
		var marker: Label = row.get_child(0).get_child(0)
		var caption: Label = row.get_child(1)
		if marker.text == key_name and (includes.is_empty() or includes in caption.text):
			return row.mouse_filter == Control.MOUSE_FILTER_IGNORE and not row is Button
	return false

func _geometry(phase: String, keep_middle := false) -> void:
	var labels := [_hud._ticket,_hud._ocean,_hud._activity,_hud._gear,_hud._tank_card,_hud._money,_hud._action]
	var safe := Rect2(Vector2.ZERO,Vector2(root.size)).grow(-5)
	var focus := Rect2(Vector2(root.size)*.5-Vector2(116,70),Vector2(232,183))
	for i in labels.size():
		var a: Control = labels[i]
		if not a.visible:
			continue
		var ra := a.get_global_rect()
		_ck(safe.encloses(ra),"%s card %d fits %s / %s" % [phase,i,ra,root.size])
		if keep_middle:
			_ck(not focus.intersects(ra),"%s card %d leaves the photo/aim area clear" % [phase,i])
		for j in range(i+1,labels.size()):
			var b: Control = labels[j]
			if b.visible:
				_ck(not ra.intersects(b.get_global_rect()),"%s cards %d/%d do not overlap" % [phase,i,j])

func _run() -> void:
	if DisplayServer.get_name()=="headless":
		var wanted := OS.get_environment("HUD_TEST_SIZE").split("x")
		root.size = Vector2i(int(wanted[0]),int(wanted[1])) if wanted.size()==2 else Vector2i(960,640)
	_before = OS.has_environment("HUD_BASELINE")
	_out = OS.get_environment("HUD_CAPTURES")
	if not _out.is_empty():
		RenderingServer.render_loop_enabled = false
	print("HUD QA starting Main ",root.size)
	_main = load("res://Main.tscn").instantiate()
	root.add_child(_main)
	_session = _main.session
	_hud = _main.trade_hud
	var port := int(OS.get_environment("HUD_PORT"))
	_session.open(true,"127.0.0.1",port if port > 0 else 44812,null,false,true,true)
	_session.set_physics_process(false)
	_main.set_physics_process(false)
	var native := DisplayServer.get_name()!="headless"
	_ck(_session.peer!=null and _main.trade_active and _hud.visible,"actual Trade Main is active and visible")
	if native:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	print("HUD QA world ready, HUD ",_hud.size," mouse ",Input.mouse_mode)
	var shore := Session.DRINK_AT
	# Optional live shoreline patch is discovered without requiring it for .6.
	if _session.has_method("trade_intake_probe") and ResourceLoader.exists("res://gameplay/shore_intake_geometry.gd"):
		var wet: GDScript = load("res://gameplay/shore_intake_geometry.gd")
		shore = wet.edge_at_x(wet.CENTER_X,_session._local_water_surface())+Vector2(0,.27)
	_look(shore,Vector3(2.6,.68,-3.65))
	await _settle()
	if not _before:
		_geometry("shore")
		_ck(_key_shown("E","Зачерпнуть у кромки") and not _key_shown("1"),"only genuine E shown at valid water access")
		_ck(_hud._vessel.text=="Кокос" and _hud._cargo.text=="0 л / 0,5 л" and _hud._tank.text=="0 л / 12 л",
			"exact starter gear, carried water and shared tank strings")
	print("HUD QA shore settled")
	await _take("shore")
	if native:
		_ck(Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"mouse captured through actual gameplay mode")
		_key(KEY_E)
		_ck(_session.cargo[0]==500,"keyboard E really filled head/authority cargo")
		_look(Balance.TRADE_TANK,Vector3(-2,.82,-.7))
		_key(KEY_E)
		_ck(_session.cargo[0]==0 and _session.tank_units==500,"keyboard E really poured into common tank")
	_session.tank_units = 7750
	_session.register_tokens = 13*Session.TradeRules.SUBUNITS_PER_TOKEN
	_session.tokens = 88*Session.TradeRules.SUBUNITS_PER_TOKEN
	_session.trade_tool_tiers[0] = 2
	_session.scoop_masks[0] = 2
	# .11 exports its handbelt from authority. Set up the original hose fixture
	# through the same workshop assignment/selection used by live players.
	_session.positions[1] = Balance.TRADE_SHOP
	_session.hand_assign_local(2,3)
	_session.hand_slot_local(2)
	_session.cargo[0] = 3250
	var register := Balance.TRADE_REGISTER + Vector2(0,.58)
	_look(register,Vector3(-.2,.88,-2.35))
	await _settle()
	if not _before:
		_geometry("register")
		_ck(_key_shown("F","Забрать") and _key_shown("E","Продать"),"two actual cashier operations have different keycaps")
		_ck(_hud._vessel.text=="Заборный шланг" and "3,25 л" in _hud._cargo.text
			and "7,75 л" in _hud._tank.text,"no invented alternate slot or rounded water")
		_ck(_hud._till_meter.value>0.0 and _hud._tank_meter.value>0.0,
			"real till/tank fills shown without overlaying exact numbers")
	await _take("register")
	if native:
		_key(KEY_F)
		_ck(_session.register_tokens==0 and _session.tokens==101*Session.TradeRules.SUBUNITS_PER_TOKEN,"original F takes exact cash")
	_session.market.route = 0
	_session.market.built = Session.Growth.PIPE_PRICES[0].size()
	_session.market.pressure = 47
	_look(_session.market_work_position(),Vector3(-.32,.68,-1.30))
	await _settle()
	if not _before:
		_ck(_key_shown("P","Промыть"),"existing working P is visible at service socket")
	if native:
		_key(KEY_P)
		_ck(_session.market.pressure==100,"original P restores pressure")
	_look(register,Vector3(-.2,.88,-2.35))
	if _session.has_method("visual_day_ms") and ResourceLoader.exists("res://gameplay/isle_day_clock.gd"):
		_session._day_clock._host_ms = 22.0*3600000.0
		_main._day_lighting.update(_main.trade_island,_main.main_sun,22.0*3600000.0,_session.thirst_weather,0.0,true)
	else:
		# Baseline .6 has no day clock: real environment lit as a low-light fixture.
		var camera: Camera3D = _main.view_camera
		camera.environment = camera.environment.duplicate(true)
		camera.environment.background_mode = Environment.BG_COLOR
		camera.environment.background_color = Color("#132638")
		camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		camera.environment.ambient_light_color = Color("#576482")
		camera.environment.ambient_light_energy = .42
		_main.main_sun.light_color = Color("#95adcf")
		_main.main_sun.light_energy = .09
	await _settle()
	await _take("night")
	if not _before:
		# Confirm a wide/short window and room-service's off-centre photo-safe
		# lane. State supplied is still the actual gameplay snapshot, only flag is
		# set to prove reserved center geometry without committing a photo event.
		var ordinary: Dictionary = _hud._state.duplicate()
		var without_center: Dictionary = ordinary.duplicate()
		without_center.photo_clear_center = true
		_hud.apply_state(without_center)
		await _settle()
		_geometry("photo-safe",true)
		if root.size.x==960 and root.size.y<=420:
			await _take("short-photo-safe")
		_hud.apply_state(ordinary)
		_hud.set_modal_open(true)
		_ck(not _hud.visible,"existing modal switch is respected")
		_hud.set_modal_open(false)
		_ck(_hud.visible,"HUD returns after modal")
	if not _before and _main.has_method("_drive_postcard"):
		var postcard: GDScript = load("res://economy/isle_photo_postcard.gd")
		_look(postcard.STANDS[0],postcard.target(0))
		_main._drive_postcard(0.0)
		await _settle()
		_ck(_main.postcard_hud.visible and _hud._viewfinder_visible,"real .7 viewfinder activates the HUD-safe lane")
		if native:
			_key(KEY_C,false)
			_ck(_main._postcard_shutter_down and _session.postcard_mask()==0,
				"real C opens existing shutter before authority awards a photo")
			var up := InputEventKey.new()
			up.physical_keycode = KEY_C
			up.keycode = KEY_C
			root.push_input(up)
			_ck(not _main._postcard_shutter_down,"C release still closes existing shutter")
		_main.postcard_hud.show_notice("Проверьте рамку и попробуйте ещё раз.")
		_main._drive_postcard(0.0)
		await _settle()
		_geometry("postcard-active",true)
		var frame: Control = _main.postcard_hud
		var precise := [frame._caption.get_global_rect(),
			frame._toast.get_global_rect().merge(frame._receipt_subtitle.get_global_rect()).grow(7)]
		for card in [_hud._ticket,_hud._ocean,_hud._gear,_hud._tank_card,_hud._money,_hud._action]:
			if card.visible:
				for rect in precise:
					_ck(not card.get_global_rect().intersects(rect),"real photo caption and receipt clear of "+card.name)
		await _take("postcard")
	print("ISLAND HUD MAIN ",DisplayServer.get_name()," size=",root.size," checks=",_checks," failures=",_failures," baseline=",_before)
	_session.close("")
	quit(0 if _failures==0 else 1)
