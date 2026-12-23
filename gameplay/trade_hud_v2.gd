extends Control
## Canvas-only presentation. Display strings and available key hints continue
## to come from Main. Personal equipment presentation has no input bindings.
const Art = preload("res://gameplay/island_hud_surfaces.gd")
const KEY_HINTS := ["E", "F", "C", "L", "T", "R", "H", "G", "J", "K", "V", "P"]

const HandArt=preload("res://gameplay/hand_item_art.gd")
var _belt:=preload("res://gameplay/hand_quickbar.gd").new()
var _belt_ready:=false
var _hand_slots:Array=[]
var _hand_active:=-1
var _hand_tier:=0
var _hand_bearing:=""
var _ticket: PanelContainer
var _ocean: PanelContainer
var _gear: PanelContainer
var _tank_card: PanelContainer
var _money: PanelContainer
var _action: PanelContainer
var _activity: PanelContainer
var _buyer: Label
var _quote: Label
var _shortage: Label
var _target: Label
var _extracted: Label
var _vessel: Label
var _cargo: Label
var _tank: Label
var _tank_meter: ProgressBar
var _till: Label
var _wallet: Label
var _till_meter: ProgressBar
var _prompt: Label
var _hint: Label
var _keys: HFlowContainer
var _activity_title: Label
var _activity_line: Label
var _bold: FontVariation
var _state: Dictionary = {}
var _key_source := PackedStringArray()
var _viewfinder_visible := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bold = FontVariation.new()
	_bold.base_font = ThemeDB.fallback_font
	_bold.variation_embolden = .35
	_ticket = _panel("ticket",12,8)
	var ticket_stack := _stack(_ticket)
	_line(ticket_stack,"ТЕКУЩИЙ ЗАКАЗ",11,Art.MOSS,true)
	_buyer = _line(ticket_stack,"",20,Art.INK,true)
	_quote = _line(ticket_stack,"",14,Art.SOFT)
	_shortage = _line(ticket_stack,"",12,Art.RED,true)
	_activity = _panel("hint",10,7)
	var activity_stack := _stack(_activity)
	_activity_title = _line(activity_stack,"ДЕЛА НА ОСТРОВЕ",10,Art.MOSS,true)
	_activity_line = _line(activity_stack,"",13,Art.INK)
	_ocean = _panel("ocean",12,8)
	var ocean_stack := _stack(_ocean)
	_line(ocean_stack,"МИРОВОЙ ОКЕАН",11,Art.MOSS,true)
	_target = _line(ocean_stack,"",16,Art.INK,true)
	_extracted = _line(ocean_stack,"",13,Art.SOFT)
	_tank_card = _panel("note",10,8)
	var gear_stack := _stack(_tank_card)
	_line(gear_stack,"ОБЩИЙ БАК",10,Art.MOSS,true)
	_tank = _line(gear_stack,"",16,Art.INK,true)
	_tank_meter = _meter(gear_stack,Art.WATER)
	_money = _panel("note",10,7)
	var cash_stack := _stack(_money)
	_line(cash_stack,"ВЫРУЧКА",10,Art.MOSS,true)
	_till = _line(cash_stack,"",13,Art.INK,true)
	_till_meter = _meter(cash_stack,Art.TERRACOTTA)
	_wallet = _line(cash_stack,"",13,Art.SOFT)
	_gear = _panel("gear",13,9)
	var slot_stack := _stack(_gear)
	slot_stack.add_child(_belt)
	_belt.visible=_belt_ready
	_vessel = _line(slot_stack,"",17,Art.INK,true)
	_vessel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cargo = _line(slot_stack,"",15,Art.SOFT,true)
	_cargo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_action = _panel("hint",10,7)
	var action_stack := _stack(_action)
	_keys = HFlowContainer.new()
	_keys.alignment = FlowContainer.ALIGNMENT_CENTER
	_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keys.add_theme_constant_override("h_separation",15)
	_keys.add_theme_constant_override("v_separation",3)
	action_stack.add_child(_keys)
	_prompt = _line(action_stack,"",15,Art.INK,true)
	_hint = _line(action_stack,"",13,Art.SOFT)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resized.connect(_layout)
	_render()

