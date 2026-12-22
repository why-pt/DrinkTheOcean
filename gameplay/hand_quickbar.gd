extends Control
const Item=preload("res://gameplay/hand_item_art.gd")
const Art=preload("res://gameplay/island_hud_surfaces.gd")
const ORDER:=[1,2,3,4,5,0]
var slots:Array=[]
var active:=-1
var tier:=-1
var cells:Array[Panel]=[]
var icons:Array[TextureRect]=[]
var keys:Array[Label]=[]
var stitches:Array[ColorRect]=[]
var accent:Array[ColorRect]=[]
func _ready()->void:
	name=&"QuickAccessBelt"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	custom_minimum_size=Vector2(174,38)
	for i in 6:
		var cell:=Panel.new();cell.name=StringName("Slot"+str(ORDER[i]));cell.mouse_filter=Control.MOUSE_FILTER_IGNORE
		add_child(cell);cells.append(cell)
		var icon:=TextureRect.new();icon.name=&"ItemIcon";icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		cell.add_child(icon);icons.append(icon)
		var label:=Label.new();label.name=&"Key";label.mouse_filter=Control.MOUSE_FILTER_IGNORE;label.text=str(ORDER[i])
		label.add_theme_font_size_override("font_size",12);label.add_theme_color_override("font_color",Color("#fff6d8"))
		cell.add_child(label);keys.append(label)
		var seam:=ColorRect.new();seam.name=&"Empty";seam.mouse_filter=Control.MOUSE_FILTER_IGNORE;seam.color=Color("#b7bab0")
		cell.add_child(seam);stitches.append(seam)
		var stripe:=ColorRect.new();stripe.name=&"Equipped";stripe.mouse_filter=Control.MOUSE_FILTER_IGNORE;stripe.color=Color("#ffcc72")
		cell.add_child(stripe);accent.append(stripe)
	resized.connect(_fit)
	_fit();_paint()
func present(owned:Array,equipped:int,vessel_tier:int)->void:
	if slots==owned and active==equipped and tier==vessel_tier:return
	slots=owned.duplicate();active=equipped;tier=vessel_tier
	if cells.size()==6:_paint()
func _paint()->void:
	for i in 6:
		var hotkey:int=ORDER[i]
		var item:=int(slots[i]) if i<5 and i<slots.size() else 0
		var selected:=hotkey==active
		var empty:=hotkey!=0 and item==0
		cells[i].add_theme_stylebox_override("panel",Art.box(Color("#286766") if selected else (Color("#665142") if hotkey==0 else (Color("#55625d") if empty else Color("#375253"))),Color("#8b724e") if selected or hotkey==0 else Color("#67736b"),5,0))
		icons[i].texture=Item.texture(item,tier,hotkey==0);icons[i].visible=not empty
		stitches[i].visible=empty;accent[i].visible=selected
		cells[i].tooltip_text=str(hotkey)+" · "+Item.title(item,tier,hotkey==0)
func _fit()->void:
	if cells.size()!=6:return
	var w:float=floorf((size.x-21.)/6.)
	var margin:=floorf((size.x-(w*6.+21.))*.5)
	for i in 6:
		var x:=margin+i*(w+3.)+(6.0 if i==5 else 0.)
		cells[i].position=Vector2(x,0);cells[i].size=Vector2(w,size.y)
		keys[i].position=Vector2(3,0)
		var icon_side:=minf(size.y-7.,w-9.)
		icons[i].position=Vector2(w-icon_side-2.,2.);icons[i].size=Vector2(icon_side,icon_side)
		stitches[i].position=Vector2(w*.5-3.,size.y*.58);stitches[i].size=Vector2(7,2)
		accent[i].position=Vector2(3,size.y-5.);accent[i].size=Vector2(w-6,3)
