extends Control
## Client modal. All state, money and occupancy remain owned by Session.
signal opened
signal closed
signal action_requested(plot_id:int, kind:int, expected_revision:int)

const INK := Color("#214952")
const NIGHT := Color("#1c3e45")
const CREAM := Color("#fff3d9")
const PAPER := Color("#fff9eb")
const SEPIA := Color("#6a6454")
const CORAL := Color("#c45e44")
const TEAL := Color("#286a66")
const GOLD := Color("#e6bc74")
const BUILD_NAMES := ["", "Домик", "Кафе", "Ресторан"]
const DRAFT_CLEAR := 0
const NO_DRAFT := -1

var panel: PanelContainer
var _headline: Label
var _ledger: Label
var _stamp: Label
var _message: Label
var _body: VBoxContainer
var _scroll: ScrollContainer
var _closer: Button
var _actions: Dictionary = {}
var _quote: Dictionary = {}
var _draft: Dictionary = {}
var _pending: Dictionary = {}
var _notice := ""
var _notice_error := false
var _departed := false
var _minimum_revision := -1

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dimmer := ColorRect.new()
	dimmer.color = Color("#132f36bb")
	add_child(dimmer)
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel = PanelContainer.new()
	center.add_child(panel)
	panel.add_theme_stylebox_override("panel", _style(PAPER, Color("#bd9870"), 14, 0, true))
	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation",0)
	panel.add_child(shell)
	var heading := PanelContainer.new()
	var cap := _style(NIGHT, NIGHT, 14, 15)
	cap.corner_radius_bottom_left = 0
	cap.corner_radius_bottom_right = 0
	heading.add_theme_stylebox_override("panel",cap)
	shell.add_child(heading)
	var grid := VBoxContainer.new()
	grid.add_theme_constant_override("separation",3)
	heading.add_child(grid)
	var overline := HBoxContainer.new()
	grid.add_child(overline)
	_stamp = _label("ЗЕМЕЛЬНЫЙ ПЛАН", 13, GOLD, false)
	_stamp.size_flags_horizontal = SIZE_EXPAND_FILL
	overline.add_child(_stamp)
	_ledger = _label("", 13, CREAM, false)
	overline.add_child(_ledger)
	_headline = _label("", 27, CREAM)
	grid.add_child(_headline)

	var trim := ColorRect.new()
	trim.color = GOLD
	trim.custom_minimum_size.y = 3
	trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell.add_child(trim)

	_scroll = ScrollContainer.new()
	_scroll.name = "PlotOptions"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	shell.add_child(_scroll)
	var inset := MarginContainer.new()
	for edge in ["top","bottom","left","right"]:
		inset.add_theme_constant_override("margin_"+edge,16 if edge in ["left","right"] else 12)
	_scroll.add_child(inset)
	inset.size_flags_horizontal = SIZE_EXPAND_FILL
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation",8)
	inset.add_child(_body)

	var footer := PanelContainer.new()
	var foot := _style(Color("#f4e3bf"), Color("#f4e3bf"), 14, 12)
	foot.corner_radius_top_left = 0
	foot.corner_radius_top_right = 0
	footer.add_theme_stylebox_override("panel", foot)
	shell.add_child(footer)
	var notice_col := VBoxContainer.new()
	notice_col.add_theme_constant_override("separation",6)
	footer.add_child(notice_col)
	_message = _label("", 13, INK)
	_message.name = "PlotNotice"
	_message.hide()
	notice_col.add_child(_message)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation",4)
	notice_col.add_child(controls)
	var hint := _label("Tab  выбор    Enter  нажать", 12, SEPIA, false)
	hint.size_flags_horizontal = SIZE_EXPAND_FILL
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	controls.add_child(hint)
	_closer = _button("Закрыть · Esc", false)
	_closer.name = "PlotClose"
	controls.add_child(_closer)
	_closer.pressed.connect(close_panel)
	resized.connect(_fit)
	_fit()
	hide()