func apply_state(state: Dictionary) -> void:
	if _state == state:
		return
	_state = state.duplicate()
	if is_node_ready():
		_render()

## Personal equipment snapshot only; this painter never privileges a local guess.
func apply_hotbar(slots:Array, active:int, tool_tier:int, heading:String="")->void:
	if slots.size()!=5 or active<0 or active>5:return
	if _belt_ready and slots==_hand_slots and active==_hand_active and tool_tier==_hand_tier and heading==_hand_bearing:return
	_hand_slots=slots.duplicate();_hand_active=active;_hand_tier=tool_tier;_hand_bearing=heading;_belt_ready=true
	if is_node_ready():
		_render_belt();_layout()

func _render_belt()->void:
	if not _belt_ready:return
	_belt.visible=true;_belt.present(_hand_slots,_hand_active,_hand_tier)
	var item:=int(_hand_slots[_hand_active-1]) if _hand_active>0 else 0
	_vessel.text=HandArt.title(item,_hand_tier,_hand_active==0)
	if _hand_active==0:
		_cargo.text=_hand_bearing if not _hand_bearing.is_empty() else "Ориентирование"
	else:
		_cargo.text=_value("cargo","0 л")

func set_modal_open(is_open: bool) -> void:
	visible = not is_open

## Optional .7 integration: reserve the *actual* visible postcard framing,
## caption and acceptance receipt without touching its texture or input logic.
func set_viewfinder_visible(open: bool) -> void:
	if _viewfinder_visible != open:
		_viewfinder_visible = open
		_layout()

func _render() -> void:
	_buyer.text = _value("buyer","Нет активного заказа")
	_quote.text = _dot_join(_value("quote"),_value("price"))
	_quote.visible = not _quote.text.is_empty()
	_shortage.text = _value("shortage")
	_shortage.visible = not _shortage.text.is_empty()
	_activity_title.text = _value("activity_title","ДЕЛА НА ОСТРОВЕ")
	_activity_line.text = _value("activity_text").strip_edges()
	_activity.visible = not _activity_line.text.is_empty()
	_target.text = _value("target","Цель: 1 335 000 000 км³")
	_extracted.text = "Из океана: %s" % _value("extracted","0 л")
	_vessel.text = _value("vessel","Кокос")
	_cargo.text = _value("cargo","0 л")
	_render_belt()
	_tank.text = _value("tank","0 л")
	_tank_meter.value = clampf(float(_state.get("tank_ratio",0.0)),0.0,1.0)
	_till.text = "Касса: %s" % _value("till","0 жет.")
	_till_meter.value = clampf(float(_state.get("till_ratio",0.0)),0.0,1.0)
	_wallet.text = "Кошелёк: %s" % _value("wallet","0 жет.")
	var main_tip := _value("prompt")
	var extra_tip := _value("hint")
	var next_keys := PackedStringArray()
	var other_tips := PackedStringArray()
	for raw in main_tip.split("  /  ",false):
		_route_hint(raw,next_keys,other_tips)
	for raw in extra_tip.split("\n",false):
		_route_hint(raw,next_keys,other_tips,false)
	_set_keys(next_keys)
	_prompt.text = " · ".join(other_tips)
	_prompt.visible = not _prompt.text.is_empty()
	var help: PackedStringArray = []
	for raw in extra_tip.split("\n",false):
		if _key_parts(raw).size() != 2:
			help.append(raw)
	_hint.text = "\n".join(help)
	_hint.visible = not _hint.text.is_empty()
	_action.visible = _keys.visible or _prompt.visible or _hint.visible
	_layout()

func _key_parts(text: String) -> PackedStringArray:
	# Presentation of existing Main prompt labels; no remapping or key capture.
	var parts := text.split(" · ",true,1)
	if parts.size() == 2 and parts[0] in KEY_HINTS:
		return parts
	return []

