extends VBoxContainer
## Five editable inventory positions, never the permanent compass. The rack
## emits intent and immediately restores the last confirmed assignment.
signal assign_requested(slot_number:int,item_id:int)
const Art=preload("res://gameplay/hand_item_art.gd")
var _summary:=Label.new()
var _grid:=GridContainer.new()
var selectors:Array[OptionButton]=[]
var slots:Array=[]
var owned:Array=[]
var tier:=-1
var locked:=false

func _ready()->void:
	name=&"QuickbarAssignment"
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",4)
	var title:=Label.new();title.text="Раскладка пояса · 1–5"
	title.add_theme_color_override("font_color",Color("#ffe6aa"));title.add_theme_font_size_override("font_size",17);add_child(title)
	_summary.add_theme_font_size_override("font_size",13);_summary.add_theme_color_override("font_color",Color("#c5dad6"))
	_summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;add_child(_summary)
	add_child(_grid);_grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation",7);_grid.add_theme_constant_override("v_separation",5)
	for i in 5:
		var combo:=OptionButton.new();combo.name=StringName("HandSlot"+str(i+1))
		combo.fit_to_longest_item=false;combo.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		combo.custom_minimum_size=Vector2(107,33);combo.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		combo.focus_mode=Control.FOCUS_ALL;combo.tooltip_text="Назначить предмет на "+str(i+1)
		combo.add_theme_font_size_override("font_size",14)
		combo.item_selected.connect(_picked.bind(i));_grid.add_child(combo);selectors.append(combo)
	resized.connect(_fit);_fit();_paint()
func _fit()->void:
	_grid.columns=5 if size.x>=705 else (3 if size.x>=400 else 2)
func present(assigned:Array,items:Array,rank:int,carrying:bool)->void:
	var different:=slots!=assigned or owned!=items or tier!=rank or locked!=carrying
	slots=assigned.duplicate();owned=items.duplicate();tier=rank;locked=carrying;visible=slots.size()==5
	if different and selectors.size()==5:_paint()
func _paint()->void:
	if slots.size()!=5:hide();return
	show()
	_summary.text="Сначала перелей воду в бак, затем меняй раскладку." if locked else "Выбери предмет под нужной цифрой. Занятые ячейки меняются местами. На 0 всегда компас."
	for i in 5:
		var box:=selectors[i]
		var item:=int(slots[i]);box.clear()
		# A held base vessel cannot be discarded. A new unslotted kit must not
		# overwrite it, but a kit already slotted can swap places with it.
		if item!=1:box.add_item("Очистить",0)
		for raw in owned:
			var id:=int(raw)
			if id<=0 or (item==1 and not slots.has(id)):continue
			box.add_item(Art.title(id,tier),id)
		var idx:=box.get_item_index(item)
		if idx>=0:box.select(idx)
		box.text="%d · %s"%[i+1,Art.title(item,tier) if item!=0 else "Пусто"]
		box.disabled=locked
func _picked(menu_index:int,index:int)->void:
	if index<0 or index>=5 or slots.size()!=5:return
	var combo:=selectors[index]
	if menu_index<0 or menu_index>=combo.item_count:return
	var item:=combo.get_item_id(menu_index)
	_paint()
	if not locked and item!=int(slots[index]):assign_requested.emit(index+1,item)
