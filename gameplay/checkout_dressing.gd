extends Node3D
## Decorative checkout dressing. No collision, input, or authoritative state.

const Harbour19=preload("res://gameplay/harbour19_art.gd")
var _market19:Node3D
var _sign18:Array[Node3D]=[]
const Joinery = preload("res://gameplay/harbor_joinery.gd")
const WoodShader = preload("res://gameplay/coast_surface_wood.gdshader")
const StallCanopy = preload("res://gameplay/harbor_canvas.gd")
const Balance = preload("res://economy/balance.gd")
var navy := _finish("#224f62", 0.63)
var teal := _finish("#377f86", 0.64)
var cream := _finish("#fff0cf", 0.77)
var coral := _finish("#de694d", 0.69)
var gold := _finish("#daa747", 0.36, 0.28)
var brass := _finish("#9f6738", 0.48, 0.30)
const CheckoutDisplay = preload("res://gameplay/checkout_display.gd")
var _readout: CheckoutDisplay
var _display_state := ["", "", "", false]
var _event_text := ""
var _event_label: Label3D
var _event_pill: Node3D
var _photo_markers: Node3D
var _photo_active := false
const STAGE_NODES := ["PalmShelter", "BoardwalkStall", "HarborShop", "MerchantStall", "WaterPavilion", "BottleStation", "Waterworks", "HarborWaterHall", "WaterTerminal", "OceanStation"]
const SIGN_NAMES := ["", "ВОДНЫЙ ЛАРЁК", "ЛАВКА У ПРИЧАЛА", "ЛАВКА КУПЦА", "ВОДНЫЙ ПАВИЛЬОН", "ПУНКТ РОЗЛИВА", "ЦЕХ ВОДЫ", "ГАВАНЬ ВОДЫ", "ТЕРМИНАЛ", "ОКЕАНСКАЯ СТАНЦИЯ"]
var _stage_level := 0
var _stage_art: Node3D
var _register_level := 0
var _register_art: Node3D
var _cash_tray: Node3D
var _receipt: Node3D
var _tray_rest := Vector3.ZERO
var _receipt_rest := Vector3.ZERO
var _tray_coins: Array[MeshInstance3D] = []
var _till_has_coins := false
var _cash_motion: Tween
var _receipt_motion: Tween

func _ready() -> void:
	var till := Vector3(Balance.TRADE_REGISTER.x, 0.0, Balance.TRADE_REGISTER.y)
	var kiosk := till + Vector3(0.45, 0.0, -0.30)
	_market19=Harbour19.model("WaterMarket.gltf",[
		"Stall","Marquee","ServiceCounter","CashDrawer","TillTokens","SpareBottles","BottleRack","Linen"],{
		"SOCKET_Receipt":Vector3(.307,.832,.268),"SOCKET_CashTray":Vector3(.03,.832,.199),
		"SOCKET_E_approach":Vector3(-.45,0,.30),"SOCKET_WasherPadA":Vector3(-.49,.817,.485),
		"SOCKET_WasherPadB":Vector3(-.22,.817,.507),"SOCKET_WasherPadC":Vector3(.08,.817,.479)})
	if _market19:
		_market19.name="HarbourServiceCounter"
		_market19.position=kiosk
		add_child(_market19)
	var before_sign:=get_child_count()
	preload("res://gameplay/boardwalk_print/printed_sign.gd").cashier(self,kiosk)
	for piece in get_children().slice(before_sign):
		_sign18.append(piece as Node3D)
	_build_stall(kiosk)
	_build_register_tier(kiosk)

	# Small numbered service plaque on the kiosk fascia.
	if not _market19:
		var badge := kiosk + Vector3(0.16, 0.56, 0.459)
		_capsule(badge, 0.27, 0.069, 0.027, teal)
		_coin(badge + Vector3(-0.174, 0, 0.021), 0.041)
		_label("ВОДА", badge + Vector3(0.047, 0.004, 0.021), 35, 0.0025)

	# Shallow counting tray on the counter; decorative tokens are not the balance.
	var tray := kiosk + Vector3(0.03, 0.832, 0.199)
	_cash_tray = Node3D.new()
	_cash_tray.name = &"SlidingCashTray"
	_cash_tray.position = tray
	_tray_rest = tray
	add_child(_cash_tray)
	if not _market19:
		var first_tray_piece := get_child_count()
		_box(tray, Vector3(0.22, 0.031, 0.158), navy)
		for x: float in [-0.102, 0.102]:
			_box(tray + Vector3(x, 0.025, 0), Vector3(0.016, 0.026, 0.151), teal)
		for z: float in [-0.072, 0.072]:
			_box(tray + Vector3(0, 0.025, z), Vector3(0.219, 0.026, 0.015), teal)
		for index in 3:
			_tray_coins.append(_disk(tray + Vector3(-0.055, 0.023 + index * 0.009, -0.013), 0.032, 0.008, gold))
		_tray_coins.append(_disk(tray + Vector3(0.04, 0.022, 0.020), 0.035, 0.009, gold))
		for piece in get_children().slice(first_tray_piece):
			piece.reparent(_cash_tray, true)
	else:
		var authored_tray:=_market19.find_child("CashDrawer",true,false) as MeshInstance3D
		var coins:=_market19.find_child("TillTokens",true,false) as MeshInstance3D
		authored_tray.owner=null
		coins.owner=null
		authored_tray.reparent(_cash_tray,true)
		coins.reparent(_cash_tray,true)
		_tray_coins.append(coins)
	_set_tray_coins(false)
	_make_receipt(kiosk + Vector3(0.307, 0.832, 0.268))

	# Mounted on the player-side left post, below the large CASHA sign.
	# Keep this away from the NPC line on the right and above the keypad.
	var panel := kiosk + Vector3(-0.25, 1.21, 0.395)
	var backing := _finish("#162d38", 0.82)
	backing.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if not _market19:
		_box(panel + Vector3(-0.36, 0, -0.035), Vector3(0.10, 0.064, 0.11), navy)
	# A small order slip on a timber clipboard, plus a separate cash strip.
	# The atlas repaints only when the sale state changes; neither surface emits light.
	var wood := _wood_surface("#725039", "#a57a4c", 0.55, 1)
	var clip := _finish("#a98f6c", 0.52, 0.52)
	if not _market19:
		_box(panel + Vector3(0, 0.015, 0), Vector3(0.681, 0.232, 0.043), wood)
	var print_layer := SubViewport.new()
	print_layer.name = "CheckoutScreen"
	print_layer.size = CheckoutDisplay.RES
	print_layer.disable_3d = true
	print_layer.gui_disable_input = true
	print_layer.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(print_layer)
	_readout = CheckoutDisplay.new()
	print_layer.add_child(_readout)
	var order_face := panel + Vector3(0, 0.012, 0.024)
	if not _market19:
		_box(order_face + Vector3(0.003, -0.007, -0.001), Vector3(0.617, 0.198, 0.006), _finish("#cfb990", 0.98))
	_printed_checkout_face(&"CheckoutReadout", order_face + Vector3(0, 0, 0.004),
		Vector2(0.609, 0.197), print_layer, 0.0, 0.70)
	if not _market19:
		for x in [-0.241, 0.241]:
			_box(order_face + Vector3(x, 0.099, 0.007), Vector3(0.047, 0.027, 0.019), clip)
	var tally := panel + Vector3(0, -0.145, 0)
	if not _market19:
		_box(tally, Vector3(0.455, 0.074, 0.042), wood)
	_printed_checkout_face(&"CheckoutTillStrip", tally + Vector3(0, 0, 0.024),
		Vector2(0.429, 0.058), print_layer, 0.74, 0.26)
	_refresh_display()

	# Small add-on above the two regular rows; the keypad and awning stay clear.
	var event_center := panel + Vector3(0.0, 0.205, 0.0)
	_event_pill = Node3D.new()
	add_child(_event_pill)
	var event_plate := _box(event_center, Vector3(0.765, 0.116, 0.033), backing)
	var event_accent := _box(event_center + Vector3(-0.365, 0, 0.020), Vector3(0.014, 0.076, 0.007), gold)
	_event_label = _label("", event_center + Vector3(0.010, 0, 0.023), 32, 0.00155)
	for piece: Node3D in [event_plate, event_accent, _event_label]:
		piece.reparent(_event_pill)
	_refresh_event_prompt()

	# Two inset approach indicators favor the player side, away from the NPC line.
	for i in 2:
		var step := _on_ground(till + Vector3(-0.48, 0, 0.50 + i * 0.31), .025)
		_chevron(step, coral if i == 0 else teal)
	_build_photo_markers(till)