func _route_hint(line: String, actions: PackedStringArray, plain: PackedStringArray, append_plain := true) -> void:
	if _key_parts(line).size() == 2:
		actions.append(line)
	elif append_plain:
		plain.append(line)

func _set_keys(next_keys: PackedStringArray) -> void:
	_keys.visible = not next_keys.is_empty()
	if next_keys == _key_source:
		return
	_key_source = next_keys
	for old in _keys.get_children():
		_keys.remove_child(old)
		old.queue_free()
	for raw in _key_source:
		var parts := _key_parts(raw)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation",6)
		_keys.add_child(row)
		var chip := PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_stylebox_override("panel",Art.keycap())
		row.add_child(chip)
		_line(chip,parts[0],14,Art.INK,true,false)
		var caption := _line(row,parts[1],14,Art.MOSS,true)
		# A wrapped label needs a useful minimum width in HFlow. Measure in the
		# same font, cap it to the action region even for long pipe/guest text.
		var natural := _label_width(caption)
		caption.custom_minimum_size.x = minf(natural,maxf(115.0,size.x*.46-42.0))
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func _layout() -> void:
	if _ticket == null:
		return
	var edge := 12.0 if size.x < 1180.0 else 20.0
	var usable := maxf(0.0,size.x-2.0*edge)
	var photo_safe := _viewfinder_visible or bool(_state.get("photo_clear_center",false))
	var roomy := size.y >= 470.0 and not photo_safe
	var top_width := minf(328.0,usable * (.29 if size.x>=700.0 else .37))
	var photo_half_y := clampf(size.y*.097,47.0,70.0)
	var caption_top := size.y*.5+photo_half_y+12.0
	var caption_bottom := caption_top+31.0
	var caption_half_width := minf(220.0,(size.x-20.0)*.5)
	if _viewfinder_visible:
		top_width = minf(top_width,maxf(112.0,(size.x-370.0)*.5-edge-4.0))
	var ticket_height := _position(_ticket,Vector2(edge,edge),top_width)
	_position(_ocean,Vector2(size.x-edge-top_width,edge),top_width)
	if _activity.visible:
		_position(_activity,Vector2(edge,edge+ticket_height+7.0),top_width)
	var stat_width := clampf(usable*.218,104.0,260.0)
	var slot_width := clampf(usable*.255,126.0,282.0)
	if _belt_ready:
		slot_width = minf(usable-2.*stat_width-16., minf(374.,usable*.39))
	slot_width = minf(slot_width,maxf(64.0,usable-stat_width*2.0-16.0))
	var bottom := size.y-edge
	_position(_tank_card,Vector2(edge,bottom),stat_width,true)
	_position(_money,Vector2(size.x-edge-stat_width,bottom),stat_width,true)
	if _belt_ready:
		# Steer clear of the actual photo frame, not just the centre crosshair.
		_belt.visible = not photo_safe or size.y>=560.
	var gear_height := _position(_gear,Vector2((size.x-slot_width)*.5,bottom),slot_width,true)
	if photo_safe and _gear.position.y < maxf(caption_bottom,size.y*.5+113.0):
		# On very short windows the photo caption and a central tool slot would
		# share the same pixels. The active item temporarily docks above the tank.
		var left_lane := maxf(64.0,(size.x-245.0)*.5-edge)
		var pin_width := minf(slot_width,left_lane)
		var pin_bottom := _tank_card.position.y-7.0
		if _viewfinder_visible and edge+pin_width > size.x*.5-caption_half_width:
			pin_bottom = minf(pin_bottom,caption_top-6.0)
		gear_height = _position(_gear,Vector2(edge,pin_bottom),pin_width,true)
	if _action.visible:
		# Center a single key close to its actual footprint. Long combined or
		# multiple actions can still flow across two rows without clipping.
		var lane_max := minf(680.0,usable*.70) if roomy else maxf(158.0,minf(425.0,(size.x-245.0)*.5-edge))
		# At compact desktop sizes only, the compass's left palm and the
		# coconut's wet grip sit directly above the belt. Route a short
		# instruction into the clear central gap below the session notice.
		# Keep multi-action prompts and photo framing in their established lanes.
		var compact_grip_hint := roomy and _belt_ready and size.x>=900.0 and size.x<=1000.0 and size.y>=580.0 and size.y<=720.0 \
			and _key_source.size()<=1 and _hint.text.count("\n")==0 and _prompt.text.length()+_hint.text.length()<160 \
			and (_hand_active==0 or (_hand_active>0 and _hand_tier==0 and int(_hand_slots[_hand_active-1])==1 \
			and _key_source.size()==1 and _key_source[0].ends_with(" у кромки")))
		if compact_grip_hint:
			lane_max = minf(lane_max,usable-2.*top_width-16.)
		var content_width := 150.0
		if _prompt.visible:
			content_width = maxf(content_width,_label_width(_prompt)+8.0)
		if _hint.visible:
			content_width = maxf(content_width,_label_width(_hint)+10.0)
		var key_width := 0.0
		for row in _keys.get_children():
			var caption: Label = row.get_child(1)
			key_width += _label_width(caption)+38.0
		content_width = maxf(content_width,key_width)
		var action_width := minf(lane_max,ceilf(content_width+20.0))
		var action_bottom := bottom - gear_height - 8.0 if roomy else _money.position.y-7.0
		var lane := (size.x-action_width)*.5 if roomy else size.x-edge-action_width
		if compact_grip_hint:
			action_bottom = floorf(size.y*.285)
		if photo_safe and lane < _gear.position.x+_gear.size.x and lane+action_width > _gear.position.x:
			action_bottom = minf(action_bottom,_gear.position.y-7.0)
		if _viewfinder_visible and lane < size.x*.5+caption_half_width and size.y<475.0:
			action_bottom = minf(action_bottom,caption_top-6.0)
		for row in _keys.get_children():
			var caption: Label = row.get_child(1)
			var new_width := minf(_label_width(caption),maxf(50.0,action_width-61.0))
			if not is_equal_approx(caption.custom_minimum_size.x,new_width):
				caption.custom_minimum_size.x = new_width
		_position(_action,Vector2(lane,action_bottom),action_width,true)

