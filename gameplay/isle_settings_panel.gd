extends Control


signal opened
signal closed
signal display_changed(expanded: bool)

const Preferences = preload("res://gameplay/isle_game_settings.gd")
const INK: = Color("#183c3d")
const MUTED: = Color("#385b56")
const PAPER: = Color("#fff0cf")
const SAND: = Color("#f9dfae")
const TEAL: = Color("#21675f")
const DARK: = Color("#164f4b")
const BORDER: = Color("#b28b56")
const SUN: = Color("#d6853d")
const CREAM: = Color("#fff8df")

var prefs: = Preferences.new()
var _sheet: PanelContainer
var _front: VBoxContainer
var _confirm: VBoxContainer
var _scroll: ScrollContainer
var _head: Label
var _description: Label
var _back: Button
var _apply: Button
var _sound: HSlider
var _sound_number: Label
var _ambience: HSlider
var _ambience_number: Label
var _effects: HSlider
var _effects_number: Label
var _sound_credits: Button
var _credits_window: AcceptDialog
var _sound_ping: AudioStreamPlayer
var _test_sound: Button
var _mouse: HSlider
var _mouse_number: Label
var _mode: OptionButton
var _resolution: OptionButton
var _resolution_title: Label
var _draft_window_size: = Vector2i.ZERO
var _draft_render_size: = Vector2i.ZERO
var _vsync: CheckButton
var _mode_hint: Label
var _note: Label
var _seconds: Label
var _keep: Button
var _revert: Button
var _sizes: Array[Vector2i] = []
var _previous_focus: WeakRef
var _quick_trial: = false
var _painted_seconds: = -1
var _syncing: = false
var _ready_ui: = false

func _ready() -> void :
	name = "GameSettings"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	set_process(false)
	prefs.start(get_window())
	_build()
	resized.connect(_layout)
	_layout()
	_ready_ui = true

func fullscreen_active() -> bool:
	return prefs.actual_mode() != Preferences.WINDOWED

func mouse_radians() -> float:
	return prefs.mouse_radians()

func open() -> void :
	if not _ready_ui or visible:
		return
	_enter()
	_sync_form()
	_show_confirmation(false)
	_mode.grab_focus.call_deferred()

func _enter() -> void :
	var focus: = get_viewport().gui_get_focus_owner()
	_previous_focus = weakref(focus) if is_instance_valid(focus) else null
	_quick_trial = false
	_note.text = ""
	_layout()
	show()
	opened.emit()

func close() -> void :
	if not visible:
		return
	if not prefs.trial.is_empty():
		prefs.cancel_video()
		display_changed.emit(fullscreen_active())
	set_process(false)
	hide()
	closed.emit()
	var node: Variant = _previous_focus.get_ref() if _previous_focus != null else null
	_previous_focus = null
	if node is Control and node.is_visible_in_tree() and ( not node is BaseButton or not node.disabled):
		node.grab_focus.call_deferred()

func escape() -> void :
	if not prefs.trial.is_empty():
		_cancel_trial("Вернули предыдущие параметры экрана.")
	else:
		close()

func toggle_fullscreen() -> void :
	if not _ready_ui or DisplayServer.get_name() == "headless":
		return
	if visible:
		if not prefs.trial.is_empty():
			_cancel_trial("Вернули предыдущие параметры экрана.")
		return
	_enter()
	_quick_trial = true
	if not _start_trial(prefs.toggle_target()):
		close()

func _process(_delta: float) -> void :
	if prefs.trial.is_empty():
		return
	var remaining_ms: = prefs.deadline_ms - Time.get_ticks_msec()
	if remaining_ms <= 0:
		_cancel_trial("Время вышло. Вернули предыдущие параметры экрана.")
		return
	var value: = ceili(float(remaining_ms) / 1000.0)
	if value != _painted_seconds:
		_painted_seconds = value
		_seconds.text = "%d сек. до возврата" % value

func _start_trial(target: Dictionary) -> bool:
	if not prefs.begin_video(target):
		return false
	_note.text = ""
	_painted_seconds = -1
	_show_confirmation(true)
	display_changed.emit(fullscreen_active())
	_process(0.0)
	return true

func _cancel_trial(line: String) -> void :
	prefs.cancel_video()
	display_changed.emit(fullscreen_active())
	_finish_trial(line)