func _printed_checkout_face(title: StringName, at: Vector3, size: Vector2, imprint: SubViewport, uv_y: float, uv_h: float) -> void:
	var face := MeshInstance3D.new()
	face.name = title
	var quad := QuadMesh.new()
	quad.size = size
	face.mesh = quad
	var material := StandardMaterial3D.new()
	material.albedo_texture = imprint.get_texture()
	material.uv1_scale = Vector3(1, uv_h, 1)
	material.uv1_offset = Vector3(0, uv_y, 0)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	material.roughness = 1.0
	material.metallic_specular = 0.0
	face.material_override = material
	face.position = at
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(face)

## Shelter, stall and shop use the same service counter and gameplay anchor.
func _make_receipt(at: Vector3) -> void:
	if not _market19:
		var printer := _finish("#394b4b", 0.74)
		_box(at + Vector3(0, 0.019, -0.055), Vector3(0.115, 0.040, 0.09), printer)
		_box(at + Vector3(0, 0.026, -0.010), Vector3(0.088, 0.006, 0.004), navy)
	_receipt = Node3D.new()
	_receipt.name = &"SaleReceipt"
	add_child(_receipt)
	_receipt.position = at
	_receipt_rest = at
	var size := get_child_count()
	_box(at, Vector3(0.080, 0.003, 0.104), cream)
	for i in 3:
		_box(at + Vector3(-0.006, 0.0019, -0.014 + i * 0.018), Vector3(0.046 - 0.005 * i, 0.001, 0.003), teal)
	for piece in get_children().slice(size):
		piece.reparent(_receipt, true)
	_receipt.hide()

func update_till_art(tokens: int, sale: bool, collection: bool) -> void:
	_till_has_coins = tokens > 0
	if not is_instance_valid(_cash_tray):
		return
	if collection:
		if _cash_motion:
			_cash_motion.kill()
		_set_tray_coins(true)
		_cash_motion = create_tween().set_trans(Tween.TRANS_SINE)
		_cash_motion.tween_property(_cash_tray, "position:z", _tray_rest.z + 0.068, 0.16).set_ease(Tween.EASE_OUT)
		_cash_motion.tween_interval(0.13)
		_cash_motion.tween_callback(func(): _set_tray_coins(_till_has_coins))
		_cash_motion.tween_interval(0.18)
		_cash_motion.tween_property(_cash_tray, "position:z", _tray_rest.z, 0.28).set_ease(Tween.EASE_IN_OUT)
	elif not _cash_motion or not _cash_motion.is_running():
		_set_tray_coins(_till_has_coins)
	if sale and is_instance_valid(_receipt):
		if _receipt_motion:
			_receipt_motion.kill()
		_receipt.position = _receipt_rest - Vector3.BACK * 0.057
		_receipt.show()
		_receipt_motion = create_tween()
		_receipt_motion.tween_property(_receipt, "position:z", _receipt_rest.z + 0.038, 0.26)
		_receipt_motion.tween_interval(1.3)
		_receipt_motion.tween_property(_receipt, "position:z", _receipt_rest.z - 0.057, 0.14)
		_receipt_motion.tween_callback(func():
			_receipt.hide()
		)

func _set_tray_coins(shown: bool) -> void:
	for piece in _tray_coins:
		piece.visible = shown

func reset_interaction_motion() -> void:
	if _cash_motion:
		_cash_motion.kill()
	if _receipt_motion:
		_receipt_motion.kill()
	if is_instance_valid(_cash_tray):
		_cash_tray.position = _tray_rest
	if is_instance_valid(_receipt):
		_receipt.hide()
		_receipt.scale = Vector3.ONE

func set_stall_level(level: int) -> void:
	var next := clampi(level, 0, STAGE_NODES.size() - 1)
	if next == _stage_level and is_instance_valid(_stage_art):
		return
	_stage_level = next
	if is_node_ready():
		_build_stall(Vector3(Balance.TRADE_REGISTER.x + 0.45, 0, Balance.TRADE_REGISTER.y - 0.30))

