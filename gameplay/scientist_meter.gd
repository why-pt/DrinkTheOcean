extends PanelContainer
## Standalone Scientist panel. The caller owns measurements, validity and networking.
signal adjustment_requested(delta_ml: int)
signal confirm_requested
signal cancel_requested

const LAB_ICON := '<svg xmlns="http://www.w3.org/2000/svg" width="56" height="56"><rect x="2" y="2" width="52" height="52" rx="13" fill="#204957" stroke="#719697" stroke-width="2"/><path d="M25 14h10m-8 0v12L17 43q-2 4 3 4h20q5 0 3-4L33 26V14" fill="#1e3c46" stroke="#fff1cc" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/><path d="M23 36q5-2 8 0t6 0l5 8H19z" fill="#79d8ca"/><path d="M10 15l4-4 9 9-4 4z" fill="#ffc977"/><path d="M18 22l-5 5M12 29l-2 2" stroke="#8ae2d4" stroke-width="2" stroke-linecap="round"/></svg>'
const NAVY := Color("#172e38")
const CREAM := Color("#fff1cc")
const AQUA := Color("#8ae2d4")
const AMBER := Color("#ffc977")
const MUTED := Color("#a7c2c0")
const RED := Color("#ffad94")

class ScaleStrip extends Control:
	const TRACK := Color("#132730")
	const EDGE := Color("#43636b")
	const AQUA := Color("#8ae2d4")
	const CREAM := Color("#fff1cc")
	const AMBER := Color("#ffc977")
	const RED := Color("#ffad94")
	var error_ml := 0
	var tolerance_ml := 10
	var active := false

	func _ready() -> void:
		custom_minimum_size = Vector2(280, 34)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var middle := size.x * 0.5
		var bar := Rect2(7.0, 10.0, size.x - 14.0, 13.0)
		if bar.size.x <= 0.0:
			return
		draw_rect(bar, TRACK)
		draw_rect(bar, EDGE, false, 1.0)
		var range_ml := maxi(15, tolerance_ml * 3)
		var half := bar.size.x * 0.5
		var zone := half * float(tolerance_ml) / float(range_ml)
		draw_rect(Rect2(middle - zone, bar.position.y + 1.0, 2.0 * zone, bar.size.y - 2.0), Color("#35675f"))
		for i in range(-3, 4):
			var x := middle + float(i) * half / 3.0
			draw_line(Vector2(x, 24.0), Vector2(x, 31.0 if i == 0 else 28.0), EDGE, 1.0)
		draw_line(Vector2(middle, 5.0), Vector2(middle, 25.0), CREAM, 1.0)
		if active:
			var p := middle + half * clampf(float(error_ml) / float(range_ml), -1.0, 1.0)
			var color := AQUA if absi(error_ml) <= tolerance_ml else (RED if error_ml > 0 else AMBER)
			draw_line(Vector2(p, 7.0), Vector2(p, 25.0), color, 3.0)
			draw_colored_polygon(PackedVector2Array([Vector2(p - 5.0, 1.0), Vector2(p + 5.0, 1.0), Vector2(p, 8.0)]), color)

var _current := Label.new()
var _goal := Label.new()
var _status := Label.new()
var _strip := ScaleStrip.new()
var _steps: Dictionary = {}
var _confirm := Button.new()
var _cancel := Button.new()
var _may_confirm := true
var _measured_ml := 0
var _target_ml := 750
var _tolerance_ml := 10
var _active := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var panel := StyleBoxFlat.new()
	panel.bg_color = NAVY
	panel.border_color = Color("#628a88")
	panel.set_corner_radius_all(14)
	panel.set_border_width_all(1)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		panel.set_content_margin(side, 14)
	add_theme_stylebox_override("panel", panel)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 6)
	add_child(content)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 10)
	content.add_child(heading)
	heading.add_child(_icon())
	heading.add_child(_label("Точный налив", 25, CREAM))
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 22)
	content.add_child(pair)
	_reading(pair, _current, "НАЛИТО", AQUA)
	_reading(pair, _goal, "ЦЕЛЬ", CREAM)
	content.add_child(_strip)
	_status.add_theme_font_size_override("font_size", 15)
	content.add_child(_status)
	var steps_title := _label("ИЗМЕНИТЬ ОБЪЁМ · МЛ", 12, AMBER)
	content.add_child(steps_title)
	var step_grid := GridContainer.new()
	step_grid.columns = 3
	step_grid.add_theme_constant_override("h_separation", 5)
	step_grid.add_theme_constant_override("v_separation", 5)
	content.add_child(step_grid)
	for step in [-100, -10, -1, 100, 10, 1]:
		var button := Button.new()
		button.text = ("+%d" % step) if step > 0 else "−%d" % absi(step)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_button_style(button, false)
		step_grid.add_child(button)
		button.pressed.connect(_adjust.bind(step))
		_steps[step] = button
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 7)
	content.add_child(actions)
	_cancel.text = "Отмена"
	_confirm.text = "Подтвердить"
	_button_style(_cancel, false)
	_button_style(_confirm, true)
	_cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_cancel)
	actions.add_child(_confirm)
	_cancel.pressed.connect(func(): cancel_requested.emit())
	_confirm.pressed.connect(func():
		if not _confirm.disabled:
			confirm_requested.emit())
	_refresh()