func open_quote(data:Dictionary) -> void:
	if not is_node_ready() or int(data.get("id",-1)) < 0:
		return
	if is_visible_in_tree() and plot_id()==int(data.id):
		refresh_quote(data)
		return
	_quote = data.duplicate(true)
	_draft.clear()
	_departed = not bool(data.get("in_range",true))
	_minimum_revision = -1
	_notice = ""
	_notice_error = false
	show()
	_render()
	opened.emit()
	_closer.grab_focus()

func plot_id() -> int:
	return int(_quote.get("id",-1))

func close_panel() -> void:
	if not visible:
		return
	var focus := get_viewport().gui_get_focus_owner()
	if is_instance_valid(focus) and is_ancestor_of(focus):
		focus.release_focus()
	hide()
	_quote.clear()
	_draft.clear()
	_notice = ""
	_departed = false
	closed.emit()

func reset_session() -> void:
	# Disconnect is the only place pending requests may be forgotten. A late
	# result from a closed panel cannot be confused with a second purchase.
	_pending.clear()
	close_panel()

func refresh_quote(data:Dictionary) -> void:
	if not visible or int(data.get("id",-1))!=plot_id():
		return
	if int(data.get("revision",-1)) < maxi(_minimum_revision,int(_quote.get("revision",-1))):
		return
	var in_range := bool(data.get("in_range",true))
	if data == _quote and _departed == (not in_range) and _minimum_revision<0:
		return
	var old_draft := _draft.duplicate(true)
	var old_rev := int(_quote.get("revision",-1))
	_quote = data.duplicate(true)
	_minimum_revision = -1
	_departed = not in_range
	if not old_draft.is_empty() and not _matches(old_draft):
		_draft.clear()
		_notice = "Условия изменились. Проверьте стоимость и выберите заново."
		_notice_error = true
	elif old_rev != int(_quote.get("revision",-1)) and not _pending.has(plot_id()):
		_notice = "Напарник изменил участок. План обновлён."
		_notice_error = false
	_render()

func invalidate(message:String) -> void:
	if not visible or (_departed and _notice == message):
		return
	_departed = true
	_draft.clear()
	_notice = message
	_notice_error = true
	_render()

func apply_result(id:int, ok:bool, message:String, fresh:Dictionary={}) -> void:
	if not _pending.has(id):
		return
	var sent:Dictionary = _pending[id]
	_pending.erase(id)
	if not visible or id!=plot_id():
		return
	var has_fresh := not fresh.is_empty() and int(fresh.get("id",-1))==id and int(fresh.get("revision",-1))>=int(_quote.get("revision",-1))
	if has_fresh:
		_quote = fresh.duplicate(true)
		_departed = not bool(fresh.get("in_range",true))
	_minimum_revision = int(sent.revision)+1 if ok and int(_quote.get("revision",-1))<=int(sent.revision) else (-1 if has_fresh or ok else int(sent.revision))
	_draft.clear()
	_notice = message if not message.is_empty() else ("Готово." if ok else "Не удалось выполнить действие. План обновлён.")
	_notice_error = not ok
	_render()
	_closer.grab_focus()

func _input(event:InputEvent) -> void:
	if not is_visible_in_tree() or not (event is InputEventKey):
		return
	var code:int=event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
	if code == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo:
			if not _draft.is_empty():
				_cancel_draft()
			else:
				close_panel()
	elif code in [KEY_E,KEY_F]:
		# The modal never forwards a purchase key to the world underneath.
		get_viewport().set_input_as_handled()
	elif event.echo and code in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
		get_viewport().set_input_as_handled()

func _fit() -> void:
	if not is_instance_valid(panel):
		return
	var max_height := 573.0
	if not _draft.is_empty():
		max_height=340.0
	elif not bool(_quote.get("cleared",false)) or int(_quote.get("building",0))>0:
		max_height=338.0
	panel.custom_minimum_size = Vector2(minf(630.0,maxf(270.0,size.x-26.0)),minf(max_height,maxf(274.0,size.y-26.0)))