func _build_stall(p: Vector3) -> void:
	if is_instance_valid(_stage_art):
		remove_child(_stage_art)
		_stage_art.queue_free()
	_stage_art = Node3D.new()
	_stage_art.name = STAGE_NODES[_stage_level]
	add_child(_stage_art)
	var old_count := get_child_count()
	# Ranks 1–2 remain a rickety shelter and a joiner's stall; the cash hardware is already
	# the new working model. The proper harbour building opens at rank 3.
	if _market19:
		var built:=_stage_level>=2
		for piece in _sign18: piece.visible=not built
		for row in [["Stall",2],["Marquee",2],["Linen",3],["BottleRack",4],["SpareBottles",5]]:
			_market19.find_child(row[0],true,false).visible=_stage_level>=row[1]
		if built:
			_finish_harbour_rank19(p)
			while get_child_count()>old_count:
				(get_child(old_count) as Node3D).reparent(_stage_art,false)
			return
	var wood := _wood_surface("#88603f", "#b69877", 0.72 if _stage_level == 0 else 0.34, 1)
	var wood_light := _wood_surface("#aa7c48", "#c5a783", 0.66 if _stage_level == 0 else 0.31, 1)
	var wood_dark := _wood_surface("#5c4635", "#9d8567", 0.51, 0)
	var rope := _finish("#ead1a0", 0.97)
	var face := _wood_surface("#3e7177", "#80a29a", 0.24, 1)
	var pale_teal := _wood_surface("#5b8f89", "#99b0a3", 0.23, 1)
	var metal := _finish("#a77d42", 0.40, 0.56) if _stage_level == 8 else (_finish("#b6c6c5", 0.40, 0.30) if _stage_level == 9 else _finish("#526264", 0.47, 0.24))
	var screen := _finish("#80c9a4", 0.36)
	# Surface and front edge align with the original counter and props at all tiers.
	_counter_top(p, wood_light, wood_dark)
	for x: float in [-0.65, 0.65]:
		for z: float in [-0.36, 0.36]:
			var h := 1.77 + z * 0.13
			if _stage_level == 0:
				var upper := Vector3(x + x * 0.031 + z * 0.026, h, z + 0.017)
				_stall_pole(p + Vector3(x, 0.022, z), p + upper, 0.048, 0.035, wood)
				for k in 3:
					_disk(p + upper + Vector3(0, -0.035 - 0.015 * k, 0), 0.043, 0.009, rope)
			else:
				_fitted(p + Vector3(x, 0.91, z), Vector3(0.103, 1.79, 0.103), face if _stage_level >= 2 else wood)
				_box(p + Vector3(x, 0.073, z), Vector3(0.126, 0.12, 0.126), metal)
	if _stage_level == 0:
		for i in 5:
			var slat := _box(p + Vector3(-0.57 + i * 0.277, 0.388 + sin(i * 3.17) * 0.022, 0.37), Vector3(0.236, 0.665, 0.064), wood if i % 2 == 0 else wood_light)
			slat.rotation.z = sin((i + 1) * 2.45) * 0.034
		for z: float in [-0.37, 0.37]:
			_stall_pole(p + Vector3(-0.77, 1.77 + z * 0.13, z), p + Vector3(0.78, 1.777 + z * 0.13, z), 0.031, 0.024, wood_light)
		_loose_canvas(p)
		_salvage_details(p, wood, wood_light, rope, metal)
	elif _stage_level == 1:
		for i in 9:
			_box(p + Vector3(-0.624 + i * 0.156, 0.407, 0.37), Vector3(0.146, 0.64, 0.080), wood if i % 3 == 0 else wood_light)
		var awning := StallCanopy.new()
		awning.position = p
		add_child(awning)
		awning.build(Color("#b7744f"), true)
		_joiner_details(p, wood_dark, wood_light, wood, metal)
		for z: float in [-0.35, 0.35]:
			_box(p + Vector3(0, 1.762, z), Vector3(1.51, 0.115, 0.082), wood)
	else:
		for i in 9:
			_box(p + Vector3(-0.624 + i * 0.156, 0.413, 0.37), Vector3(0.146, 0.63, 0.084), pale_teal if i % 3 == 0 else face)
		var fascia := metal if _stage_level >= 8 else cream
		for y: float in [0.115, 0.705]:
			_box(p + Vector3(0, y, 0.411), Vector3(1.44, 0.062, 0.039), fascia)
		# Broad gable and back cabinet silhouette, with a fully open service side.
		if _stage_level >= 4:
			_extended_roof(p, metal)
		else:
			for side: float in [-1, 1]:
				var roof := _fitted(p + Vector3(0, 1.956, side * 0.265), Vector3(1.72, 0.097, 0.628), coral)
				roof.rotation.x = side * 0.30
				var edge := _box(p + Vector3(0, 1.866, side * 0.546), Vector3(1.76, 0.066, 0.067), cream)
				edge.rotation.x = side * 0.30
				for seam_x in [-0.69, -0.414, -0.138, 0.138, 0.414, 0.69]:
					var seam := _fitted(p + Vector3(seam_x, 2.008, side * 0.275), Vector3(0.018, 0.022, 0.599), _finish("#ba6650", 0.65), 0.007)
					seam.rotation.x = side * 0.30
			_box(p + Vector3(0, 2.064, 0), Vector3(1.79, 0.085, 0.105), brass)
		_box(p + Vector3(0, 1.126, -0.369), Vector3(1.19, 0.684, 0.060), face)
		for y: float in [1.052, 1.395]:
			_box(p + Vector3(0, y, -0.302), Vector3(1.19, 0.049, 0.146), wood_light)
		_box(p + Vector3(0, 1.76, 0.36), Vector3(1.52, 0.125, 0.092), navy)
		_station_details(p, face, wood_dark, pale_teal, metal)
		if _stage_level >= 3:
			_advanced_stage(p, metal)
	# Original till and sample-cylinder footprints retained.
	if not _market19:
		_box(p + Vector3(-0.31, 0.858, 0.17), Vector3(0.33, 0.085, 0.27), navy)
		var panel := _box(p + Vector3(-0.31, 0.929, 0.10), Vector3(0.28, 0.105, 0.036), navy)
		panel.rotation_degrees.x = -12.0
		_box(p + Vector3(-0.31, 0.939, 0.122), Vector3(0.205, 0.047, 0.012), screen)
		for r in 3:
			for c in 4:
				_box(p + Vector3(-0.381 + c * 0.043, 0.909, 0.173 + r * 0.035), Vector3(0.029, 0.014, 0.021), cream if c < 3 else screen)
		_disk(p + Vector3(0.33, 0.83, 0.16), 0.115, 0.052, metal)
	if _stage_level > 0:
		var name_center := p + Vector3(0, 2.147 if _stage_level <= 3 else 2.190, 0.277 if _stage_level <= 3 else 0.595)
		for x: float in [-0.37, 0.37]:
			_fitted(name_center + Vector3(x, -0.107, -0.03), Vector3(0.049, 0.23, 0.081), face)
		var frame := gold if _stage_level == 8 else (_finish("#dee8e9", 0.43, 0.24) if _stage_level == 9 else cream)
		var enamel := _finish("#614027", 0.62, 0.16) if _stage_level == 8 else (_finish("#215465", 0.48, 0.22) if _stage_level == 9 else navy)
		_capsule(name_center, 0.55, 0.112, 0.072, frame)
		_capsule(name_center + Vector3(0, 0, 0.041), 0.532, 0.094, 0.023, enamel)
		_coin(name_center + Vector3(-0.402, 0, 0.06), 0.065)
		var words: String = SIGN_NAMES[_stage_level]
		var sign_pixels := 0.00172
		if _stage_level >= 3:
			var width := ThemeDB.fallback_font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x
			sign_pixels = minf(sign_pixels, 0.773 / maxf(1, width))
		_label(words, name_center + Vector3(0.059, 0.002, 0.060), 48, sign_pixels)
	# Existing dressing helpers initially attach to self. Put only new geometry in the replaceable group.
	while get_child_count() > old_count:
		(get_child(old_count) as Node3D).reparent(_stage_art, false)

