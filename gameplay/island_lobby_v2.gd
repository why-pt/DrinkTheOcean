extends Control
## Local island catalog and multiplayer entry points. Main owns network and saves.

signal create_requested(slot_id: int, mode_id: int, port: int)
signal resume_requested(slot_id: int, port: int)
signal join_requested(address: String, port: int)
signal room_host_requested(slot_id: int, trade: bool, resume: bool)
signal room_join_requested(code: String)
signal room_cancel_requested
signal fullscreen_requested
signal settings_requested

const WorldCatalog = preload("res://saves/world_catalog.gd")
const CREAM := Color("#fff0cb")
const INK := Color("#173e46")
const TEAL := Color("#357b76")
const PEACH := Color("#ffc685")
const TRADE := 1
const CLASSIC := 0

var _new_title: LineEdit
var _resume_summary: Label
var pending_world_name := ""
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
const ROOM_TAB := 3
const ROOM_ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
var _room_available := false
var _room_unavailable := "Сервис комнат не настроен. Можно играть по IP."
var _room_state := "idle"
var _room_message := ""
var _room_code := ""
var _room_cancel_sent := false
var _room_choice: OptionButton
var _room_slot: OptionButton
var _room_title: LineEdit
var _room_mode: OptionButton
var _room_input: LineEdit
var _room_go: Button
var _room_cancel: Button
var _room_copy: Button
var _room_code_view: Label
var _waiting := false
var _pending := -1
var _status := ""
var _worlds: Array[Dictionary] = []
var _next_id := 0
var _catalog_initialized := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#102b33")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := MarginContainer.new()
	for edge: String in ["left", "right", "top", "bottom"]:
		frame.add_theme_constant_override("margin_" + edge, 20)
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	frame.add_child(columns)
	var cover := Postcard.new()
	cover.custom_minimum_size = Vector2(265, 440)
	cover.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cover.size_flags_stretch_ratio = 0.58
	columns.add_child(cover)

	var sheet := PanelContainer.new()
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet.add_theme_stylebox_override("panel", _style(INK, Color("#7dafa5"), 15))
	columns.add_child(sheet)
	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", 10)
	sheet.add_child(form)
	var header := HBoxContainer.new()
	form.add_child(header)
	var game_name := _label("Выпей океан", 37, CREAM)
	game_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(game_name)
	var build := _label("v%s" % str(ProjectSettings.get_setting("application/config/version", "0.2.0-preview.1")), 13, Color("#a5c9c7"))
	build.name = &"BuildVersion"
	header.add_child(build)
	form.add_child(_label("Свой остров, свой курорт. Океан общий.", 17, Color("#b9dbd9")))
	var tabs := TabContainer.new()
	_tabs = tabs
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_theme_constant_override("side_margin", 1)
	var theme_base := Theme.new()
	theme_base.default_font_size = 16
	var active_tab := _style(Color("#407b77"), Color("#83b6a5"), 7)
	active_tab.content_margin_left = 10
	active_tab.content_margin_right = 10
	active_tab.content_margin_top = 8
	active_tab.content_margin_bottom = 8
	var normal_tab := active_tab.duplicate() as StyleBoxFlat
	normal_tab.bg_color = Color("#234e55")
	normal_tab.border_color = Color("#477c80")
	theme_base.set_stylebox("tab_selected", "TabContainer", active_tab)
	theme_base.set_stylebox("tab_unselected", "TabContainer", normal_tab)
	theme_base.set_stylebox("panel", "TabContainer", _style(Color("#214a51"), Color("#477c80"), 9))
	tabs.theme = theme_base
	form.add_child(tabs)

	var fresh := _page(tabs, "Новый остров")
	fresh.add_child(_label("Как назовём остров?", 22, CREAM))
	_new_title = _name_field(fresh)
	var note := _label("Каждый остров хранится отдельно. Старые миры остаются.", 15, Color("#b9dbd9"))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fresh.add_child(note)
	_mode = _option(fresh)
	_mode.add_item("Остров · торговля", TRADE)
	_mode.add_item("Классический", CLASSIC)
	var new_port := _port(fresh)
	_create = _action(fresh, "Создать остров")
	var try_create := func() -> void:
		if _create.disabled or _waiting:
			return
		pending_world_name = WorldCatalog.clean_title(_new_title.text)
		_begin(0)
		create_requested.emit(_next_id, _mode.get_selected_id(), int(new_port.value))
	_create.pressed.connect(try_create)
	_new_title.text_submitted.connect(func(_value: String) -> void: try_create.call())

	var saved := _page(tabs, "Мои острова")
	saved.add_child(_label("Продолжить остров", 22, CREAM))
	_old_slot = _option(saved)
	_fit_save_picker(_old_slot)
	_resume_summary = _label("", 15, Color("#b9dbd9"))
	_resume_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	saved.add_child(_resume_summary)
	_old_slot.item_selected.connect(func(_i: int) -> void: _refresh_availability())
	var old_port := _port(saved)
	_resume = _action(saved, "Вернуться на остров")
	_resume.pressed.connect(func() -> void:
		if _resume.disabled or _waiting:
			return
		_begin(1)
		resume_requested.emit(_old_slot.get_selected_id(), int(old_port.value)))

	var guest := _page(tabs, "Подключиться")
	guest.add_child(_label("Прямое подключение по IPv4", 19, CREAM))
	_address = LineEdit.new()
	_address.placeholder_text = "IPv4 хоста, например 192.168.1.25"
	_address.max_length = 15
	_address.custom_minimum_size.y = 40
	guest.add_child(_address)
	_join_hint = _label("Введите IPv4 хоста и его игровой порт", 15, Color("#b9dbd9"))
	guest.add_child(_join_hint)
	var guest_port := _port(guest)
	var join := _action(guest, "Подключиться")
	_join = join
	_address.text_changed.connect(func(_value: String) -> void: _refresh_availability())
	var try_join := func() -> void:
		var ip := _address.text.strip_edges()
		if not _waiting and not _room_busy() and _ipv4(ip):
			_begin(2)
			join_requested.emit(ip, int(guest_port.value))
	join.pressed.connect(try_join)
	_address.text_submitted.connect(func(_submitted: String) -> void: try_join.call())
	_build_room(_page(tabs, "По коду"))
	_hint = _label("Tab — выбрать элемент   ·   Enter — подтвердить", 15, Color("#b9dbd9"))
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	form.add_child(_hint)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	form.add_child(footer)
	_fullscreen = _action(footer, "Полный экран · F11")
	_fullscreen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fullscreen.name = "FullscreenButton"
	_fullscreen.pressed.connect(func() -> void: fullscreen_requested.emit())
	var settings := _action(footer, "Настройки")
	settings.name = "LobbySettingsButton"
	settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings.pressed.connect(func() -> void: settings_requested.emit())
	tabs.tab_changed.connect(func(index: int) -> void:
		var targets: Array[Control] = [_new_title, _old_slot, _address, _room_choice]
		var target := targets[index]
		if target is BaseButton and target.disabled:
			_tabs.get_tab_bar().grab_focus.call_deferred()
		else:
			target.grab_focus.call_deferred()
		_refresh_status())
	_refresh_slots()
	_new_title.grab_focus.call_deferred()