func _keep_trial() -> void :
	var result: = prefs.confirm_video()
	display_changed.emit(fullscreen_active())
	_finish_trial("Параметры экрана сохранены." if result == OK else "Не удалось сохранить. Вернули предыдущие параметры.", result != OK)

func _finish_trial(line: String, force_panel: = false) -> void :
	if _quick_trial and not force_panel:
		close()
		return
	_quick_trial = false
	_sync_form()
	_show_confirmation(false)
	_note.text = line
	_back.grab_focus.call_deferred()

func _show_confirmation(value: bool) -> void :
	set_process(value)
	_head.text = "Всё видно?" if value else "Настройки"
	_description.text = "Проверяем новый режим экрана." if value else "Экран, звук и управление"
	_front.visible = not value
	_confirm.visible = value
	_layout()
	if value:

		_revert.grab_focus.call_deferred()

func _sync_form() -> void :
	_syncing = true
	_mode.clear()
	for mode in prefs.available_modes():
		_mode.add_item(_mode_name(mode), mode)
	_mode.select(maxi(0, _mode.get_item_index(int(prefs.video.mode))))
	_draft_window_size = prefs.video.size
	_draft_render_size = prefs.video.render_size
	_fill_sizes()
	_vsync.disabled = not prefs.vsync_available()
	_vsync.set_pressed_no_signal( not _vsync.disabled and bool(prefs.video.vsync))
	_vsync.text = ("Включена" if _vsync.button_pressed else "Выключена") if not _vsync.disabled else "Драйвер не поддерживает"
	_sound.set_value_no_signal(prefs.volume)
	_mouse.set_value_no_signal(prefs.sensitivity)
	_sound_number.text = "%d%%" % prefs.volume
	_ambience.set_value_no_signal(prefs.ambience)
	_effects.set_value_no_signal(prefs.effects)
	_ambience_number.text = "%d%%" % prefs.ambience
	_effects_number.text = "%d%%" % prefs.effects
	_mouse_number.text = "%d%%" % prefs.sensitivity
	_syncing = false
	_update_video_controls()

func _mode_name(mode: int) -> String:
	match mode:
		Preferences.BORDERLESS: return "Без рамки"
		Preferences.FULLSCREEN: return "Полноэкранный"
		_: return "В окне"

func _size_label(dims: Vector2i) -> String:
	if dims == Vector2i.ZERO:
		return "Как у монитора"
	var tag: = ""
	if dims.x * 9 == dims.y * 16:
		tag = " (16:9)"
	elif dims.x * 10 == dims.y * 16:
		tag = " (16:10)"
	return "%d × %d%s" % [dims.x, dims.y, tag]