# An enamel service plaque, fittings and pennants mount below the worktop and on the
# outside eaves, not in the order-slip face, washer pads or service side.
func _finish_harbour_rank19(p:Vector3)->void:
	var name_at:=p+Vector3(0,.438,.482)
	var edge:=gold if _stage_level==8 else (cream if _stage_level==9 else brass)
	_fitted(name_at,Vector3(.76,.117,.020),edge,.008)
	_fitted(name_at+Vector3(0,0,.0105),Vector3(.738,.099,.009),navy,.004)
	var label:=_label(SIGN_NAMES[_stage_level],name_at+Vector3(0,.004,.020),34,.00104)
	label.modulate=Color("#ffecc3")
	var n:=_stage_level-1
	for i in n:
		_fitted(name_at+Vector3((i-(n-1)*.5)*.045,-.076,.007),Vector3(.032,.014,.013),edge,.003)
	if _stage_level>=6:
		# Two nautical signal pennants hang from the outer eaves as the waterworks grows.
		for side in [-1,1]:
			var attach:=p+Vector3(.698*side,1.869,-.296)
			_stall_pole(attach,attach+Vector3(0,0,.265),.012,.012,brass)
			var pennant:=_fitted(attach+Vector3(0,-.139,.139),Vector3(.012,.258,.174),
				teal if _stage_level<=7 else edge,.005)
			pennant.rotation.z=side*.035
	if _stage_level>=7:
		var plaque:=name_at+Vector3(0,-.176,-.002)
		_capsule(plaque,.140,.038,.016,navy)
		_label("ПОРТ • %02d"%(_stage_level+1),plaque+Vector3(0,0,.015),28,.00073)