func _fit_offer(kind:int) -> Dictionary:
	if kind == DRAFT_CLEAR:
		return {"kind":0,"name":"Расчистить участок","cost":int(_quote.get("clear_cost",-1)),
			"benefit":"Освободите место для стройки. Здание выбирается отдельно.",
			"available":bool(_quote.get("clear_available",true)), "reason":String(_quote.get("clear_reason","Расчистка пока недоступна."))}
	for raw in _quote.get("options", []):
		if raw is Dictionary and int(raw.get("kind",-1))==kind:
			return raw
	return {}

func _reason(kind:int, offer:Dictionary) -> String:
	if _departed:
		return "Вернитесь к табличке участка."
	if _pending.has(plot_id()):
		return "Ждём ответ хоста."
	if _minimum_revision>=0 or int(_quote.get("revision",-1))<0:
		return "Нет актуальной цены."
	if not bool(_quote.get("surveyed",false)):
		return "Сначала обследуйте этот район острова."
	if int(_quote.get("building",0)) > 0:
		return "Участок уже застроен."
	if (kind == DRAFT_CLEAR) == bool(_quote.get("cleared",false)):
		return "Участок уже расчищен." if kind==DRAFT_CLEAR else "Сначала расчистите участок."
	if not bool(offer.get("available",true)):
		return String(offer.get("reason","Пока недоступно."))
	var cost := int(offer.get("cost",-1))
	var balance := int(_quote.get("wallet",0))
	if cost < 0:
		return "Цена неизвестна."
	if balance < cost:
		return "Не хватает %d жет." % (cost-balance)
	return ""

func _present_choice(kind:int) -> void:
	var offer := _fit_offer(kind)
	if offer.is_empty() or not _reason(kind,offer).is_empty():
		return
	_draft = {"id":plot_id(),"kind":kind,"revision":int(_quote.revision),"cost":int(offer.cost)}
	_notice = ""
	_render()
	# Focus defaults to Back; holding Enter on a choice is not confirmation.
	if _actions.has("back"):
		_actions.back.grab_focus()

func _matches(draft:Dictionary) -> bool:
	var kind := int(draft.get("kind",NO_DRAFT))
	var offer := _fit_offer(kind)
	return not offer.is_empty() and int(draft.id)==plot_id() and int(draft.revision)==int(_quote.get("revision",-1)) and int(draft.cost)==int(offer.get("cost",-1)) and _reason(kind,offer).is_empty()

func _send_draft() -> void:
	if _draft.is_empty() or not _matches(_draft):
		_draft.clear()
		_notice = "План устарел. Проверьте новый расчёт."
		_notice_error = true
		_render()
		return
	var sending := _draft.duplicate(true)
	_pending[int(sending.id)] = sending
	_draft.clear()
	_notice = ""
	_render()
	_closer.grab_focus()
	action_requested.emit(int(sending.id),int(sending.kind),int(sending.revision))

func _cancel_draft() -> void:
	_draft.clear()
	_render()
	_closer.grab_focus()