func _fill_sizes() -> void :
	var render: = _mode.get_selected_id() != Preferences.WINDOWED
	var selected: = _draft_render_size if render else _draft_window_size
	var supported: = prefs.available_sizes(selected, render)
	_sizes.assign(supported)
	for requested: Vector2i in [Vector2i(1920, 1080), Vector2i(1920, 1200)]:
		if not _sizes.has(requested):
			_sizes.append(requested)
	_sizes.sort_custom( func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
	if render:
		_sizes.push_front(Vector2i.ZERO)
	_resolution.clear()
	for i in _sizes.size():
		var dims: = _sizes[i]
		var enabled: = dims == Vector2i.ZERO or supported.has(dims)
		_resolution.add_item(_size_label(dims) + ("" if enabled else " · недоступно"))
		_resolution.set_item_disabled(i, not enabled)
	if not _sizes.has(selected) or _resolution.is_item_disabled(_sizes.find(selected)):
		selected = Vector2i.ZERO if render else supported.front()
	_resolution.select(_sizes.find(selected))
	if render:
		_draft_render_size = selected
	else:
		_draft_window_size = selected
	_resolution_title.text = "Размер рендера" if render else "Разрешение"
	_mode_hint.text = "Рендер масштабируется. Режим монитора не меняется." if render else "Выберите размер окна для текущего монитора."

func _draft() -> Dictionary:
	return {"mode": _mode.get_selected_id(), "size": _draft_window_size, "render_size": _draft_render_size, 
		"vsync": bool(prefs.video.vsync) if _vsync.disabled else _vsync.button_pressed}

func _update_video_controls() -> void :
	if not _syncing and not _sizes.is_empty():
		_apply.disabled = _draft() == prefs.video

func _layout() -> void :
	if not is_instance_valid(_sheet):
		return
	var pad: = 14.0 if size.x < 800 or size.y < 540 else 24.0
	var extent: = Vector2(minf(636.0, size.x - 2.0 * pad), minf(610.0, size.y - 2.0 * pad))
	if _confirm.visible:
		extent.y = minf(334.0, extent.y)
	_sheet.size = extent
	_sheet.position = (size - extent) * 0.5

func _build() -> void :
	var dim: = ColorRect.new()
	dim.color = Color("#12292ddd")
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet = PanelContainer.new()
	_sheet.add_theme_stylebox_override("panel", _box(PAPER, BORDER, 18, 19, 16, 2))
	_sheet.theme = _theme()
	add_child(_sheet)
	_sheet.minimum_size_changed.connect( func() -> void : _layout.call_deferred())
	var all: = VBoxContainer.new()
	all.add_theme_constant_override("separation", 10)
	_sheet.add_child(all)
	var eyebrow: = _label("ВЫПЕЙ ОКЕАН  /  БОРТОВОЙ ЖУРНАЛ", 13, TEAL)
	all.add_child(eyebrow)
	_head = _label("Настройки", 33, INK)
	all.add_child(_head)
	_description = _label("Экран, звук и управление", 16, MUTED)
	all.add_child(_description)
	var ribbon: = ColorRect.new()
	ribbon.color = TEAL
	ribbon.custom_minimum_size.y = 3
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	all.add_child(ribbon)
	_front = VBoxContainer.new()
	_front.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_front.add_theme_constant_override("separation", 7)
	all.add_child(_front)
	_scroll = ScrollContainer.new()
	_scroll.follow_focus = true
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_front.add_child(_scroll)
	var form: = VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 6)
	_scroll.add_child(form)

	form.add_child(_label("01  /  ЭКРАН", 16, DARK))
	_mode = _option("DisplayMode")
	_row(form, "Режим", _mode)
	_resolution = _option("DisplayResolution")
	_resolution_title = _row(form, "Разрешение", _resolution)
	_vsync = CheckButton.new()
	_vsync.text = "Включена"
	_vsync.name = "VSync"
	_vsync.toggled.connect( func(value: bool) -> void :
		_vsync.text = "Включена" if value else "Выключена"
		_update_video_controls())
	_row(form, "Верт. синхронизация", _vsync)
	_mode_hint = _label("", 13, MUTED)
	form.add_child(_mode_hint)
	_mode.item_selected.connect( func(_i: int) -> void :
		_fill_sizes()
		_update_video_controls())
	_resolution.item_selected.connect( func(i: int) -> void :
		if _mode.get_selected_id() == Preferences.WINDOWED:
			_draft_window_size = _sizes[i]
		else:
			_draft_render_size = _sizes[i]
		_update_video_controls())

	form.add_child(_label("02  /  ЗВУК", 16, DARK))
	_sound = _slider("MasterVolume", 0, 100)
	_sound_number = _label("100%", 15, INK)
	_sound_number.custom_minimum_size.x = 41
	_test_sound = _button("Проверить звук", "TestAudio")
	_test_sound.tooltip_text = "Проиграть тихий короткий сигнал"
	_test_sound.pressed.connect( func() -> void : _sound_ping.play())
	_row(form, "Общая громкость", _slider_row(_sound, _sound_number, _test_sound))
	_sound.value_changed.connect( func(value: float) -> void :
		_sound_number.text = "%d%%" % int(value)
		_feedback(prefs.apply_volume(int(value))))
	_sound_ping = AudioStreamPlayer.new()
	_sound_ping.stream = _preview_tone()
	_sound_ping.bus = &"Master"
	add_child(_sound_ping)

	_ambience = _slider("AmbienceVolume", 0, 100)
	_ambience.tooltip_text = "Прибой, чайки и другие звуки острова"
	_ambience_number = _label("100%", 15, INK)
	_ambience_number.custom_minimum_size.x = 41
	_row(form, "Окружение", _slider_row(_ambience, _ambience_number))
	_ambience.value_changed.connect( func(value: float) -> void :
		_ambience_number.text = "%d%%" % int(value)
		_feedback(prefs.apply_ambience(int(value))))

	_effects = _slider("SfxVolume", 0, 100)
	_effects.tooltip_text = "Шаги, вода в ведре, касса и кнопки"
	_effects_number = _label("100%", 15, INK)
	_effects_number.custom_minimum_size.x = 41
	_row(form, "Эффекты действий", _slider_row(_effects, _effects_number))
	_effects.value_changed.connect( func(value: float) -> void :
		_effects_number.text = "%d%%" % int(value)
		_feedback(prefs.apply_effects(int(value))))

	_sound_credits = _button("Авторы и лицензии звуков", "AudioCredits")
	_sound_credits.pressed.connect(_show_audio_credits)
	form.add_child(_sound_credits)

	form.add_child(_label("03  /  УПРАВЛЕНИЕ", 16, DARK))
	_mouse = _slider("MouseSensitivity", 25, 250)
	_mouse_number = _label("100%", 15, INK)
	_mouse_number.custom_minimum_size.x = 41
	_row(form, "Чувствительность мыши", _slider_row(_mouse, _mouse_number))
	_mouse.value_changed.connect( func(value: float) -> void :
		_mouse_number.text = "%d%%" % int(value)
		_feedback(prefs.apply_sensitivity(int(value))))

	_note = _label("", 14, TEAL)
	_note.custom_minimum_size.y = 19
	_front.add_child(_note)
	var buttons: = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	_front.add_child(buttons)
	_back = _button("Назад · Esc", "SettingsBack")
	_back.pressed.connect(close)
	buttons.add_child(_back)
	_apply = _button("Применить экран", "ApplyVideo", true)
	_apply.pressed.connect( func() -> void : _start_trial(_draft()))
	_apply.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(_apply)

	_confirm = VBoxContainer.new()
	_confirm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_confirm.add_theme_constant_override("separation", 9)
	all.add_child(_confirm)
	_seconds = _label("15 сек. до возврата", 27, DARK)
	_confirm.add_child(_seconds)
	var explanation: = _label("Если ничего не нажать, вернём прежний режим.", 16, MUTED)
	_confirm.add_child(explanation)
	var spacer: = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_confirm.add_child(spacer)
	var votes: = HBoxContainer.new()
	votes.add_theme_constant_override("separation", 10)
	_confirm.add_child(votes)
	_revert = _button("Вернуть · Esc", "RevertVideo")
	_revert.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_revert.pressed.connect( func() -> void : _cancel_trial("Вернули предыдущие параметры экрана."))
	votes.add_child(_revert)
	_keep = _button("Оставить", "KeepVideo", true)
	_keep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_keep.pressed.connect(_keep_trial)
	votes.add_child(_keep)
	_confirm.hide()
	_cycle_focus([_mode, _resolution, _vsync, _sound, _test_sound, _ambience, _effects, _sound_credits, _mouse, _back, _apply])
	_cycle_focus([_revert, _keep])

