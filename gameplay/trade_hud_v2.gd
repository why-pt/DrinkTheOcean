extends Control
## Trade HUD (CanvasLayer child). Strings are display-ready; ratios are 0…1.
## apply_state keys: buyer, quote, price, shortage, target, extracted,
## vessel, cargo, tank, tank_ratio, till, till_ratio, wallet, prompt, hint, actionable,
## activity_text (optional; blank hides the separate island activity card).

const INK := Color("#122e3bee")
const EDGING := Color("#4b7f85")
const CREAM := Color("#fff1d9")
const MUTED := Color("#bed7d4")
const AQUA := Color("#77d7cd")
const CORAL := Color("#ffb082")
const AMBER := Color("#ffc977")

var _ticket: PanelContainer
var _ocean: PanelContainer
var _gear: PanelContainer
var _money: PanelContainer
var _action: PanelContainer
var _activity: PanelContainer
var _buyer: Label
var _quote: Label
var _shortage: Label
var _target: Label
var _extracted: Label
var _cargo: Label
var _tank: Label
var _tank_meter: ProgressBar
var _till: Label
var _wallet: Label
var _till_meter: ProgressBar
var _prompt: Label
var _hint: Label
var _activity_line: Label
var _state: Dictionary = {}
var _modal_open := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ticket = _panel()
	var ticket_stack := _stack(_ticket)
	_line(ticket_stack, "ТЕКУЩИЙ ЗАКАЗ", 12, AQUA)
	_buyer = _line(ticket_stack, "", 23, CREAM)
	_quote = _line(ticket_stack, "", 16, MUTED)
	_shortage = _line(ticket_stack, "", 14, CORAL)
	_activity = _panel()
	var activity_stack := _stack(_activity)
	_line(activity_stack, "ДЕЛА НА ОСТРОВЕ", 12, AMBER)
	_activity_line = _line(activity_stack, "", 14, CREAM)
	_ocean = _panel()
	var ocean_stack := _stack(_ocean)
	_line(ocean_stack, "МИРОВОЙ ОКЕАН", 12, AQUA)
	_target = _line(ocean_stack, "", 18, CREAM)
	_extracted = _line(ocean_stack, "", 15, MUTED)
	_gear = _panel()
	var gear_stack := _stack(_gear)
	_cargo = _line(gear_stack, "", 15, CREAM)
	_tank = _line(gear_stack, "", 14, MUTED)
	_tank_meter = _meter(gear_stack, AQUA)
	_money = _panel()
	var cash_stack := _stack(_money)
	_till = _line(cash_stack, "", 14, MUTED)
	_till_meter = _meter(cash_stack, CORAL)
	_wallet = _line(cash_stack, "", 15, CREAM)
	_action = _panel()
	var action_stack := _stack(_action)
	_prompt = _line(action_stack, "", 18, CREAM)
	_hint = _line(action_stack, "", 14, MUTED)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resized.connect(_layout)
	_render()
	_layout()

func apply_state(state: Dictionary) -> void:
	if _state == state:
		return
	_state = state.duplicate()
	if is_node_ready():
		_render()

func set_modal_open(is_open: bool) -> void:
	_modal_open = is_open
	visible = not _modal_open

func _render() -> void:
	_buyer.text = _value("buyer", "Нет активного заказа")
	_quote.text = _dot_join(_value("quote"), _value("price"))
	_shortage.text = _value("shortage")
	_shortage.visible = not _shortage.text.is_empty()
	_activity_line.text = _value("activity_text").strip_edges()
	_activity.visible = not _activity_line.text.is_empty()
	_target.text = _value("target", "Цель: 1 335 000 000 км³")
	_extracted.text = "Из океана: %s" % _value("extracted", "0 л")
	_cargo.text = _dot_join(_value("vessel", "Кокос"), _value("cargo", "0 л"))
	_tank.text = "Бак: %s" % _value("tank", "0 л")
	_tank_meter.value = clampf(float(_state.get("tank_ratio", 0.0)), 0.0, 1.0)
	_till.text = "Касса: %s" % _value("till", "0 жет.")
	_till_meter.value = clampf(float(_state.get("till_ratio", 0.0)), 0.0, 1.0)
	_wallet.text = "Кошелёк: %s" % _value("wallet", "0 жет.")
	_prompt.text = _value("prompt")
	_hint.text = _value("hint")
	_hint.visible = not _hint.text.is_empty()
	_action.visible = not (_prompt.text.is_empty() and _hint.text.is_empty())
	_prompt.add_theme_color_override("font_color", CREAM if bool(_state.get("actionable", false)) else MUTED)
	_layout()

func _layout() -> void:
	if _ticket == null:
		return
	var edge := 16.0
	var usable := maxf(0.0, size.x - edge * 2.0)
	var stat_width := clampf(usable * 0.25, 190.0, 270.0)
	var top_width := clampf(usable * 0.35, 245.0, 340.0)
	var stacked := usable < 770.0
	if stacked:
		stat_width = maxf(145, (usable - 18.0) * 0.5)
		top_width = stat_width
	var ticket_height := _position(_ticket, Vector2(edge, edge), top_width)
	if _activity.visible:
		_position(_activity, Vector2(edge, edge + ticket_height + 9.0), top_width)
	_position(_ocean, Vector2(size.x - edge - top_width, edge), top_width)
	var bottom := size.y - edge
	var gear_height := _position(_gear, Vector2(edge, bottom), stat_width, true)
	var cash_height := _position(_money, Vector2(size.x - edge - stat_width, bottom), stat_width, true)
	var action_width := minf(610.0, usable if stacked else usable - 2.0 * stat_width - 30.0)
	var action_bottom := bottom - maxf(gear_height, cash_height) - 12.0 if stacked else bottom
	_position(_action, Vector2((size.x - action_width) * 0.5, action_bottom), action_width, true)

func _position(card: PanelContainer, at: Vector2, width: float, bottom_align := false) -> float:
	card.size = Vector2(width, card.get_combined_minimum_size().y)
	card.position = at - Vector2(0, card.size.y if bottom_align else 0.0)
	return card.size.y

func _value(key: String, fallback := "") -> String:
	return str(_state.get(key, fallback))

func _dot_join(a: String, b: String) -> String:
	return "%s · %s" % [a, b] if not a.is_empty() and not b.is_empty() else a + b

func _panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _style(INK, EDGING, 13, 14))
	panel.minimum_size_changed.connect(_layout.call_deferred)
	add_child(panel)
	return panel

func _stack(parent: Control) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 3)
	parent.add_child(column)
	return column

func _line(parent: Control, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _meter(parent: Control, tint: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size.y = 5
	bar.max_value = 1.0
	bar.step = 0.0
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", _style(Color("#345864"), Color.TRANSPARENT, 3, 0))
	bar.add_theme_stylebox_override("fill", _style(tint, Color.TRANSPARENT, 3, 0))
	parent.add_child(bar)
	return bar

func _style(bg: Color, border: Color, radius: int, padding: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(0 if border.a == 0 else 1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding * 0.72
	style.content_margin_bottom = padding * 0.72
	return style