func _render() -> void:
	if not is_node_ready():
		return
	var focus := get_viewport().gui_get_focus_owner()
	var focus_key:Variant = null
	for k in _actions:
		if focus==_actions[k]:
			focus_key=k
			break
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_actions.clear()
	_headline.text = String(_quote.get("name","Участок"))
	_stamp.text = "ОСТРОВ • УЧАСТОК %02d" % (plot_id()+1)
	_ledger.text = "Общий счёт: %d жет." % int(_quote.get("wallet",0))
	_message.text = _notice
	_message.add_theme_color_override("font_color", Color("#943c2e") if _notice_error else TEAL)
	_message.visible = not _notice.is_empty()
	if _pending.has(plot_id()):
		_message.text = "Ждём ответ хоста. Повторно деньги не списываются."
		_message.show()
	if not _draft.is_empty():
		_render_confirmation()
	elif not bool(_quote.get("surveyed",false)):
		_info("Нужна разведка", String(_quote.get("status","Отметьте ближайшую веху района, чтобы открыть участок."))+"\nОтметить веху у знака: V.", GOLD)
	elif int(_quote.get("building",0))>0:
		var built:=clampi(int(_quote.building),1,3)
		var offer:=_fit_offer(built)
		_info("Построено: %s" % String(offer.get("name",BUILD_NAMES[built])), String(offer.get("benefit","Участок занят. Повторного списания не будет.")), TEAL)
	elif not bool(_quote.get("cleared",false)):
		_body.add_child(_label("Сначала подготовьте площадку. Земля и постройка оплачиваются отдельно.",15,SEPIA))
		_render_offer(DRAFT_CLEAR)
	else:
		_body.add_child(_label("Выберите одно здание. Участок общий для вас и напарника.",15,SEPIA))
		for kind in [1,2,3]:
			_render_offer(kind)
	if focus_key!=null and _actions.has(focus_key) and not _actions[focus_key].disabled:
		_actions[focus_key].grab_focus()
	elif focus and not is_instance_valid(focus.get_parent()):
		_closer.grab_focus()
	_fit()

func _render_confirmation() -> void:
	var kind := int(_draft.kind)
	var offer := _fit_offer(kind)
	var name_text := String(offer.get("name","Постройка"))
	var price_text := "%d жет." % int(_draft.cost)
	var after := maxi(0,int(_quote.get("wallet",0))-int(_draft.cost))
	_info("Подтвердите: %s" % name_text,"%s\nСтоимость: %s · Останется: %d жет." % [String(offer.get("benefit","")),price_text,after],CORAL)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	_body.add_child(row)
	var back := _button("Назад",false)
	back.size_flags_horizontal=SIZE_EXPAND_FILL
	row.add_child(back)
	back.pressed.connect(_cancel_draft)
	_actions["back"] = back
	var send := _button("Подтвердить · "+price_text,true)
	send.size_flags_horizontal=SIZE_EXPAND_FILL
	row.add_child(send)
	send.pressed.connect(_send_draft)
	_actions["send"] = send

func _render_offer(kind:int) -> void:
	var offer := _fit_offer(kind)
	if offer.is_empty():
		return
	var reason := _reason(kind,offer)
	var tint:Color = [CORAL,TEAL,Color("#a25843"),Color("#7f6238")][kind]
	var title := String(offer.get("name","Недоступно"))
	var cost := int(offer.get("cost",-1))
	var caption := _card(title,String(offer.get("benefit","")),tint,kind)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation",8)
	caption.add_child(footer)
	var price := _label("Цена: %d жет." % cost if cost>=0 else "Нет цены",14,INK,false)
	price.size_flags_horizontal=SIZE_EXPAND_FILL
	footer.add_child(price)
	var button := _button("К расчистке" if kind==DRAFT_CLEAR else "Выбрать",true)
	button.disabled=not reason.is_empty()
	button.name = "ClearPlot" if kind==DRAFT_CLEAR else "SelectBuilding%d" % kind
	button.tooltip_text=reason
	footer.add_child(button)
	button.pressed.connect(_present_choice.bind(kind))
	_actions[kind] = button
	if not reason.is_empty():
		caption.add_child(_label(reason,13,Color("#913f33")))

func _info(title:String, desc:String, tint:Color) -> void:
	_card(title,desc,tint,NO_DRAFT)

func _card(title:String, desc:String, tint:Color, icon: int) -> VBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",_style(Color("#fffdf3"), Color("#d6c3a3"),9,10))
	_body.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",9)
	card.add_child(row)
	if icon>=0:
		var mark := PlotMark.new()
		mark.kind=icon
		mark.tint=tint
		mark.custom_minimum_size=Vector2(45,42)
		mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
		row.add_child(mark)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",3)
	body.size_flags_horizontal=SIZE_EXPAND_FILL
	row.add_child(body)
	body.add_child(_label(title,18,tint))
	if not desc.is_empty():
		body.add_child(_label(desc,14,SEPIA))
	return body