func set_fullscreen_label(fullscreen: bool) -> void:
	if is_instance_valid(_fullscreen):
		_fullscreen.text = "Оконный режим · F11" if fullscreen else "Полный экран · F11"

func set_worlds(entries: Array[Dictionary], next_id: int) -> void:
	var first_load := not _catalog_initialized
	_catalog_initialized = true
	_worlds = entries.duplicate(true)
	_next_id = next_id
	if is_instance_valid(_new_title):
		_refresh_slots()
		if first_load and _selected_available(_old_slot):
			_tabs.current_tab = 1

func set_status(text: String) -> void:
	_status = text
	_refresh_status()

func set_waiting(waiting: bool) -> void:
	if _waiting == waiting and (waiting or _pending < 0):
		return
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
	if is_instance_valid(_tabs) and _tabs.current_tab == ROOM_TAB:
		if not _room_available:
			_hint.text = _room_unavailable
			_hint.modulate = Color("#ffd086")
		elif _room_state != "idle":
			_hint.text = _room_message
			_hint.modulate = Color("#ffd086") if _room_state == "error" else Color("#a3ecda")
		elif _room_choice.selected == 2:
			_hint.text = "Введите код друга: 8 латинских букв и цифр."
			_hint.modulate = Color("#b9dbd9")
		else:
			_hint.text = "Мир сохраняется на компьютере того, кто создаёт комнату."
			_hint.modulate = Color("#b9dbd9")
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

