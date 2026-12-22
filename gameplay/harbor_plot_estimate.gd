extends PanelContainer
## Read-only reference. It has no purchase signal, Session reference, balance
## mutation or selected plot. Actual orders only happen at a plot's own sign.
const Lots = preload("res://economy/isle_build_lots.gd")
const CREAM := Color("#fff3d4")
const MUTED := Color("#b9ceca")
const AQUA := Color("#92e1d1")
const GOLD := Color("#f0c77e")

static func estimate_data() -> Dictionary:
	var clear_cost:=Lots.action_cost(Lots.NONE)
	var rows:Array=[]
	for kind in [Lots.COTTAGE,Lots.CAFE,Lots.RESTAURANT]:
		var build:=Lots.action_cost(kind)
		rows.append({"kind":kind,"name":Lots.BUILDING_NAMES[kind],"build":build,"total":clear_cost+build})
	return {"clear":clear_cost,"rows":rows}

func _ready() -> void:
	name=&"PlotEstimate"
	size_flags_horizontal=SIZE_EXPAND_FILL
	add_theme_stylebox_override("panel",_background(Color("#1b3943"),Color("#567b7c"),11,10))
	var v:=VBoxContainer.new()
	v.add_theme_constant_override("separation",7)
	add_child(v)
	var plan:=estimate_data()
	var intro:=_label("Расчистка: %d жет. · Смета на один участок" % int(plan.clear),16,AQUA,true)
	intro.name=&"PlotEstimateClear"
	v.add_child(intro)
	var sheet:=VBoxContainer.new()
	sheet.add_theme_constant_override("separation",3)
	v.add_child(sheet)
	var heads:=HBoxContainer.new()
	heads.add_theme_constant_override("separation",5)
	sheet.add_child(heads)
	var head:=_label("ПОСТРОЙКА",11,MUTED)
	head.size_flags_horizontal=SIZE_EXPAND_FILL
	heads.add_child(head)
	heads.add_child(_figure("СТРОЙКА",11,MUTED))
	heads.add_child(_figure("ВСЕГО¹",11,GOLD))
	for item:Dictionary in plan.rows:
		var record:=PanelContainer.new()
		record.name="EstimateRow%d" % int(item.kind)
		record.add_theme_stylebox_override("panel",_background(Color("#244651"),Color("#315560"),5,5))
		sheet.add_child(record)
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",5)
		record.add_child(row)
		var title:=_label(String(item.name),16,CREAM,true)
		title.size_flags_horizontal=SIZE_EXPAND_FILL
		row.add_child(title)
		var build:=_figure("%d жет." % int(item.build),15,CREAM)
		build.name=&"Build"
		row.add_child(build)
		var total:=_figure("%d жет." % int(item.total),16,GOLD)
		total.name=&"Total"
		row.add_child(total)
	var total_hint:=_label("¹ Всего с расчисткой. Если участок уже расчищен, платите только за стройку.",13,MUTED,true)
	total_hint.name=&"PlotEstimateTotalHint"
	v.add_child(total_hint)
	var beds:=_label("Домик на участке пока не добавляет койки для заселения.",14,GOLD,true)
	beds.name=&"PlotEstimateBeds"
	v.add_child(beds)
	var access:=_label("Здесь только расчёт. Расчистка и стройка — у таблички участка (E).",14,AQUA,true)
	access.name=&"PlotEstimateAccess"
	v.add_child(access)

static func _background(color:Color, edge:Color, radius:int, pad:int) -> StyleBoxFlat:
	var paint:=StyleBoxFlat.new()
	paint.bg_color=color
	paint.border_color=edge
	paint.set_border_width_all(1)
	paint.set_corner_radius_all(radius)
	paint.content_margin_top=pad
	paint.content_margin_bottom=pad
	paint.content_margin_left=pad
	paint.content_margin_right=pad
	return paint

static func _label(words:String, px:int, tint:Color, wrap:bool=false) -> Label:
	var label:=Label.new()
	label.text=words
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",tint)
	label.mouse_filter=MOUSE_FILTER_IGNORE
	if wrap:
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return label

static func _figure(words:String, px:int, tint:Color) -> Label:
	var label:=_label(words,px,tint)
	label.custom_minimum_size.x=65
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	return label