func _stall_pole(a: Vector3, b: Vector3, low: float, high: float, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = high
	mesh.bottom_radius = low
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 10
	mesh.rings = 0
	var pole := _place(mesh, material, a.lerp(b, 0.5))
	pole.quaternion = Quaternion(Vector3.UP, (b - a).normalized())

func _loose_canvas(p: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for row in 12:
		for col in 24:
			var patch := row >= 3 and row < 8 and col >= 14 and col < 20
			var shade := Color("#b38e61") if patch else Color("#d4bb90")
			for corner in [Vector2i(col, row), Vector2i(col + 1, row), Vector2i(col, row + 1), Vector2i(col + 1, row), Vector2i(col + 1, row + 1), Vector2i(col, row + 1)]:
				var u := float(corner.x) / 24.0
				var v := float(corner.y) / 12.0
				var loose_edge := pow(smoothstep(0.82, 1.0, v), 1.6) * (0.024 + 0.076 * pow(sin(u * PI), 1.4))
				var y := 1.779 + (v - 0.5) * 0.114 - sin(v * PI) * (0.047 + 0.057 * sin(u * PI)) - loose_edge
				var z := lerpf(-0.442, 0.529, v) + sin(u * 18.0) * 0.027 * absf(v * 2.0 - 1.0)
				st.set_color(shade.darkened(0.059 * sin(u * 7.0) * sin(v * PI)))
				st.set_uv(Vector2(u, v))
				st.add_vertex(Vector3(lerpf(-0.795, 0.795, u), y, z))
	st.index()
	st.generate_normals()
	var shader := Shader.new()
	shader.code = StallCanopy.CLOTH
	var fabric := ShaderMaterial.new()
	fabric.shader = shader
	fabric.set_shader_parameter("microdetail", StallCanopy.MICRODETAIL)
	_place(st.commit(), fabric, p)

func _counter_top(p: Vector3, pale: Material, base: Material) -> void:
	# Leave the original serving height/leading edge unchanged.
	_fitted(p + Vector3(0, 0.747, 0.045), Vector3(1.48, 0.048, 0.72), base)
	for z in [-0.221, -0.045, 0.131, 0.307]:
		var color := "#bd945f" if _stage_level == 0 else ("#d5a878" if _stage_level == 1 else "#d2ad81")
		var top := _wood_surface(color, "#d5b68f", 0.68 if _stage_level == 0 else 0.28, 0)
		_fitted(p + Vector3(0, 0.793, z), Vector3(1.473, 0.047, 0.171), top if z != 0.131 else pale, 0.008)
	_fitted(p + Vector3(0, 0.765, 0.414), Vector3(1.48, 0.047, 0.039), base, 0.006)

func _salvage_details(p: Vector3, wood: Material, worn: Material, cord: Material, metal: Material) -> void:
	# A patched, field-made booth: independent plank thickness/tilt and fastener heads.
	var strap_wood := _wood_surface("#9a7951", "#ba966d", 0.77, 0)
	for y in [0.19, 0.624]:
		_fitted(p + Vector3(0, y, 0.406), Vector3(1.284, 0.072, 0.035), strap_wood, 0.008)
		for x in [-0.561, -0.277, 0.0, 0.28, 0.559]:
			var nail := _disk(p + Vector3(x, y + sin(x * 12.0) * 0.012, 0.425), 0.011, 0.010, metal)
			nail.rotation.x = PI * 0.5
	for x: float in [-0.65, 0.65]:
		for z: float in [-0.36, 0.36]:
			for i in 4:
				var wrap := _disk(p + Vector3(x * 1.019, 0.679 + i * 0.010, z), 0.056, 0.009, cord)
				wrap.rotation.z = 0.07 if i % 2 == 0 else -0.05
		_brace(p + Vector3(x * 1.017, 1.382, 0.37), p + Vector3(x * 0.67, 1.720, 0.37), 0.054, wood)
	var plate_center := p + Vector3(-0.02, 1.655, 0.461)
	for i in 2:
		var hand_cut := _fitted(plate_center + Vector3(i * 0.013, (i - 0.5) * 0.082, 0), Vector3(1.01 - i * 0.063, 0.102, 0.064), worn, 0.011)
		hand_cut.rotation.z = 0.035 if i == 0 else -0.027
	for x in [-0.424, 0.418]:
		_brace(plate_center + Vector3(x, 0.066, 0.002), plate_center + Vector3(x * 1.06, 0.183, -0.015), 0.015, cord)
		var pin := _disk(plate_center + Vector3(x, 0.041, 0.037), 0.016, 0.008, metal)
		pin.rotation.x = PI * 0.5
	var ink := _label("ВОДА ЗДЕСЬ", plate_center + Vector3(0.001, -0.004, 0.04), 54, 0.00216)
	ink.modulate = Color("#283c38")
	ink.rotation.z = -0.018

func _joiner_details(p: Vector3, post: Material, panel: Material, base: Material, metal: Material) -> void:
	# A purpose-built stall: panel frames, braces and a towel kept behind the counter.
	for x in [-0.674, -0.215, 0.236, 0.674]:
		_fitted(p + Vector3(x, 0.394, 0.416), Vector3(0.049, 0.559, 0.042), post, 0.008)
	for y in [0.123, 0.672]:
		_fitted(p + Vector3(0, y, 0.416), Vector3(1.392, 0.070, 0.045), post, 0.008)
	for x in [-0.446, 0.006, 0.453]:
		_fitted(p + Vector3(x, 0.298, 0.416), Vector3(0.405, 0.161, 0.016), panel, 0.009)
	for side: int in [-1, 1]:
		var x := 0.645 * side
		_brace(p + Vector3(x, 1.508, 0.365), p + Vector3(x - side * 0.260, 1.760, 0.365), 0.061, base)
		var rivet := _disk(p + Vector3(x, 1.560, 0.409), 0.016, 0.009, metal)
		rivet.rotation.x = PI * 0.5
	_fitted(p + Vector3(0.08, 1.193, -0.337), Vector3(0.87, 0.052, 0.214), post, 0.009)
	for x in [-0.30, 0.39]:
		_brace(p + Vector3(x, 1.013, -0.382), p + Vector3(x, 1.172, -0.27), 0.051, base)
	for j in 3:
		var center := p + Vector3(0.06 + j * 0.138, 1.256, -0.350)
		_disk(center, 0.044, 0.097, cream if j == 1 else teal)
		_disk(center + Vector3.UP * 0.048, 0.043, 0.016, base)
	var towel := _fitted(p + Vector3(-0.23, 1.122, -0.215), Vector3(0.173, 0.197, 0.015), _finish("#e0c899", 0.96), 0.006)
	towel.rotation.z = 0.05

func _station_details(p: Vector3, post: Material, support: Material, panel: Material, metal: Material) -> void:
	for x in [-0.647, -0.219, 0.219, 0.647]:
		_fitted(p + Vector3(x, 0.401, 0.420), Vector3(0.042, 0.598, 0.024), post, 0.006)
	for x in [-0.423, 0.0, 0.423]:
		_fitted(p + Vector3(x, 0.356, 0.427), Vector3(0.342, 0.359, 0.026), panel, 0.017)
		for z in [-0.008, 0.008]:
			_fitted(p + Vector3(x, 0.449 + z, 0.445), Vector3(0.078, 0.011, 0.015), metal, 0.004)
	# Tall calibrated water column lives at back-right, leaving the front sample cylinder and event pad clear.
	var v := p + Vector3(0.43, 0.0, -0.318)
	var body := _finish("#79bbae", 0.21, 0.07)
	var pane := _finish("#cbf1df", 0.19)
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.albedo_color.a = 0.22
	_disk(v + Vector3.UP * 1.179, 0.099, 0.229, body)
	var glass := _disk(v + Vector3.UP * 1.240, 0.106, 0.351, pane)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for y in [1.052, 1.431]:
		_disk(v + Vector3.UP * y, 0.123, 0.081, metal)
		_disk(v + Vector3.UP * (y - 0.038), 0.117, 0.017, support)
	_fitted(v + Vector3(0.097, 1.242, 0.076), Vector3(0.044, 0.329, 0.028), navy, 0.007)
	for i in 7:
		var width := 0.017 if i % 2 == 0 else 0.010
		_fitted(v + Vector3(0.096, 1.101 + i * 0.045, 0.094), Vector3(width, 0.006, 0.006), cream, 0.001)
	_stall_pole(v + Vector3.UP * 1.45, v + Vector3.UP * 1.541, 0.032, 0.032, metal)
	_stall_pole(v + Vector3.UP * 1.541, v + Vector3(-0.235, 1.541, 0), 0.032, 0.032, metal)
	_stall_pole(v + Vector3(-0.235, 1.541, 0), v + Vector3(-0.235, 1.449, 0), 0.031, 0.031, brass)
	var metal_band := _finish("#a8b6af", 0.49, 0.20)
	for i in 4:
		var x := -0.446 + 0.132 * i
		var rack := p + Vector3(x, 1.106, -0.270)
		_disk(rack, 0.044, 0.136, cream if i % 2 == 0 else panel)
		_disk(rack + Vector3.UP * 0.068, 0.046, 0.017, metal_band)
	_fitted(p + Vector3(-0.133 if _stage_level >= 5 else -0.194, 1.517, -0.325), Vector3(0.586, 0.184, 0.069), navy, 0.013)
	_label("МЕРНАЯ СТАНЦИЯ", p + Vector3(-0.133 if _stage_level >= 5 else -0.194, 1.517, -0.283), 43, 0.00140)

func _wood_surface(tone: String, edge: String, age: float, axis: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WoodShader
	mat.set_shader_parameter("microdetail", StallCanopy.MICRODETAIL)
	mat.set_shader_parameter("warm_color", Color(tone))
	mat.set_shader_parameter("faded_color", Color(edge))
	mat.set_shader_parameter("age", age)
	mat.set_shader_parameter("grain_axis", axis)
	return mat

func _fitted(at: Vector3, size: Vector3, material: Material, radius := 0.012) -> MeshInstance3D:
	return _place(Joinery.make(size, radius), material, at)

func _brace(a: Vector3, b: Vector3, size: float, material: Material) -> void:
	var direction := b - a
	var part := _fitted(a.lerp(b, 0.5), Vector3(size, direction.length(), size), material, size * 0.136)
	part.quaternion = Quaternion(Vector3.UP, direction.normalized())

func _advanced_stage(p: Vector3, metal: Material) -> void:
	var mint := _finish("#7ab9ad", 0.53, 0.16)
	var oxide := _finish("#d1a462", 0.42, 0.38) if _stage_level == 8 else (_finish("#afc3c4", 0.43, 0.32) if _stage_level == 9 else _finish("#bc8460", 0.48, 0.26))
	var enamel := _finish("#3d777a", 0.55, 0.14)
	# Merchant retrofit: two down-turned harbor shades placed on rear corners of the service opening.
	for x in [-0.619, 0.619]:
		var origin := p + Vector3(x, 1.641, 0.297)
		_stall_pole(origin, origin + Vector3(0, 0.120, 0), 0.018, 0.018, oxide)
		_stall_pole(origin + Vector3.UP * 0.120, origin + Vector3(0, 0.120, 0.117), 0.018, 0.018, oxide)
		_lamp_shade(origin + Vector3(0, 0.076, 0.117), oxide)
	if _stage_level == 3:
		for x in [-0.625, 0.625]:
			_brace(p + Vector3(x, 0.218, 0.462), p + Vector3(x * 0.63, 0.657, 0.462), 0.060, oxide)
		return
	# Rounded metal pavilion fascia, with clean line breaks at each rib.
	for x in [-0.684, 0, 0.684]:
		_fitted(p + Vector3(x, 1.820, 0.41), Vector3(0.048, 0.237, 0.084), metal, 0.011)
	if _stage_level == 4:
		for x in [-0.53, 0.53]:
			var corner := p + Vector3(x, 0.419, 0.459)
			_fitted(corner, Vector3(0.176, 0.236, 0.028), navy, 0.012)
			for i in 3:
				_fitted(corner + Vector3(0, -0.077 + i * 0.074, 0.014), Vector3(0.131, 0.020, 0.018), mint, 0.005)
		return
	# How the shop visibly grows: an orderly label-free rack, with a second column behind the till.
	var rack := p + Vector3(-0.49, 0, -0.303)
	_conversion_column(rack, 1.393, metal, mint, oxide)
	_fitted(p + Vector3(-0.19, 1.560, -0.342), Vector3(0.215, 0.052, 0.070), metal, 0.010)
	if _stage_level == 5:
		for x in [0.405, 0.525, 0.645]:
			_disk(p + Vector3(x, 1.506, -0.301), 0.025, 0.095, cream)
			_disk(p + Vector3(x, 1.558, -0.301), 0.022, 0.018, mint)
		return
	# Waterworks level: feed header and two upright bulkheads, all behind the screen's plane.
	var header := p + Vector3(0, 1.704, -0.289)
	_stall_pole(header + Vector3.LEFT * 0.595, header + Vector3.RIGHT * 0.595, 0.041, 0.041, oxide)
	for x in [-0.545, -0.218, 0.220, 0.545]:
		_stall_pole(header + Vector3(x - 0.037,0,0), header + Vector3(x + 0.037,0,0), 0.056, 0.056, metal)
	for x in [-0.545, 0.545]:
		_stall_pole(header + Vector3(x, -0.206, 0), header + Vector3(x, 0.013, 0), 0.034, 0.034, oxide)
	if _stage_level == 6:
		for x in [-0.575, 0.575]:
			_fitted(p + Vector3(x, 2.105, -0.176), Vector3(0.187, 0.273, 0.183), metal)
			_fitted(p + Vector3(x, 2.242, -0.176), Vector3(0.234, 0.043, 0.214), oxide)
		return
	# A wave plaque and broad hanging pennants are visual branding, not a feature/power indicator.
	for side: int in [-1, 1]:
		var banner := p + Vector3(side * 0.752, 1.664, 0.379)
		_stall_pole(banner + Vector3(-0.141, 0, 0), banner + Vector3(0.142, 0, 0), 0.016, 0.016, metal)
		_pennant(banner, enamel, mint)
	if _stage_level == 7:
		var plaque := p + Vector3(-0.398, 0.429, 0.462)
		_capsule(plaque, 0.245, 0.106, 0.039, navy)
		_label("≈ ≈", plaque + Vector3(0, 0.005, 0.024), 58, 0.0025)
		return
	# Terminal: recessed warm service-light between the columns and riveted structural braces.
	_fitted(p + Vector3(0, 1.762, 0.366), Vector3(1.465, 0.112, 0.081), metal)
	var strip := _finish("#fbe3ab", 0.45)
	strip.emission_enabled = true
	strip.emission = Color("#d9ae68")
	strip.emission_energy_multiplier = 0.32
	_fitted(p + Vector3(0, 1.744, 0.411), Vector3(1.259, 0.020, 0.012), strip, 0.006)
	for x in [-0.622, 0.622]:
		_fitted(p + Vector3(x, 0.104, 0.450), Vector3(0.116, 0.171, 0.035), metal)
		_fitted(p + Vector3(x, 1.620, 0.356), Vector3(0.133, 0.183, 0.033), metal)
	if _stage_level == 8:
		_fitted(p + Vector3(-0.36, 0.341, 0.460), Vector3(0.334, 0.247, 0.052), metal, 0.013)
		for y in [0.273, 0.342, 0.412]:
			_fitted(p + Vector3(-0.36, y, 0.490), Vector3(0.265, 0.027, 0.020), navy, 0.007)
		_fitted(p + Vector3(0, 2.179, -0.250), Vector3(1.05, 0.204, 0.295), metal, 0.022)
		for x in [-0.405, -0.272, -0.135, 0, 0.135, 0.272, 0.405]:
			_fitted(p + Vector3(x, 2.187, -0.092), Vector3(0.059, 0.086, 0.016), navy, 0.007)
		return
	# Last upgrade gets a dedicated raised outline above the roof: a cast ocean-drop crest.
	var crest := p + Vector3(0, 2.488, 0.595)
	_fitted(p + Vector3(0, 2.300, 0.554), Vector3(0.192, 0.038, 0.142), metal, 0.010)
	_crest(crest, mint)
	for x in [-0.53, 0.53]:
		var badge := p + Vector3(x, 1.937, 0.528)
		_coin(badge, 0.054)

func _extended_roof(p: Vector3, metal: Material) -> void:
	var rounded := _stage_level == 4 or _stage_level == 7 or _stage_level == 9
	var cap := [Color("#63908a"), Color("#50787c"), Color("#68777a"), Color("#35767c"), Color("#bb9255"), Color("#7db7bf")][_stage_level - 4] as Color
	var surface := _finish(cap.to_html(), 0.74, 0.16)
	surface.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for ix in 14:
		for iz in 12:
			for corner in [Vector2i(ix,iz), Vector2i(ix+1,iz), Vector2i(ix,iz+1), Vector2i(ix+1,iz), Vector2i(ix+1,iz+1), Vector2i(ix,iz+1)]:
				var x := lerpf(-0.886, 0.886, float(corner.x) / 14.0)
				var z := lerpf(-0.584, 0.586, float(corner.y) / 12.0)
				st.add_vertex(Vector3(x, _roof_height(x, z, rounded), z))
	st.index()
	st.generate_normals()
	_place(st.commit(), surface, p)
	for z in [-0.584, 0.586]:
		for i in 8:
			var a := lerpf(-0.892, 0.892, i / 8.0)
			var b := lerpf(-0.892, 0.892, (i+1) / 8.0)
			_brace(p + Vector3(a, _roof_height(a, z, rounded), z), p + Vector3(b, _roof_height(b, z, rounded), z), 0.063, cream if rounded and _stage_level != 9 else metal)
	for x in [-0.77,-0.51,-0.255,0,0.255,0.51,0.77]:
		for z in [-0.55,0.0]:
			_stall_pole(p + Vector3(x, _roof_height(x, z, rounded) + 0.013, z),
				p + Vector3(x, _roof_height(x, z+0.55, rounded) + 0.013, z+0.55), 0.014, 0.014, metal)

func _roof_height(x: float, z: float, rounded: bool) -> float:
	var slope := absf(x / 0.886)
	var profile := 1.0 - slope * slope if rounded else 1.0 - slope
	if _stage_level == 9:
		profile *= 1.12
	return 1.860 + 0.229 * profile + 0.051 * z

func _lamp_shade(at: Vector3, mat: Material) -> void:
	var shade := CylinderMesh.new()
	shade.top_radius = 0.028
	shade.bottom_radius = 0.072
	shade.height = 0.065
	shade.radial_segments = 12
	_place(shade, mat, at)
	var diffuse := _finish("#f2d594", 0.4)
	diffuse.emission_enabled = true
	diffuse.emission = Color("#e0a957")
	diffuse.emission_energy_multiplier = 0.35
	_disk(at - Vector3.UP * 0.033, 0.059, 0.012, diffuse)

func _conversion_column(p: Vector3, y: float, metal: Material, liquid: Material, rim: Material) -> void:
	_disk(p + Vector3.UP * y, 0.065, 0.266, liquid)
	for cap_y in [y - 0.135, y + 0.135]:
		_disk(p + Vector3.UP * cap_y, 0.077, 0.043, metal)
		_disk(p + Vector3.UP * (cap_y + 0.016), 0.079, 0.011, rim)
	for i in 5:
		_box(p + Vector3(0.031, y - 0.082 + i * 0.041, 0.062), Vector3(0.017, 0.007, 0.009), cream)

func _pennant(p: Vector3, base: Material, emblem: Material) -> void:
	for band in 2:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for point: Vector3 in [Vector3(-0.125,0,0), Vector3(0,-0.237,0), Vector3(0.125,0,0)]:
			st.add_vertex(point if band == 0 else Vector3(point.x * 0.50, point.y * 0.47 - 0.031, point.z + 0.007))
		st.generate_normals()
		var mat := (base if band == 0 else emblem).duplicate() as StandardMaterial3D
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_place(st.commit(), mat, p)

func _crest(p: Vector3, _material: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var hues := [Color("#8ce0e2"), Color("#56adbd"), Color("#aadcd9"), Color("#487a9c"), Color("#4b8fa4"), Color("#6dc9d5")]
	var crown := Vector3(0, 0.164, 0.014)
	var keel := Vector3(0, -0.170, -0.020)
	for facet in 6:
		var a := TAU * facet / 6.0
		var b := TAU * (facet + 1) / 6.0
		var left := Vector3(cos(a) * 0.119, 0.038, sin(a) * 0.092)
		var right := Vector3(cos(b) * 0.119, 0.038, sin(b) * 0.092)
		st.set_color(hues[facet])
		st.add_vertex(crown)
		st.add_vertex(right)
		st.add_vertex(left)
		st.set_color(hues[(facet + 2) % 6])
		st.add_vertex(keel)
		st.add_vertex(left)
		st.add_vertex(right)
	st.generate_normals()
	var diamond := _finish("#ffffff", 0.31, 0.21)
	diamond.vertex_color_use_as_albedo = true
	diamond.cull_mode = BaseMaterial3D.CULL_DISABLED
	_place(st.commit(), diamond, p)

## Storefront and cash register are independently upgradeable.
func set_register_level(level: int) -> void:
	var next := clampi(level, 0, 9)
	if next == _register_level:
		return
	_register_level = next
	if is_node_ready():
		_build_register_tier(Vector3(Balance.TRADE_REGISTER.x + 0.45, 0, Balance.TRADE_REGISTER.y - 0.30))

func _build_register_tier(p: Vector3) -> void:
	if is_instance_valid(_register_art):
		remove_child(_register_art)
		_register_art.queue_free()
		_register_art = null
	if _register_level == 0:
		return
	_register_art = Node3D.new()
	_register_art.name = "RegisterTier%02d" % (_register_level + 1)
	add_child(_register_art)
	var old_count := get_child_count()
	# Under the original till, away from tray, order display, NPC lane and controls.
	var at := p + Vector3(-0.334, 0.800, 0.441)
	var w := lerpf(0.249, 0.417, float(_register_level) / 9.0)
	var base := _finish("#424b47" if _register_level <= 3 else "#284d53", 0.58, 0.25)
	var edge := brass if _register_level <= 3 else (_finish("#77958e", 0.52, 0.34) if _register_level <= 6 else _finish("#9db2aa", 0.45, 0.43))
	var tier_mark := _finish("#e1bd7c" if _register_level <= 3 else "#b1d3bd", 0.53, 0.23)
	if _register_level == 8:
		base = _finish("#704b2b", 0.57, 0.29)
		edge = _finish("#c79b53", 0.36, 0.60)
		tier_mark = _finish("#f5d894", 0.45, 0.31)
	elif _register_level == 9:
		base = _finish("#2a5969", 0.48, 0.26)
		edge = _finish("#c3d6d5", 0.36, 0.44)
		tier_mark = _finish("#a2e3dd", 0.35, 0.28)
	var h := 0.097 if _register_level <= 3 else (0.117 if _register_level <= 6 else 0.147)
	_fitted(at + Vector3(0, -h * 0.48 - 0.015, 0.002), Vector3(w, h, 0.082), base, 0.013)
	_fitted(at + Vector3(0, -h * 0.53 - 0.016, 0.048), Vector3(w - 0.019, h - 0.016, 0.020), edge, 0.009)
	_fitted(at + Vector3(-0.015, -h * 0.54 - 0.008, 0.061), Vector3(w - 0.090, h - 0.037, 0.014), navy, 0.007)
	var value := "КАССА • %02d" % (_register_level + 1)
	_label(value, at + Vector3(-0.016, -h * 0.52 - 0.007, 0.071), 34, 0.00094)
	for side: int in [-1, 1]:
		var pin := _disk(at + Vector3(side * (w * 0.5 - 0.021), -h * 0.51 - 0.009, 0.062), 0.010 if _register_level <= 3 else 0.014, 0.013, tier_mark)
		pin.rotation.x = PI * 0.5
	if _register_level >= 4:
		for side: int in [-1, 1]:
			_fitted(at + Vector3(side * (w * 0.5 - 0.011), -0.035, -0.013), Vector3(0.035, 0.082, 0.115), edge, 0.006)
		_fitted(at + Vector3(0, -h * 0.85, 0.063), Vector3(0.076, 0.013, 0.018), base, 0.006)
	if _register_level >= 7:
		_fitted(at + Vector3(0, -h - 0.026, 0.006), Vector3(w - 0.055, 0.045, 0.072), base, 0.009)
		for k in range(_register_level - 5):
			_fitted(at + Vector3((k - (_register_level - 6) * 0.5) * 0.028, -h - 0.025, 0.046), Vector3(0.016, 0.017, 0.009), tier_mark, 0.003)
	while get_child_count() > old_count:
		(get_child(old_count) as Node3D).reparent(_register_art, false)

func set_photo_markers(active: bool) -> void:
	_photo_active = active
	if is_instance_valid(_photo_markers):
		_photo_markers.visible = active

func _build_photo_markers(till: Vector3) -> void:
	_photo_markers = Node3D.new()
	add_child(_photo_markers)
	var stripe := _finish("#78c8bb", 0.85)
	stripe.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var frame := _finish("#26505c", 0.85)
	frame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for index in 2:
		var point := _on_ground(till + Vector3(-0.78 + index * 0.64, 0, 1.77), .028)
		var field := _box(point, Vector3(0.44, 0.018, 0.44), frame)
		field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		field.reparent(_photo_markers)
		for x: float in [-1, 1]:
			for z: float in [-1, 1]:
				for axis in 2:
					var offset := Vector3(x * (0.168 if axis == 0 else 0.189), 0.011,
						z * (0.189 if axis == 0 else 0.168))
					var span := Vector3(0.071, 0.009, 0.025) if axis == 0 else Vector3(0.025, 0.009, 0.071)
					var bracket := _box(point + offset, span, stripe)
					bracket.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					bracket.reparent(_photo_markers)
		var count := _label(str(index + 1), point + Vector3.UP * 0.016, 42, 0.0030)
		count.rotation.x = -PI * 0.5
		count.reparent(_photo_markers)
	_photo_markers.visible = _photo_active

func _on_ground(at: Vector3, lift: float) -> Vector3:
	at.y = preload("res://gameplay/open_map.gd").ground_y(Vector2(at.x, at.z)) - position.y + lift
	return at

func _chevron(at: Vector3, material: Material) -> void:
	var left := _box(at + Vector3(-0.080, 0, 0.042), Vector3(0.22, 0.014, 0.065), material)
	var right := _box(at + Vector3(0.080, 0, 0.042), Vector3(0.22, 0.014, 0.065), material)
	left.rotation.y = 0.47
	right.rotation.y = -0.47

func update_display(order_name: String, volume_text: String, till_text: String, at_capacity: bool) -> void:
	var next: Array = [order_name, volume_text, till_text, at_capacity]
	if next == _display_state:
		return
	_display_state = next
	if is_instance_valid(_readout):
		_refresh_display()

func update_event_prompt(text: String) -> void:
	var clean := text.strip_edges()
	if clean == _event_text:
		return
	_event_text = clean
	if is_instance_valid(_event_label):
		_refresh_event_prompt()

func _refresh_event_prompt() -> void:
	_event_pill.visible = not _event_text.is_empty()
	if not _event_pill.visible:
		return
	_event_label.text = _event_text
	var waiting_for_partner := _event_text.begins_with("В кадре ") and _event_text.contains("1/2")
	_event_label.modulate = Color("#ffc167") if _event_text == "Сначала освободите кассу" or waiting_for_partner else Color("#dcf6e5")
	var font_used := _event_label.font if _event_label.font != null else ThemeDB.fallback_font
	var width_px := font_used.get_string_size(_event_text, HORIZONTAL_ALIGNMENT_LEFT, -1, _event_label.font_size).x
	_event_label.pixel_size = minf(0.00155, 0.695 / maxf(width_px, 1.0))

func _refresh_display() -> void:
	var customer: String = _display_state[0]
	if customer.length() > 19:
		customer = customer.left(18) + "…"
	var volume: String = _display_state[1]
	var till_text: String = _display_state[2]
	var full: bool = _display_state[3]
	_readout.apply(customer, volume, till_text, full)

func _label(words: String, at: Vector3, size: int, pixels: float) -> Label3D:
	var label := preload("res://gameplay/boardwalk_print/printed_sign.gd").new()
	label.text = words
	label.font_size = size
	label.pixel_size = pixels
	label.outline_size = 0
	label.modulate = Color("#fff3d8")
	label.shaded = false
	add_child(label)
	label.position = at
	return label

func _coin(at: Vector3, radius: float) -> void:
	var rim := _disk(at, radius, 0.018, brass)
	rim.rotation.x = PI * 0.5
	var face := _disk(at + Vector3(0, 0, 0.010), radius * 0.87, 0.013, gold)
	face.rotation.x = PI * 0.5
	var drop := _disk(at + Vector3(0, -radius * 0.14, 0.020), radius * 0.36, 0.007, teal)
	drop.rotation.x = PI * 0.5
	var tip := _box(at + Vector3(0, radius * 0.13, 0.021), Vector3.ONE * radius * 0.43, teal)
	tip.scale.z = 0.22
	tip.rotation.z = PI * 0.25

func _capsule(at: Vector3, half: float, radius: float, depth: float, material: Material) -> void:
	_box(at, Vector3(2.0 * (half - radius), radius * 2.0, depth), material)
	for side: int in [-1, 1]:
		var cap := _disk(at + Vector3(side * (half - radius), 0, 0), radius, depth, material)
		cap.rotation.x = PI * 0.5

func _finish(color: String, rough: float, metal := 0.0) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = Color(color)
	finish.roughness = rough
	finish.metallic = metal
	return finish

func _box(at: Vector3, dims: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dims
	return _place(mesh, material, at)

func _disk(at: Vector3, size: float, height: float, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = size
	mesh.bottom_radius = size
	mesh.height = height
	mesh.radial_segments = 24
	mesh.rings = 0
	return _place(mesh, material, at)

func _place(mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = material
	add_child(inst)
	inst.position = at
	return inst