func _selected_available(select: OptionButton) -> bool:
	return select.selected >= 0 and select.get_selected_id() >= 0 and not select.is_item_disabled(select.selected)

func _populate_saved(select: OptionButton) -> void:
	var previous := select.get_selected_id()
	select.clear()
	var first_ok := -1
	for world: Dictionary in _worlds:
		var flavor := "торговля" if world.trade else "классика"
		var ready: bool = world.available
		var text := "%s  ·  %s" % [world.title, flavor if ready else "не читается"]
		select.add_item(text, int(world.id))
		var row := select.item_count - 1
		select.set_item_disabled(row, not ready)
		select.set_item_tooltip(row, text)
		if first_ok < 0 and ready:
			first_ok = row
	if select.item_count == 0:
		select.add_item("Сохранений пока нет", -2)
	elif first_ok >= 0:
		var keep := select.get_item_index(previous) if previous >= 0 else -1
		select.select(keep if keep >= 0 and not select.is_item_disabled(keep) else first_ok)

func _refresh_slots() -> void:
	_new_title.placeholder_text = WorldCatalog.default_name(_next_id)
	_populate_saved(_old_slot)
	_refresh_room_slots()
	_refresh_availability()

func _refresh_availability() -> void:
	if not is_instance_valid(_join):
		return
	var busy := _waiting or _room_busy()
	var has_free := _next_id >= 0
	var has_save := _selected_available(_old_slot)
	var has_damaged := false
	for world: Dictionary in _worlds:
		has_damaged = has_damaged or not world.available
	if _worlds.is_empty():
		_resume_summary.text = "Создайте первый остров во вкладке «Новый остров»."
	elif has_damaged:
		_resume_summary.text = "Недоступные сохранения помечены. Игра их не перезаписывает."
	else:
		_resume_summary.text = "Сохранений: %d. Гость может подключиться к выбранному острову." % _worlds.size()
	var has_ip := _ipv4(_address.text.strip_edges())
	_create.disabled = busy or not has_free
	_resume.disabled = busy or not has_save
	_join.disabled = busy or not has_ip
	_new_title.editable = not _create.disabled
	_old_slot.disabled = busy or _worlds.is_empty()
	_mode.disabled = busy or not has_free
	_address.editable = not busy
	for port: SpinBox in _ports:
		port.editable = not busy
	for index in range(_tabs.get_tab_count()):
		_tabs.set_tab_disabled(index, busy and index != _tabs.current_tab)
	_refresh_room_controls()
	var invalid := not has_ip and not _address.text.strip_edges().is_empty()
	_join_hint.text = "Введите четыре числа от 0 до 255 через точки" if invalid else "Введите IPv4 хоста и его игровой порт"
	_join_hint.modulate = Color("#ffd086") if invalid else Color("#b9dbd9")
	_refresh_status()