func _show_audio_credits() -> void :
	if not is_instance_valid(_credits_window):
		_credits_window = AcceptDialog.new()
		_credits_window.title = "Авторы звуков"
		_credits_window.get_ok_button().text = "Закрыть"
		var content: = TextEdit.new()
		content.editable = false
		content.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		content.text = FileAccess.get_file_as_string("res://docs/audio/CREDITS.txt")
		content.text += "\n\nДвижок Godot — https://godotengine.org/license/\n" + Engine.get_license_text()
		for font_license in ["Caveat-LICENSE.txt", "Jost-OFL.txt", "Oswald-OFL.txt", "DejaVu-LICENSE.txt"]:
			content.text += "\n\n" + font_license + "\n" + FileAccess.get_file_as_string("res://gameplay/boardwalk_print/" + font_license)
		_credits_window.add_child(content)
		add_child(_credits_window)
	_credits_window.popup_centered(Vector2i(mini(700, maxi(300, get_window().size.x - 32)), mini(480, maxi(235, get_window().size.y - 64))))

func _feedback(result: Error) -> void :
	_note.text = "Сохранено на этом компьютере." if result == OK else "Действует сейчас. Файл настроек недоступен."

func cycle_tab(back: bool) -> void :
	var items: Array[Control] = []
	if _confirm.visible:
		items.assign([_revert, _keep])
	else:
		for item: Control in [_mode, _resolution, _vsync, _sound, _test_sound, _ambience, _effects, _sound_credits, _mouse, _back, _apply]:
			if item is BaseButton and item.disabled:
				continue
			items.append(item)
	var i: = items.find(get_viewport().gui_get_focus_owner())
	items[posmod(i + (-1 if back else 1), items.size())].grab_focus()

func _cycle_focus(items: Array[Control]) -> void :
	for i in items.size():
		items[i].focus_next = items[i].get_path_to(items[(i + 1) % items.size()])
		items[i].focus_previous = items[i].get_path_to(items[(i + items.size() - 1) % items.size()])

