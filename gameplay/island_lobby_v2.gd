extends Control
## Standalone lobby concept. An integrator owns network, saves and outcomes.

signal create_requested(slot_id: int, mode_id: int, port: int)
signal resume_requested(slot_id: int, port: int)
signal join_requested(address: String, port: int)
signal fullscreen_requested

const CREAM := Color("#fff1cc")
const INK := Color("#193944")
const TEAL := Color("#3d7f86")
const TRADE := 1
const CLASSIC := 0

var _new_slot: OptionButton
var _old_slot: OptionButton
var _mode: OptionButton
var _address: LineEdit
var _create: Button
var _resume: Button
var _join: Button
var _hint: Label
var _fullscreen: Button
var _join_hint: Label
var _tabs: TabContainer
var _ports: Array[SpinBox] = []
var _waiting := false
var _pending := -1
var _status := ""
var _slot_taken: Array[bool] = [false, false, false]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#183b49")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := MarginContainer.new()
	for edge: String in ["left", "right", "top", "bottom"]:
		frame.add_theme_constant_override("margin_" + edge, 30)
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	frame.add_child(columns)
	var cover := Postcard.new()
	cover.custom_minimum_size = Vector2(292, 460)
	cover.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cover.size_flags_stretch_ratio = 0.73
	columns.add_child(cover)

	var sheet := PanelContainer.new()
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet.add_theme_stylebox_override("panel", _style(INK, Color("#6a949a"), 18))
	columns.add_child(sheet)
	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", 13)
	sheet.add_child(form)
	form.add_child(_label("Выпей океан", 36, CREAM))
	form.add_child(_label("Два друга. Один океан. Для начала — кокос.", 17, Color("#b9dbd9")))
	var build := _label("v%s" % str(ProjectSettings.get_setting("application/config/version", "0.2.0-preview.1")), 13, Color("#a5c9c7"))
	build.name = &"BuildVersion"
	form.add_child(build)
	var tabs := TabContainer.new()
	_tabs = tabs
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_theme_constant_override("side_margin", 1)
	var theme_base := Theme.new()
	theme_base.default_font_size = 17
	tabs.theme = theme_base
	form.add_child(tabs)

	var fresh := _page(tabs, "Создать мир")
	fresh.add_child(_label("Начните в свободном слоте", 19, CREAM))
	_new_slot = _option(fresh)
	_mode = _option(fresh)
	_mode.add_item("Остров · торговля", TRADE)
	_mode.add_item("Классический", CLASSIC)
	var new_port := _port(fresh)
	_create = _action(fresh, "Создать мир")
	_create.pressed.connect(func() -> void:
		if _create.disabled or _waiting:
			return
		_begin(0)
		create_requested.emit(_new_slot.get_selected_id(), _mode.get_selected_id(), int(new_port.value)))

	var saved := _page(tabs, "Продолжить")
	saved.add_child(_label("Выберите сохранённый остров", 19, CREAM))
	_old_slot = _option(saved)
	var old_port := _port(saved)
	_resume = _action(saved, "Продолжить")
	_resume.pressed.connect(func() -> void:
		if _resume.disabled or _waiting:
			return
		_begin(1)
		resume_requested.emit(_old_slot.get_selected_id(), int(old_port.value)))

	var guest := _page(tabs, "Подключиться")
	guest.add_child(_label("Подключитесь к другу через Radmin VPN", 19, CREAM))
	_address = LineEdit.new()
	_address.placeholder_text = "IPv4 друга, например 26.10.20.30"
	_address.max_length = 15
	_address.custom_minimum_size.y = 40
	guest.add_child(_address)
	_join_hint = _label("Нужен IPv4 друга из Radmin VPN", 15, Color("#b9dbd9"))
	guest.add_child(_join_hint)
	var guest_port := _port(guest)
	var join := _action(guest, "Подключиться")
	_join = join
	_address.text_changed.connect(func(_value: String) -> void: _refresh_availability())
	var try_join := func() -> void:
		var ip := _address.text.strip_edges()
		if not _waiting and _ipv4(ip):
			_begin(2)
			join_requested.emit(ip, int(guest_port.value))
	join.pressed.connect(try_join)
	_address.text_submitted.connect(func(_submitted: String) -> void: try_join.call())
	_hint = _label("Tab — выбрать элемент   ·   Enter — подтвердить", 15, Color("#b9dbd9"))
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	form.add_child(_hint)
	_fullscreen = _action(form, "Полный экран · F11")
	_fullscreen.name = "FullscreenButton"
	_fullscreen.pressed.connect(func() -> void: fullscreen_requested.emit())
	tabs.tab_changed.connect(func(index: int) -> void:
		var targets: Array[Control] = [_new_slot, _old_slot, _address]
		targets[index].grab_focus.call_deferred())
	_refresh_slots()
	_new_slot.grab_focus.call_deferred()