func _build_room(page: VBoxContainer) -> void:
	page.add_theme_constant_override("separation", 9)
	_room_choice = _option(page)
	for title in ["Новая комната · новый мир", "Новая комната · мой сейв", "Войти к другу по коду"]:
		_room_choice.add_item(title)
	_room_title = _name_field(page)
	_room_slot = _option(page)
	_fit_save_picker(_room_slot)
	_room_slot.item_selected.connect(func(_i: int) -> void: _refresh_availability())
	_room_mode = _option(page)
	_room_mode.add_item("Остров · торговля", TRADE)
	_room_mode.add_item("Классический", CLASSIC)
	_room_input = LineEdit.new()
	_room_input.placeholder_text = "Код друга: XXXX-XXXX"
	_room_input.max_length = 24
	_room_input.custom_minimum_size.y = 42
	page.add_child(_room_input)
	_room_code_view = _label("", 26, CREAM)
	page.add_child(_room_code_view)
	_room_go = _action(page, "Создать комнату")
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	page.add_child(buttons)
	_room_copy = _action(buttons, "Скопировать код")
	_room_cancel = _action(buttons, "Отмена")
	_room_choice.item_selected.connect(func(_i: int) -> void:
		set_room_status("idle")
		_refresh_room_slots()
		_refresh_availability()
		if _room_choice.selected == 2:
			_room_input.grab_focus.call_deferred()
		elif _room_choice.selected == 0 and _room_available:
			_room_title.grab_focus.call_deferred())
	_room_input.text_changed.connect(func(_s: String) -> void: _refresh_availability())
	_room_input.text_submitted.connect(func(_s: String) -> void: _submit_room())
	_room_title.text_submitted.connect(func(_s: String) -> void: _submit_room())
	_room_go.pressed.connect(_submit_room)
	_room_copy.pressed.connect(func() -> void:
		if _room_state == "waiting" and not _room_code.is_empty():
			DisplayServer.clipboard_set(_room_code))
	_room_cancel.pressed.connect(_cancel_room)
	_refresh_room_slots()

func _refresh_room_slots() -> void:
	if not is_instance_valid(_room_slot):
		return
	_room_title.placeholder_text = WorldCatalog.default_name(_next_id)
	_populate_saved(_room_slot)

func _room_busy() -> bool:
	return _room_state in ["connecting", "waiting"]

func _normalized_code(raw: String) -> String:
	var candidate := raw.strip_edges().to_upper().replace("-", "").replace(" ", "")
	if candidate.length() != 8:
		return ""
	for letter in candidate:
		if not ROOM_ALPHABET.contains(letter):
			return ""
	return candidate

func set_room_available(enabled: bool, reason: String = "") -> void:
	_room_available = enabled
	_room_unavailable = reason if not reason.is_empty() else "Сервис комнат не настроен. Можно играть по IP."
	_refresh_availability()

func set_room_status(state: String, message: String = "", code: String = "") -> void:
	if state not in ["idle", "connecting", "waiting", "error"]:
		return
	_room_state = state
	_room_message = message
	_room_code = _normalized_code(code) if state == "waiting" else ""
	if state in ["error", "idle"]:
		_room_cancel_sent = false
	if _room_message.is_empty():
		match state:
			"connecting": _room_message = "Соединяемся…"
			"waiting": _room_message = "Ждём второго игрока…"
			"error": _room_message = "Не удалось подключиться. Попробуйте ещё раз."
	_refresh_availability()

func _refresh_room_controls() -> void:
	if not is_instance_valid(_room_go):
		return
	var creating := _room_choice.selected == 0
	var joining := _room_choice.selected == 2
	var pending := _room_busy()
	var locked := pending or _waiting or not _room_available
	_room_choice.visible = not pending
	_room_choice.disabled = locked
	_room_slot.visible = _room_choice.selected == 1 and not pending
	_room_slot.disabled = locked or _worlds.is_empty()
	_room_title.visible = creating and not pending
	_room_title.editable = not locked
	_room_mode.visible = creating and not pending
	_room_mode.disabled = locked
	_room_input.visible = joining and not pending
	_room_input.editable = not locked
	_room_go.visible = not pending
	_room_go.text = "Подключиться по коду" if joining else ("Открыть сохранение для друга" if not creating else "Создать комнату")
	var valid_action := not _normalized_code(_room_input.text).is_empty() if joining else (_next_id >= 0 if creating else _selected_available(_room_slot))
	_room_go.disabled = locked or not valid_action
	_room_code_view.visible = not _room_code.is_empty()
	_room_code_view.text = "Код: %s-%s" % [_room_code.left(4), _room_code.right(4)] if not _room_code.is_empty() else ""
	_room_copy.visible = _room_code_view.visible
	_room_cancel.visible = pending
	_room_cancel.disabled = _room_cancel_sent

