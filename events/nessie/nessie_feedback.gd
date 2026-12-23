extends CanvasLayer
## Local, non-interactive accessibility caption. No damage, motion blur or
## screen shake; peripheral droplets briefly confirm a host-adjudicated hit.
var panel:PanelContainer
var label:Label
var wet:Control
var _status_until:=-1.0
var _speech_until:=-1.0
var _wet_until:=-1.0
var _speech:=""
var _status:=""

func _ready()->void:
	layer=7
	# Keep well away from the session banner, crosshair, bottom interaction
	# prompt and hotbar. Absolute text size remains legible at 960 x 640.
	var root_ui:=Control.new()
	add_child(root_ui)
	root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel=PanelContainer.new()
	root_ui.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.offset_left=-245;panel.offset_right=245
	panel.offset_top=179;panel.offset_bottom=241
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var box:=StyleBoxFlat.new()
	box.bg_color=Color("#123845ed")
	box.border_color=Color("#f4d18e")
	box.set_border_width_all(2)
	box.set_corner_radius_all(10)
	box.content_margin_left=12;box.content_margin_right=12
	box.content_margin_top=7;box.content_margin_bottom=7
	panel.add_theme_stylebox_override("panel",box)
	label=Label.new()
	panel.add_child(label)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",19)
	label.add_theme_color_override("font_color",Color("#fff6df"))
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	wet=Control.new()
	root_ui.add_child(wet)
	wet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wet.mouse_filter=Control.MOUSE_FILTER_IGNORE
	wet.draw.connect(_draw_drops)
	reset()

func reset()->void:
	_status_until=-1.;_speech_until=-1.;_wet_until=-1.
	_status="";_speech=""
	visible=false

func say(line:String,age:float,duration:float)->void:
	_speech="Несси: «"+line+"»"
	_speech_until=age+duration

func verdict(result:String,age:float)->void:
	match result:
		"hit":
			_status="Несси вас обрызгала!"
			_wet_until=age+.72
		"dodge":
			_status="Брызги мимо — увернулись!"
		"blocked":
			_status="Брызги не пробились сквозь укрытие."
		_:
			return
	_status_until=age+2.6

func tick(age:float,allow:bool)->void:
	visible=allow and (age<_speech_until or age<_status_until or age<_wet_until)
	if not visible:return
	var lines:=PackedStringArray()
	if age<_speech_until:lines.append(_speech)
	if age<_status_until:lines.append(_status)
	panel.visible=not lines.is_empty()
	label.text="\n".join(lines)
	wet.visible=age<_wet_until
	if wet.visible:
		wet.modulate.a=clampf((_wet_until-age)/.72,0.,1.)
		wet.queue_redraw()

func _draw_drops()->void:
	var size:=wet.size
	var c:=Color("#63cdf2c0")
	var glint:=Color("#dcf9ffe6")
	for point:Vector2 in [Vector2(.095,.32),Vector2(.16,.76),Vector2(.28,.92),Vector2(.86,.34),Vector2(.91,.67),Vector2(.74,.87)]:
		var at:=size*point
		wet.draw_circle(at,10.0,c)
		wet.draw_arc(at-Vector2(1.0,2.0),7.,3.2,4.7,8,glint,2.0,true)