func set_fullscreen_label(fullscreen: bool) -> void:
	if is_instance_valid(_fullscreen):
		_fullscreen.text = "Оконный режим · F11" if fullscreen else "Полный экран · F11"

func set_slots(taken: Array[bool]) -> void:
	_slot_taken = taken.duplicate()
	if is_instance_valid(_new_slot):
		_refresh_slots()

func set_status(text: String) -> void:
	_status = text
	_refresh_status()

func set_waiting(waiting: bool) -> void:
	if waiting and _pending < 0:
		_pending = _tabs.current_tab if is_instance_valid(_tabs) else 0
	_waiting = waiting
	if not waiting:
		_pending = -1
	_refresh_availability()

func _begin(action: int) -> void:
	_pending = action
	_status = ""
	set_waiting(true)

func _refresh_status() -> void:
	if not is_instance_valid(_hint):
		return
	var pending_text := ["Создаём мир…", "Открываем сохранение…", "Подключаемся к другу…"]
	if _waiting:
		_hint.text = pending_text[clampi(_pending, 0, 2)]
		_hint.modulate = Color("#a3ecda")
	elif not _status.is_empty():
		_hint.text = _status
		_hint.modulate = Color("#ffd086")
	else:
		_hint.text = "Tab — выбрать элемент   ·   Enter — подтвердить"
		_hint.modulate = Color("#b9dbd9")

func _refresh_slots() -> void:
	_new_slot.clear()
	_old_slot.clear()
	for i in range(3):
		var occupied := i < _slot_taken.size() and _slot_taken[i]
		var option := _old_slot if occupied else _new_slot
		option.add_item("Слот %d · %s" % [i + 1, "сохранён" if occupied else "свободен"], i)
	if _new_slot.item_count == 0:
		_new_slot.add_item("Нет свободных слотов", -2)
	if _old_slot.item_count == 0:
		_old_slot.add_item("Нет сохранений", -2)
	_refresh_availability()

func _refresh_availability() -> void:
	if not is_instance_valid(_join):
		return
	var has_free := _new_slot.get_selected_id() >= 0
	var has_save := _old_slot.get_selected_id() >= 0
	var has_ip := _ipv4(_address.text.strip_edges())
	_create.disabled = _waiting or not has_free
	_resume.disabled = _waiting or not has_save
	_join.disabled = _waiting or not has_ip
	_new_slot.disabled = _create.disabled
	_old_slot.disabled = _resume.disabled
	_mode.disabled = _waiting or not has_free
	_address.editable = not _waiting
	for port: SpinBox in _ports:
		port.editable = not _waiting
	for index in range(_tabs.get_tab_count()):
		_tabs.set_tab_disabled(index, _waiting and index != _tabs.current_tab)
	var invalid := not has_ip and not _address.text.strip_edges().is_empty()
	_join_hint.text = "Введите четыре числа от 0 до 255 через точки" if invalid else "Нужен IPv4 друга из Radmin VPN"
	_join_hint.modulate = Color("#ffd086") if invalid else Color("#b9dbd9")
	_refresh_status()

func _page(parent: TabContainer, title: String) -> VBoxContainer:
	var pad := MarginContainer.new()
	pad.name = title
	for edge: String in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + edge, 14)
	parent.add_child(pad)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 14)
	pad.add_child(stack)
	return stack