func _submit_room() -> void:
	if not is_instance_valid(_room_go) or _room_go.disabled or _room_busy():
		return
	var joining := _room_choice.selected == 2
	var resume := _room_choice.selected == 1
	var code := _normalized_code(_room_input.text)
	var slot := _room_slot.get_selected_id() if resume else _next_id
	pending_world_name = WorldCatalog.clean_title(_room_title.text) if not resume and not joining else ""
	set_room_status("connecting")
	_room_cancel.grab_focus.call_deferred()
	if joining:
		room_join_requested.emit(code)
	else:
		room_host_requested.emit(slot, not resume and _room_mode.get_selected_id() == TRADE, resume)

func _cancel_room() -> void:
	if not _room_busy() or _room_cancel_sent:
		return
	_room_cancel_sent = true
	_room_message = "Отменяем подключение…"
	_refresh_availability()
	room_cancel_requested.emit()

func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and _room_busy() and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_cancel_room()

func _page(parent: TabContainer, title: String) -> VBoxContainer:
	var pad := MarginContainer.new()
	pad.name = title
	for edge: String in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + edge, 8)
	parent.add_child(pad)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	pad.add_child(stack)
	return stack

func _name_field(parent: Control) -> LineEdit:
	var field := LineEdit.new()
	field.max_length = WorldCatalog.NAME_LIMIT
	field.custom_minimum_size.y = 42
	parent.add_child(field)
	return field

func _fit_save_picker(select: OptionButton) -> void:
	select.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	select.fit_to_longest_item = false
	select.get_popup().max_size = Vector2i(510, 420)

func _option(parent: Control) -> OptionButton:
	var select := OptionButton.new()
	select.custom_minimum_size.y = 39
	parent.add_child(select)
	return select

func _port(parent: Control) -> SpinBox:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_label("Порт для прямого подключения", 15, CREAM))
	var port := SpinBox.new()
	port.min_value = 1
	port.max_value = 65535
	port.value = 24567
	port.custom_minimum_size = Vector2(98, 36)
	port.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ports.append(port)
	row.add_child(port)
	parent.add_child(row)
	return port