## Contract: volume and tolerance are integer mL. Out-of-band data can still be displayed.
func set_measurement(measured_ml: int, target_ml := 750, tolerance_ml := 10) -> void:
	_measured_ml = maxi(0, measured_ml)
	_target_ml = maxi(0, target_ml)
	_tolerance_ml = maxi(0, tolerance_ml)
	_active = true
	_refresh()

func clear() -> void:
	_active = false
	_measured_ml = 0
	_refresh()

## Optional explicit caller decision; the widget does not judge order validity.
func set_confirmation_available(allowed: bool) -> void:
	_may_confirm = allowed
	_confirm.disabled = not _active or not allowed

func _adjust(step: int) -> void:
	if _active:
		adjustment_requested.emit(step)

func _refresh() -> void:
	_current.text = "%d мл" % _measured_ml if _active else "— мл"
	_goal.text = "%d мл" % _target_ml
	var error := _measured_ml - _target_ml
	var limit := "Допуск ±%d мл" % _tolerance_ml
	if not _active:
		_status.text = limit + "  ·  Ожидание"
		_status.add_theme_color_override("font_color", MUTED)
	elif error == 0:
		_status.text = limit + "  ·  Точное попадание"
		_status.add_theme_color_override("font_color", AQUA)
	elif absi(error) <= _tolerance_ml:
		_status.text = limit + "  ·  В допуске (%+d мл)" % error
		_status.add_theme_color_override("font_color", AQUA)
	else:
		_status.text = limit + ("  ·  Не хватает %d мл" % -error if error < 0 else "  ·  Лишние %d мл" % error)
		_status.add_theme_color_override("font_color", AMBER if error < 0 else RED)
	_strip.active = _active
	_strip.error_ml = error
	_strip.tolerance_ml = _tolerance_ml
	_strip.queue_redraw()
	for button: Button in _steps.values():
		button.disabled = not _active
	_confirm.disabled = not _active or not _may_confirm

func _reading(pair: HBoxContainer, value: Label, title: String, color: Color) -> void:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 0)
	pair.add_child(box)
	box.add_child(_label(title, 12, MUTED))
	value.add_theme_font_size_override("font_size", 27)
	value.add_theme_color_override("font_color", color)
	box.add_child(value)

func _label(words: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _icon() -> TextureRect:
	var image := Image.new()
	image.load_svg_from_string(LAB_ICON, 2.0)
	var rect := TextureRect.new()
	rect.texture = ImageTexture.create_from_image(image)
	rect.custom_minimum_size = Vector2(44, 44)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

func _button_style(button: Button, primary: bool) -> void:
	button.custom_minimum_size.y = 33
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_color_override("font_color", CREAM)
	button.add_theme_color_override("font_hover_color", CREAM)
	button.add_theme_color_override("font_disabled_color", MUTED)
	_button_box(button, "normal", Color("#356564") if primary else Color("#294550"), Color("#78a49d"))
	_button_box(button, "hover", Color("#3d7370"), AQUA)
	_button_box(button, "pressed", Color("#243f49"), AQUA)
	_button_box(button, "disabled", Color("#26383d"), Color("#506366"))
	_button_box(button, "focus", Color.TRANSPARENT, AMBER)

func _button_box(button: Button, state: String, bg: Color, edge: Color) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = edge
	box.set_corner_radius_all(7)
	box.set_border_width_all(1)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_content_margin(side, 6)
	button.add_theme_stylebox_override(state, box)