func _option(parent: Control) -> OptionButton:
	var select := OptionButton.new()
	select.custom_minimum_size.y = 41
	parent.add_child(select)
	return select

func _port(parent: Control) -> SpinBox:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_label("UDP-порт", 17, CREAM))
	var port := SpinBox.new()
	port.min_value = 1
	port.max_value = 65535
	port.value = 24567
	port.custom_minimum_size = Vector2(105, 39)
	port.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ports.append(port)
	row.add_child(port)
	parent.add_child(row)
	return port

func _action(parent: Control, words: String) -> Button:
	var button := Button.new()
	button.text = words
	button.custom_minimum_size.y = 54
	button.add_theme_stylebox_override("normal", _style(TEAL, Color("#86bbaf"), 9))
	button.add_theme_stylebox_override("hover", _style(Color("#4b9495"), Color("#a6d9cd"), 9))
	button.add_theme_stylebox_override("pressed", _style(Color("#28636d"), Color("#a6d9cd"), 9))
	var outline := _style(Color.TRANSPARENT, Color("#ffd086"), 9)
	outline.draw_center = false
	button.add_theme_stylebox_override("focus", outline)
	parent.add_child(button)
	return button

func _style(fill: Color, rim: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = rim
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	style.content_margin_left = 18
	style.content_margin_right = 18
	return style

func _label(words: String, pixels: int, ink: Color) -> Label:
	var label := Label.new()
	label.text = words
	label.modulate = ink
	label.add_theme_font_size_override("font_size", pixels)
	return label

func _ipv4(text: String) -> bool:
	var fields := text.split(".", true)
	if fields.size() != 4:
		return false
	for field: String in fields:
		if not field.is_valid_int() or field.length() > 3 or field.begins_with("+") or field.begins_with("-") or int(field) > 255:
			return false
	return true

class Postcard extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var font_used := ThemeDB.fallback_font
		draw_rect(Rect2(Vector2.ZERO, size), Color("#e9d8a8"))
		draw_rect(Rect2(10, 10, w - 20, h - 20), Color("#238fa0"))
		draw_rect(Rect2(10, 10, w - 20, h * 0.39), Color("#72b8cd"))
		draw_circle(Vector2(w * 0.76, h * 0.22), w * 0.125, Color("#ffe39b"))
		var hill := PackedVector2Array([Vector2(w*.15,h*.54),Vector2(w*.34,h*.39),Vector2(w*.56,h*.36),Vector2(w*.83,h*.52),Vector2(w*.72,h*.59),Vector2(w*.35,h*.60)])
		draw_colored_polygon(hill, Color("#eed29a"))
		draw_colored_polygon(PackedVector2Array([Vector2(w*.22,h*.51),Vector2(w*.35,h*.40),Vector2(w*.56,h*.37),Vector2(w*.73,h*.48),Vector2(w*.50,h*.52)]), Color("#689e69"))
		draw_line(Vector2(w*.47,h*.50), Vector2(w*.43,h*.37), Color("#885e41"), 6.0, true)
		for i in 5:
			var theta := (-0.91 + 0.37 * i) * PI
			draw_line(Vector2(w*.43,h*.37), Vector2(w*.43,h*.37) + Vector2(cos(theta),sin(theta)) * w * .105, Color("#355f62"), 7.0, true)
		for i in 4:
			draw_line(Vector2(w*.22 + i * w*.12,h*.63), Vector2(w*.29 + i * w*.12,h*.63), Color("#9adbc9"), 3.0, true)
		draw_string(font_used, Vector2(w*.08,h*.79), "1 335 000 000 км³", HORIZONTAL_ALIGNMENT_CENTER, w*.84, 26, Color("#fff1cc"))
		draw_string(font_used, Vector2(w*.07,h*.86), "СТАРТОВЫЙ КОКОС: 0,5 Л", HORIZONTAL_ALIGNMENT_CENTER, w*.86, 15, Color("#fff1cc"))