func _style(bg:Color, edge:Color, radius:int, pad:int, with_shadow:bool=false) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left=pad
	s.content_margin_right=pad
	s.content_margin_top=pad
	s.content_margin_bottom=pad
	if with_shadow:
		s.shadow_color=Color("#152e35bc")
		s.shadow_size=14
		s.shadow_offset=Vector2(0,7)
	return s

func _label(words:String, px:int, color:Color, wrap:bool=true) -> Label:
	var label := Label.new()
	label.text=words
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",color)
	if wrap:
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return label

func _button(words:String, strong:bool) -> Button:
	var button := Button.new()
	button.text=words
	button.custom_minimum_size.y=34
	button.add_theme_font_size_override("font_size",14)
	button.add_theme_color_override("font_color",Color.WHITE if strong else INK)
	button.add_theme_color_override("font_hover_color",Color.WHITE if strong else INK)
	button.add_theme_color_override("font_pressed_color",Color.WHITE if strong else INK)
	button.add_theme_color_override("font_disabled_color",Color("#726d59"))
	button.add_theme_color_override("font_focus_color",Color.WHITE if strong else INK)
	button.add_theme_stylebox_override("normal",_style(TEAL if strong else CREAM,TEAL if strong else Color("#bc9c66"),7,7))
	button.add_theme_stylebox_override("hover",_style(Color("#317e76") if strong else Color("#fff9e7"),TEAL,7,7))
	button.add_theme_stylebox_override("pressed",_style(NIGHT if strong else GOLD,NIGHT,7,7))
	button.add_theme_stylebox_override("disabled",_style(Color("#eee7d6"),Color("#d4c9ac"),7,7))
	var ring := _style(Color.TRANSPARENT,CORAL,7,0)
	ring.set_border_width_all(2)
	button.add_theme_stylebox_override("focus",ring)
	return button

class PlotMark extends Control:
	var kind:=0
	var tint:=TEAL
	func _draw() -> void:
		var middle:=Vector2(size.x/2.0,23)
		draw_circle(middle,20,Color("#f4e7ca"),true,-1,true)
		var path:=PackedVector2Array()
		match kind:
			0:
				path = PackedVector2Array([Vector2(-13,10),Vector2(-7,1),Vector2(-1,4),Vector2(4,-3),Vector2(13,10),Vector2(-13,10)])
				_stroke([Vector2(4,-2),Vector2(4,-13),Vector2(12,-10),Vector2(4,-7)],middle)
			1:
				path = PackedVector2Array([Vector2(-12,1),Vector2(0,-11),Vector2(12,1),Vector2(9,1),Vector2(9,11),Vector2(-9,11),Vector2(-9,1)])
				_stroke([Vector2(-2,10),Vector2(-2,3),Vector2(3,3),Vector2(3,10)],middle)
			2:
				path = PackedVector2Array([Vector2(-9,-5),Vector2(7,-5),Vector2(7,4),Vector2(4,8),Vector2(-6,8),Vector2(-9,4),Vector2(-9,-5)])
				_stroke([Vector2(7,-2),Vector2(13,-2),Vector2(13,3),Vector2(7,3)],middle)
				_stroke([Vector2(-10,11),Vector2(12,11)],middle)
			_:
				path = PackedVector2Array([Vector2(-12,8),Vector2(-8,1),Vector2(-3,-2),Vector2(4,-2),Vector2(9,2),Vector2(12,8),Vector2(-12,8)])
				_stroke([Vector2(-14,11),Vector2(14,11)],middle)
				draw_circle(middle+Vector2(0,-5),2,tint,true,-1,true)
		_stroke(path,middle)
	func _stroke(points:PackedVector2Array, centre:Vector2) -> void:
		var absolute:=PackedVector2Array()
		for p in points: absolute.append(p+centre)
		draw_polyline(absolute,tint,2.1,true)