func _action(parent: Control, words: String) -> Button:
	var button := Button.new()
	button.text = words
	button.custom_minimum_size.y = 43
	button.add_theme_stylebox_override("normal", _style(TEAL, Color("#86bbaf"), 9))
	button.add_theme_stylebox_override("hover", _style(Color("#4b9495"), Color("#a6d9cd"), 9))
	button.add_theme_stylebox_override("pressed", _style(Color("#28636d"), Color("#a6d9cd"), 9))
	var outline := _style(Color.TRANSPARENT, PEACH, 9)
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
	style.content_margin_top = 9
	style.content_margin_bottom = 9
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
	const PAPER := Color("#e9dcb6")
	const BLUE := Color("#64aeb4")
	const SEA := Color("#377f85")
	const GRASS := Color("#69976a")
	const CLAY := Color("#b75c47")
	const SUN := Color("#ffe4a0")
	var x := 0.0
	var y := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _p(u: float, v: float) -> Vector2:
		return Vector2(u*x,v*y)

	func _poly(data: Array, color: Color) -> void:
		var points := PackedVector2Array()
		for q: Vector2 in data:
			points.append(_p(q.x,q.y))
		draw_colored_polygon(points, color)

	func _caption(text: String, height: float, pixels: int, color: Color) -> void:
		draw_string(ThemeDB.fallback_font, _p(.04,height), text, HORIZONTAL_ALIGNMENT_CENTER, x * .92, pixels, color)

	func _draw() -> void:
		x = size.x
		y = size.y
		var width := maxf(2.0, x * .01)
		draw_rect(Rect2(Vector2.ZERO, size), PAPER)
		draw_rect(Rect2(_p(.036,.105), _p(.928,.690)), SEA)
		draw_rect(Rect2(_p(.036,.105), _p(.928,.290)), BLUE)
		_caption("ОТКРЫТКА С ОСТРОВА", .071, 16, Color("#264952"))
		draw_circle(_p(.73,.235), x*.109, SUN, true,-1,true)
		for i in 5:
			var cloud := _p(.18 + i*.027,.225 - .008*sin(i*1.1))
			draw_circle(cloud, x*(.023 + i*.001), Color("#e0e6c6"), true,-1,true)
		for i in 28:
			var u := .059 + fmod(float(i)*.163,.818)
			var v := .407 + fmod(float(i)*.047,.352)
			draw_line(_p(u,v), _p(u+.038+float(i%3)*.008,v), Color("#85bdb391"), width*.55,true)
		_poly([Vector2(.137,.506),Vector2(.258,.473),Vector2(.352,.413),Vector2(.486,.370),Vector2(.589,.392),Vector2(.758,.464),Vector2(.869,.501),Vector2(.83,.530),Vector2(.645,.570),Vector2(.41,.573),Vector2(.22,.547)], Color("#a3c4a0"))
		_poly([Vector2(.147,.501),Vector2(.258,.467),Vector2(.352,.406),Vector2(.486,.365),Vector2(.589,.387),Vector2(.758,.459),Vector2(.849,.492),Vector2(.819,.519),Vector2(.645,.548),Vector2(.41,.55),Vector2(.24,.535)], Color("#d8ba85"))
		_poly([Vector2(.231,.480),Vector2(.352,.406),Vector2(.486,.365),Vector2(.589,.387),Vector2(.785,.472),Vector2(.641,.505),Vector2(.436,.510),Vector2(.317,.49)], GRASS)
		_poly([Vector2(.337,.435),Vector2(.474,.371),Vector2(.554,.385),Vector2(.633,.428),Vector2(.53,.465),Vector2(.387,.456)], Color("#84a36c"))
		for i in 9:
			var k := float(i)
			var u := .327 + k*.056
			var v := .527 - .009*sin(k*.82)
			draw_line(_p(u,v), _p(u+.014,v+.002), Color("#977850"), width*.45,true)
		# A warm wooden stall with striped awning and its little pier.
		_poly([Vector2(.45,.502),Vector2(.54,.512),Vector2(.60,.628),Vector2(.51,.640)], Color("#7e5c4c"))
		_poly([Vector2(.45,.494),Vector2(.54,.503),Vector2(.60,.621),Vector2(.51,.632)], Color("#ba8c64"))
		for i in 7:
			var f := float(i) / 7.0
			draw_line(_p(lerpf(.45,.51,f),lerpf(.494,.632,f)), _p(lerpf(.54,.60,f),lerpf(.503,.621,f)), Color("#73594a"),width*.42,true)
		_poly([Vector2(.505,.413),Vector2(.640,.413),Vector2(.620,.484),Vector2(.503,.487)], Color("#e4c793"))
		_poly([Vector2(.605,.414),Vector2(.665,.435),Vector2(.654,.472),Vector2(.620,.484)], Color("#b58e66"))
		_poly([Vector2(.486,.434),Vector2(.551,.386),Vector2(.625,.38),Vector2(.671,.43),Vector2(.613,.437)], CLAY)
		for i in 5:
			var u := .494 + i*.023
			var tone := Color("#f1d89d") if i%2 == 0 else CLAY
			_poly([Vector2(u,.433),Vector2(u+.023,.432),Vector2(u+.029,.450),Vector2(u-.002,.451)],tone)
		draw_line(_p(.508,.466), _p(.611,.465), Color("#876148"), width*1.35,true)
		draw_line(_p(.328,.484), _p(.302,.381), Color("#845e47"), width*2.7,true)
		for i in 6:
			var a := PI*(-1.12 + .25*i)
			var crown := _p(.302,.381)
			var tip := crown + Vector2(cos(a),sin(a))*x*.134
			var thick := x*.025
			draw_colored_polygon(PackedVector2Array([crown, crown.lerp(tip,.42) + Vector2(0,-thick), tip, crown.lerp(tip,.58) + Vector2(0,thick*.6)]), Color("#3b715d").lightened(float(i%2)*.12))
		for i in 5:
			var center := _p(.742+i*.028,.355+absf(float(i)-2.5)*.003)
			if i in [1,3]:
				draw_polyline(PackedVector2Array([center-Vector2(7,3),center,center+Vector2(7,-3)]), Color("#f5e6bf"),1.8,true)
		_caption("ПРОЕКТ «ВЫПЕЙ ОКЕАН»", .854, 14, Color("#4c6a62"))
		_caption("1 335 000 000 км³", .914, 25, Color("#234e55"))
		_caption("Первый инструмент: кокос", .963, 15, Color("#4c6a62"))