func _label_width(label: Label) -> float:
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var widest := 0.0
	for line in label.text.split("\n",false):
		widest = maxf(widest,font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)
	return ceilf(widest)+2.0

func _position(card: PanelContainer, at: Vector2, width: float, bottom_align := false) -> float:
	card.size.x = maxf(width,card.get_combined_minimum_size().x)
	card.size.y = card.get_combined_minimum_size().y
	card.position = at - Vector2(0,card.size.y if bottom_align else 0.0)
	return card.size.y

func _value(key: String, fallback := "") -> String:
	return str(_state.get(key,fallback))

func _dot_join(a: String, b: String) -> String:
	return "%s · %s" % [a,b] if not a.is_empty() and not b.is_empty() else a+b

func _panel(kind: String, padx: int, pady: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Art.mount(panel,kind,padx,pady)
	panel.minimum_size_changed.connect(_layout.call_deferred)
	add_child(panel)
	return panel

func _stack(parent: Control) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation",2)
	parent.add_child(column)
	return column

func _line(parent: Control, text: String, font_size: int, color: Color, strong := false, wrap := true) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	if strong:
		label.add_theme_font_override("font",_bold)
	parent.add_child(label)
	return label

func _meter(parent: Control, tint: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size.y = 5
	bar.max_value = 1
	bar.step = 0
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background",Art.box(Color("#dbbf97"),Color("#be9b72"),3,0))
	bar.add_theme_stylebox_override("fill",Art.box(tint,Color.TRANSPARENT,3,0))
	parent.add_child(bar)
	return bar