func _slider_row(slider: HSlider, numeric: Label, extra: Button = null) -> HBoxContainer:
	var line: = HBoxContainer.new()
	line.add_theme_constant_override("separation", 7)
	line.add_child(slider)
	line.add_child(numeric)
	if is_instance_valid(extra):
		line.add_child(extra)
	return line

func _row(parent: VBoxContainer, title: String, value: Control) -> Label:
	var line: = HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	parent.add_child(line)
	var caption: = _label(title, 15, INK)
	caption.custom_minimum_size.x = 192.0
	line.add_child(caption)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(value)
	return caption

func _option(control_name: String) -> OptionButton:
	var control: = OptionButton.new()
	control.name = control_name
	control.custom_minimum_size.y = 35
	return control

func _slider(control_name: String, low: int, high: int) -> HSlider:
	var slider: = HSlider.new()
	slider.name = control_name
	slider.focus_mode = Control.FOCUS_ALL
	slider.min_value = low
	slider.max_value = high
	slider.step = 1.0
	slider.custom_minimum_size = Vector2(70, 32)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return slider

func _label(words: String, font_size: int, tint: Color) -> Label:
	var label: = Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _button(title: String, node: String, primary: = false) -> Button:
	var button: = Button.new()
	button.text = title
	button.name = node
	button.custom_minimum_size.y = 36
	if primary:
		button.add_theme_stylebox_override("normal", _box(TEAL, DARK, 7, 10, 5))
		button.add_theme_stylebox_override("hover", _box(DARK, TEAL, 7, 10, 5))
		button.add_theme_stylebox_override("pressed", _box(DARK, DARK, 7, 10, 5))
		for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color"]:
			button.add_theme_color_override(state, CREAM)
	return button

func _theme() -> Theme:
	var theme: = Theme.new()
	theme.default_font_size = 15
	var focus: = _box(Color.TRANSPARENT, SUN, 7, 8, 4, 2)
	for cls in [&"Button", &"OptionButton", &"CheckButton"]:
		theme.set_stylebox("normal", cls, _box(SAND, BORDER, 7, 8, 4))
		theme.set_stylebox("hover", cls, _box(Color("#f9d79c"), BORDER, 7, 8, 4))
		theme.set_stylebox("pressed", cls, _box(Color("#e8c48c"), BORDER, 7, 8, 4))
		theme.set_stylebox("disabled", cls, _box(Color("#e7d8b8"), Color("#bfae8a"), 7, 8, 4))
		theme.set_stylebox("focus", cls, focus)
		for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_selected_color"]:
			theme.set_color(state, cls, INK)
		theme.set_color("font_disabled_color", cls, Color("#5e675b"))
	theme.set_stylebox("panel", "PopupMenu", _box(PAPER, BORDER, 7, 7, 7))
	theme.set_stylebox("hover", "PopupMenu", _box(SAND, BORDER, 5, 6, 3))
	theme.set_color("font_color", "PopupMenu", INK)
	theme.set_color("font_hover_color", "PopupMenu", DARK)
	theme.set_stylebox("slider", "HSlider", _box(SAND, BORDER, 4, 2, 4))
	theme.set_stylebox("grabber_area", "HSlider", _box(TEAL, TEAL, 4, 2, 4))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _box(DARK, DARK, 4, 2, 4))
	return theme

func _box(fill: Color, edge: Color, radius: int, x_pad: int, y_pad: int, weight: = 1) -> StyleBoxFlat:
	var box: = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(weight)
	box.set_corner_radius_all(radius)
	box.content_margin_left = x_pad
	box.content_margin_right = x_pad
	box.content_margin_top = y_pad
	box.content_margin_bottom = y_pad
	return box

static func _preview_tone() -> AudioStreamWAV:
	var sound: = AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var data: = PackedByteArray()
	var frames: = roundi(float(sound.mix_rate) * 0.22)
	data.resize(2 * frames)
	for frame in frames:
		var t: = float(frame) / float(sound.mix_rate)
		var fade: = sin(PI * float(frame) / float(frames - 1))
		var signal_value: = sin(TAU * 523.25 * t) + 0.24 * sin(TAU * 659.25 * t)
		data.encode_s16(frame * 2, roundi(signal_value * fade * fade * 3700.0))
	sound.data = data
	return sound
