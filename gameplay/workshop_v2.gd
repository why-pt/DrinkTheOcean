extends PanelContainer
## Standalone presentation study, no dependency on Session or purchases.
## set_state(): {balance_text: String, cards: {id: {gain, price_text, button_state,
## reason?, level?, level_text?, locked_price?, title?, description?, art?, item_id?}}}; state names: available / insufficient / locked / bought / max.
signal purchase_requested(item_id: String, expected_level: int)
signal assign_hand_requested(index:int,item:int)
signal close_requested
signal tab_changed

const CREAM := Color("#fff1cc")
const MUTED := Color("#b6d2d0")
const AQUA := Color("#8ae2d4")
const CORAL := Color("#ffc0a5")
const AMBER := Color("#ffc977")
const NAVY := Color("#172e38")
const ITEMS := {
	"wardrobe_0": ["Классический костюм","ГАРДЕРОБ","","<path d=\"M10 15l8-5 6 6 6-6 8 5-3 9-4-2v16H17V22l-4 2z\" fill=\"#ad755a\" stroke=\"#ffe0a2\" stroke-width=\"2\"/>"],
	"wardrobe_1": ["Форма матроса","ГАРДЕРОБ","","<path d=\"M8 25q3-17 16-17t16 17l-5 7H13z\" fill=\"#ece7c7\" stroke=\"#477782\" stroke-width=\"2\"/><path d=\"M13 29h22v6H13z\" fill=\"#456080\"/>"],
	"wardrobe_2": ["Жилет картографа","ГАРДЕРОБ","","<path d=\"M6 28q6-2 8-7l3-10h14l4 15 7 3q-16 7-36-1z\" fill=\"#bf9258\" stroke=\"#ffe0a2\" stroke-width=\"2\"/><path d=\"m15 22 17-1 2 4-20 1z\" fill=\"#335368\"/>"],
	"bucket": ["Ведро", "ЛИЧНОЕ", "Больше воды за рейс", '<path d="M12 16l5 22h14l5-22" fill="#77bbae" stroke="#dcf4e3" stroke-width="2"/><path d="M16 16a8 8 0 0 1 16 0M11 16h26" fill="none" stroke="#f0ddae" stroke-width="3"/>'],
	"tank": ["Бак", "ОБЩЕЕ", "Больше воды в запасе", '<rect x="12" y="12" width="24" height="27" rx="6" fill="#397f82" stroke="#e1cf9e" stroke-width="2"/><path d="M12 19h24M12 33h24" stroke="#a9d0ce" stroke-width="2"/><path d="M22 18h4v13h-4z" fill="#8ae2d4"/>'],
	"register": ["Касса", "ОБЩЕЕ", "Реже забирать выручку", '<path d="M12 18l3-7h14l6 7 4 5v15H9V23z" fill="#77bbae" stroke="#e1cf9e" stroke-width="2"/><path d="M9 29h30v9H9z" fill="#aa7753"/><path d="M21 33h6m-11-9h2m4 0h2m4 0h2" stroke="#fff1cc" stroke-width="2"/>'],
	"stall": ["Лавка", "РАЗВИТИЕ", "Улучшает торговую точку и открывает рекламу.", '<path d="M10 19h28L34 11H14zM13 21v16m22-16v16m-22-5h22" fill="#48958f" stroke="#f4d7a2" stroke-width="2.7"/><path d="M18 11l-2 8m8-8v8m6-8 2 8" stroke="#f4aa75" stroke-width="2"/>'],
	"advertising": ["Реклама", "РАЗВИТИЕ", "Покупатели приходят чаще.", '<path d="M11 20h8l14-7v21l-14-6h-8z" fill="#77bbae" stroke="#f4d7a2" stroke-width="2.7"/><path d="M17 28l3 9h6m13-18l3-3m-2 10h4m-5 5l3 3" fill="none" stroke="#f4aa75" stroke-width="2"/>'],
	"filter": ["Фильтр", "РАЗВИТИЕ", "Улучшает работу трубопровода.", '<rect x="14" y="12" width="20" height="23" rx="4" fill="#4a8f8e" stroke="#f4d7a2" stroke-width="2.5"/><path d="M19 11V8m10 3V8m-5 28v5m-6-21h12m-12 5h12m-12 5h12" stroke="#aae4d6" stroke-width="2.2"/>'],
	"route": ["Трубопровод", "РАЗВИТИЕ", "Выберите трассу от бака до кассы.", '<path d="M10 34h10v-9h9v-9h9" fill="none" stroke="#f4d7a2" stroke-width="4"/><circle cx="10" cy="34" r="4" fill="#93e1d0"/><circle cx="38" cy="16" r="4" fill="#93e1d0"/>'],
	"laptop_advertising": ["Остров в сети", "КАМПАНИЯ", "Продвигайте остров в игровом интернете.", '<rect x="10" y="12" width="28" height="19" rx="3" fill="#397f82" stroke="#f4d7a2" stroke-width="2.5"/><path d="M7 36h34l-3 3H10zm10-13 5 3 8-7" fill="none" stroke="#8ae2d4" stroke-width="2"/>'],
	"tourism_port": ["Порт", "ТУРИЗМ", "Места для прибывающих.", '<path d="M11 27h27l-5 8H16z" fill="#579f9b" stroke="#f4d7a2" stroke-width="2.5"/><path d="M24 13v13h9z" fill="#ffc977"/><path d="M10 40q4-3 8 0t8 0t8 0t6 0" fill="none" stroke="#8ae2d4" stroke-width="2"/>'],
	"tourism_beach": ["Пляж", "ТУРИЗМ", "Дневные места отдыха.", '<path d="M11 25q3-13 13-13t13 13z" fill="#d88f67" stroke="#f4d7a2" stroke-width="2.5"/><path d="M24 12v23m-8 4h16" fill="none" stroke="#8ae2d4" stroke-width="2.5"/>'],
	"tourism_cabins": ["Домики", "ТУРИЗМ", "Места для ночёвки.", '<path d="M11 23l13-12 13 12" fill="none" stroke="#f4d7a2" stroke-width="3"/><path d="M14 23l10-9 10 9v15H14z" fill="#9d684c" stroke="#f4d7a2" stroke-width="2.5"/><path d="M21 37V27h6v10" fill="#8ae2d4"/>']
,
	"resort_roads": ["Дороги", "КУРОРТ", "Маршруты от порта к местам отдыха.", '<path d="M17 38q3-13 12-29m2 29q-2-12 5-28" fill="none" stroke="#f4d7a2" stroke-width="2.5"/><path d="M24 37q2-12 9-27" fill="none" stroke="#8ae2d4" stroke-width="2" stroke-dasharray="3 4"/>'],
	"resort_power": ["Электросеть", "КУРОРТ", "Электроснабжение острова.", '<path d="M26 8 13 27h10l-2 14 14-21H25z" fill="#ffc977" stroke="#f4d7a2" stroke-width="2"/>'],
	"resort_services": ["Сервисы", "КУРОРТ", "Услуги для гостей острова.", '<path d="M12 24h24v14H12z" fill="#579f9b" stroke="#f4d7a2" stroke-width="2.5"/><path d="m10 24 6-12h16l6 12z" fill="#d88f67" stroke="#f4d7a2" stroke-width="2.5"/><path d="M21 37V28h6v9" fill="#8ae2d4"/>'],
	"scoop_0": ["Без насадки", "ЧЕРПАНИЕ", "Штатная ёмкость без дополнительного снаряжения.", '<path d="M13 20h22l-3 17H16z" fill="#579f9b" stroke="#f4d7a2" stroke-width="2.5"/><path d="M16 20q0-13 8-13t8 13" fill="none" stroke="#f4d7a2" stroke-width="2.5"/>'],
	"scoop_1": ["Мерный ковш", "ЧЕРПАНИЕ", "", '<path d="m22 24 11-13 3 2-10 14" stroke="#f4d7a2" stroke-width="3"/><path d="M10 24h18v6q-3 7-9 7t-9-7z" fill="#579f9b" stroke="#8ae2d4" stroke-width="2"/>'],
	"scoop_2": ["Заборный шланг", "ЧЕРПАНИЕ", "", '<path d="M13 14h10q10 0 10 8v9q0 6-7 6t-7-6v-3" fill="none" stroke="#8ae2d4" stroke-width="4"/><path d="M10 14h7m0 12h4" stroke="#f4d7a2" stroke-width="4"/>'],
	"scoop_3": ["Гидромешок", "ЧЕРПАНИЕ", "", '<path d="M19 11h10v7l6 8v11H13V26l6-8z" fill="#579f9b" stroke="#f4d7a2" stroke-width="2.5"/><path d="M17 29q4-3 8 0t6 0" fill="none" stroke="#8ae2d4" stroke-width="2"/>'],
	"attraction_statue": ["Статуя", "МЕСТА", "", '<path d="M17 33h14l4 4v3H13v-3z" fill="#579f9b" stroke="#f4d7a2" stroke-width="2"/><path d="m23 13 4 5 5 1-3 5v8H19l1-8-4-4z" fill="#d88f67" stroke="#f4d7a2" stroke-width="2"/>'],
	"attraction_tower": ["Башня", "МЕСТА", "", '<path d="M14 39h20l-4-21H18zM12 17l12-8 12 8z" fill="#579f9b" stroke="#f4d7a2" stroke-width="2.5"/><path d="M21 25h6m-6 7h6" stroke="#8ae2d4" stroke-width="2"/>'],
	"attraction_fountain": ["Фонтан", "МЕСТА", "", '<path d="M11 30h26l-4 7H15z" fill="#579f9b" stroke="#f4d7a2" stroke-width="2.5"/><path d="M24 28v-9q0-5-5-5t-5 5m10 0q0-5 5-5t5 5" fill="none" stroke="#8ae2d4" stroke-width="2.5"/>'],
	"resident_ship": ["Паром", "ПЕРЕСЕЛЕНИЕ", "Привозит новых жителей, пока в домиках есть свободные места.", '<path d="M9 29h29l-5 8H15z" fill="#579f9b" stroke="#f4d7a2" stroke-width="2.5"/><path d="M15 28v-8h17v8m-12-8v-6h8v6" fill="none" stroke="#f4d7a2" stroke-width="2.5"/><path d="M10 40q4-3 8 0t8 0t8 0" fill="none" stroke="#8ae2d4" stroke-width="2"/>'],
	"spicy_stall": ["Острый фастфуд", "ПЛЯЖ", "После острой еды гости чаще заходят за водой.", '<path d="M12 28q2-9 12-9t12 9v8H12z" fill="#d88f67" stroke="#f4d7a2" stroke-width="2.5"/><path d="M11 31h26m-16-14q-1-3 2-6m5 7q-1-3 2-6" fill="none" stroke="#ffc977" stroke-width="2.5"/>']
}

const TOOL_ICONS := {
	2: '<path d="M25 12v-2h10v7m-17 1v-5q0-2 2-2h7v7" fill="none" stroke="#f4b665" stroke-width="3"/><path d="M13 18h23l3 5v13q0 3-3 3H13q-3 0-3-3V21z" fill="#439e9d" stroke="#bcead9" stroke-width="2"/><path d="M16 23l14 11m0-11L16 34" stroke="#2d6d73" stroke-width="3"/><path d="M35 23v10" stroke="#f3b568" stroke-width="2"/>',
	3: '<rect x="14" y="13" width="22" height="26" rx="8" fill="#d58c45" stroke="#ffe0a2" stroke-width="2"/><path d="M20 14v-3q0-2 2-2h6q2 0 2 2v3M19 18v18m12-18v18" fill="none" stroke="#385765" stroke-width="3"/><path d="M23 20h4v13h-4z" fill="#76d5d0" stroke="#f3e8b8"/>'
}

var _cards: Dictionary = {}
var _state: Dictionary = {}
var _icons: Dictionary = {}
var _balance := Label.new()
var _grid := GridContainer.new()
var _growth_grid := GridContainer.new()
var _growth_column := VBoxContainer.new()
var _tourism_column := VBoxContainer.new()
var _tourism_grid := GridContainer.new()
var _tourism_summary: Label
var _tourism_limit: Label
var _resort_column := VBoxContainer.new()
var _resort_grid := GridContainer.new()
var _resort_summary: Label
var _resort_hint: Label
var _scoop_column := VBoxContainer.new()
var _scoop_grid := GridContainer.new()
var _hand_rack:=preload("res://gameplay/workshop_hand_rack.gd").new()
var _scoop_summary: Label
var _attraction_column := VBoxContainer.new()
var _attraction_grid := GridContainer.new()
var _attraction_summary: Label
var _attraction_hint: Label
var _weather_line: Label
var _market_tabs: GridContainer
const PlotEstimate = preload("res://gameplay/harbor_plot_estimate.gd")
const TAB_ADS := 3
const TAB_PLOT_ESTIMATE := 7
var _laptop_column := VBoxContainer.new()
var _laptop_navigation := HBoxContainer.new()
var _laptop_ads_link := Button.new()
var _laptop_estimate_link := Button.new()
var _laptop_estimate_column := PlotEstimate.new()
var _laptop_title: Label
var _laptop_caption: Label
var _laptop_status: Label
var _laptop_back := Button.new()
var _scroll := ScrollContainer.new()
var _wardrobe_tab := Button.new()
var _wardrobe_grid := GridContainer.new()
var _gear_tab := Button.new()
var _growth_tab := Button.new()
var _tourism_tab := Button.new()
var _resort_tab := Button.new()
var _scoop_tab := Button.new()
var _attraction_tab := Button.new()
var _selected_tab := 0
var _close_button := Button.new()
var _focus_fit_pending := false

func _ready() -> void:
	custom_minimum_size = Vector2(315, 300)
	_skin(self, "panel", NAVY, Color("#638688"), 17, 15)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 13)
	add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	column.add_child(header)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(text)
	_laptop_caption = _label("СНАРЯЖЕНИЕ НА БЕРЕГУ", 12, AMBER)
	_laptop_title = _label("Мастерская", 30, CREAM)
	_laptop_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_laptop_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(_laptop_caption)
	text.add_child(_laptop_title)
	_close_button.text = "Закрыть · Esc"
	header.add_child(_close_button)
	_button_styles(_close_button)
	_close_button.pressed.connect(func(): close_requested.emit())
	var summary := HBoxContainer.new()
	summary.add_theme_constant_override("separation", 8)
	column.add_child(summary)
	summary.add_child(_label("Кошелёк команды", 15, MUTED))
	_balance.add_theme_font_size_override("font_size", 17)
	_balance.add_theme_color_override("font_color", AMBER)
	summary.add_child(_balance)
	_market_tabs = GridContainer.new()
	_market_tabs.columns = 4
	_market_tabs.add_theme_constant_override("h_separation", 8)
	_market_tabs.add_theme_constant_override("v_separation", 6)
	column.add_child(_market_tabs)
	_gear_tab.text = "Снаряжение"
	_growth_tab.text = "Развитие"
	_tourism_tab.text = "Туристы"
	_tourism_tab.name = &"TourismTab"
	_resort_tab.text = "Курорт"
	_resort_tab.name = &"ResortTab"
	_scoop_tab.text = "Черпание"
	_scoop_tab.name = &"ScoopGearTab"
	_attraction_tab.text = "Места"
	_attraction_tab.name = &"AttractionsTab"
	_wardrobe_tab.text = "Гардероб"
	_wardrobe_tab.name = &"WardrobeTab"
	for tab in [_gear_tab, _growth_tab, _tourism_tab, _resort_tab, _scoop_tab, _attraction_tab, _wardrobe_tab]:
		_button_styles(tab)
		tab.toggle_mode = true
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size.y = 31
		_market_tabs.add_child(tab)
	_gear_tab.pressed.connect(_show_tab.bind(0))
	_growth_tab.pressed.connect(_show_tab.bind(1))
	_tourism_tab.pressed.connect(_show_tab.bind(2))
	_resort_tab.pressed.connect(_show_tab.bind(4))
	_scoop_tab.pressed.connect(_show_tab.bind(5))
	_attraction_tab.pressed.connect(_show_tab.bind(6))
	_wardrobe_tab.pressed.connect(_show_tab.bind(8))
	_build_laptop_navigation(column)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.follow_focus = true
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(content)
	for grid: GridContainer in [_grid, _growth_grid, _tourism_grid, _resort_grid, _scoop_grid, _attraction_grid, _wardrobe_grid]:
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 12)
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(_wardrobe_grid)
	for id:String in ["wardrobe_0","wardrobe_1","wardrobe_2"]:
		_add_card(id,ITEMS[id],_wardrobe_grid)
	content.add_child(_grid)
	content.add_child(_growth_column)
	_growth_column.add_theme_constant_override("separation", 12)
	_growth_column.add_child(_growth_grid)
	content.add_child(_tourism_column)
	_tourism_column.name = &"TourismPanel"
	_tourism_column.add_theme_constant_override("separation", 8)
	_tourism_summary = _label("", 17, AQUA)
	_tourism_summary.name = &"TourismCapacity"
	_tourism_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tourism_column.add_child(_tourism_summary)
	_tourism_limit = _label("", 13, AMBER)
	_tourism_limit.name = &"TourismBottleneck"
	_tourism_limit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tourism_column.add_child(_tourism_limit)
	_tourism_column.add_child(_tourism_grid)
	for id: String in ["bucket", "tank", "register"]:
		_add_card(id, ITEMS[id], _grid)
	for id: String in ["stall", "advertising", "filter"]:
		_add_card(id, ITEMS[id], _growth_grid)
	_add_card("route", ITEMS["route"], _growth_column)
	for id: String in ["tourism_port", "tourism_beach", "tourism_cabins"]:
		_add_card(id, ITEMS[id], _tourism_grid)
	content.add_child(_resort_column)
	_resort_column.name = &"ResortPanel"
	_resort_column.add_theme_constant_override("separation", 8)
	_resort_summary = _label("", 17, AQUA)
	_resort_summary.name = &"ResortCredits"
	_resort_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_resort_column.add_child(_resort_summary)
	_resort_hint = _label("", 13, AMBER)
	_resort_hint.name = &"ResortRequirements"
	_resort_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_resort_column.add_child(_resort_hint)
	_resort_column.add_child(_resort_grid)
	for id: String in ["resort_roads", "resort_power", "resort_services"]:
		_add_card(id, ITEMS[id], _resort_grid)
	content.add_child(_scoop_column)
	_scoop_column.name = &"ScoopGearPanel"
	_scoop_column.add_theme_constant_override("separation", 8)
	_scoop_summary = _label("", 15, AQUA)
	_scoop_summary.name = &"ScoopGearSummary"
	_scoop_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_scoop_column.add_child(_scoop_summary)
	_scoop_column.add_child(_hand_rack)
	_hand_rack.assign_requested.connect(func(index:int,item:int): assign_hand_requested.emit(index,item))
	_scoop_column.add_child(_scoop_grid)
	for id: String in ["scoop_0", "scoop_1", "scoop_2", "scoop_3"]:
		_add_card(id, ITEMS[id], _scoop_grid)
	content.add_child(_attraction_column)
	_attraction_column.name = &"AttractionsPanel"
	_attraction_column.add_theme_constant_override("separation", 8)
	_attraction_summary = _label("", 16, AQUA)
	_attraction_summary.name = &"ResidentsSummary"
	_attraction_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_attraction_column.add_child(_attraction_summary)
	_attraction_hint = _label("", 13, AMBER)
	_attraction_hint.name = &"ResidentsHint"
	_attraction_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_attraction_column.add_child(_attraction_hint)
	_weather_line = _label("", 13, AQUA)
	_weather_line.name = &"ThirstWeather"
	_weather_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_attraction_column.add_child(_weather_line)
	_attraction_column.add_child(_attraction_grid)
	for id: String in ["resident_ship", "spicy_stall", "attraction_statue", "attraction_tower", "attraction_fountain"]:
		_add_card(id, ITEMS[id], _attraction_grid)
	_build_laptop(content)
	content.add_child(_laptop_estimate_column)
	_show_tab(0)
	resized.connect(_resize_cards)
	_resize_cards()
	_refresh()

func _build_laptop_navigation(parent: VBoxContainer) -> void:
	_laptop_navigation.name = &"LaptopNavigation"
	_laptop_navigation.add_theme_constant_override("separation", 7)
	parent.add_child(_laptop_navigation)
	_laptop_ads_link.name = &"LaptopAdsLink"
	_laptop_ads_link.text = "Реклама"
	_laptop_estimate_link.name = &"LaptopPlotEstimateLink"
	_laptop_estimate_link.text = "Смета участка"
	for button in [_laptop_ads_link, _laptop_estimate_link]:
		_button_styles(button)
		button.toggle_mode = true
		button.custom_minimum_size.y = 31
		_laptop_navigation.add_child(button)
	_laptop_ads_link.pressed.connect(_show_tab.bind(TAB_ADS))
	_laptop_estimate_link.pressed.connect(_show_tab.bind(TAB_PLOT_ESTIMATE))

func _build_laptop(content: VBoxContainer) -> void:
	_laptop_column.name = &"LaptopBrowser"
	_laptop_column.add_theme_constant_override("separation", 10)
	content.add_child(_laptop_column)
	var bar := PanelContainer.new()
	_skin(bar, "panel", Color("#10242d"), Color("#50787c"), 8, 8)
	_laptop_column.add_child(bar)
	var address := HBoxContainer.new()
	address.add_theme_constant_override("separation", 8)
	bar.add_child(address)
	address.add_child(_label("●", 13, AQUA))
	var url := _label("island.example / ads", 15, CREAM)
	url.name = &"LaptopAddress"
	url.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	address.add_child(url)
	address.add_child(_label("Игровая сеть", 12, MUTED))
	_laptop_status = _label("", 15, AQUA)
	_laptop_status.name = &"LaptopCampaignStatus"
	_laptop_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_laptop_column.add_child(_laptop_status)
	_add_card("laptop_advertising", ITEMS["laptop_advertising"], _laptop_column)
	_laptop_back.name = &"LaptopBack"
	_laptop_back.text = "Назад в мастерскую"
	_button_styles(_laptop_back)
	_laptop_back.pressed.connect(func():
		open_workshop()
		focus_first_action())
	_laptop_column.add_child(_laptop_back)

func open_laptop() -> void:
	_show_tab(TAB_ADS)

func open_workshop() -> void:
	_show_tab(0)

func focus_first_action() -> void:
	if _selected_tab == TAB_ADS:
		_laptop_estimate_link.grab_focus()
		return
	if _selected_tab == TAB_PLOT_ESTIMATE:
		_laptop_ads_link.grab_focus()
		return
	for id: String in ITEMS:
		var button: Button = _cards[id].button
		if not button.disabled and button.is_visible_in_tree():
			button.grab_focus()
			return
	_close_button.grab_focus()

func reveal_focused_action_after_layout() -> void:
	if _focus_fit_pending or not is_inside_tree() or not is_visible_in_tree():
		return
	_focus_fit_pending = true
	await get_tree().process_frame
	_focus_fit_pending = false
	if not is_inside_tree() or not is_visible_in_tree():
		return
	var current := get_viewport().gui_get_focus_owner()
	if current != null and _scroll.is_ancestor_of(current):
		_scroll.ensure_control_visible(current)

func set_state(snapshot: Dictionary) -> void:
	_state = snapshot.duplicate(true)
	if is_node_ready():
		_refresh()

func set_hand_rack(assigned:Array,owned:Array,tier:int,carrying:bool)->void:
	_hand_rack.present(assigned,owned,tier,carrying)

func is_growth_tab() -> bool:
	return _selected_tab == 1

func is_laptop_tab() -> bool:
	return _selected_tab in [TAB_ADS, TAB_PLOT_ESTIMATE]

func _show_tab(index: int) -> void:
	var changed := index != _selected_tab
	_selected_tab = index
	_gear_tab.set_pressed_no_signal(index == 0)
	_growth_tab.set_pressed_no_signal(index == 1)
	_tourism_tab.set_pressed_no_signal(index == 2)
	_resort_tab.set_pressed_no_signal(index == 4)
	_scoop_tab.set_pressed_no_signal(index == 5)
	_attraction_tab.set_pressed_no_signal(index == 6)
	_wardrobe_tab.set_pressed_no_signal(index==8)
	_wardrobe_grid.visible=index==8
	_grid.visible = index == 0
	_growth_column.visible = index == 1
	_tourism_column.visible = index == 2
	_resort_column.visible = index == 4
	_scoop_column.visible = index == 5
	_attraction_column.visible = index == 6
	_laptop_column.visible = index == TAB_ADS
	_laptop_estimate_column.visible = index == TAB_PLOT_ESTIMATE
	_laptop_navigation.visible = is_laptop_tab()
	_laptop_ads_link.set_pressed_no_signal(index == TAB_ADS)
	_laptop_estimate_link.set_pressed_no_signal(index == TAB_PLOT_ESTIMATE)
	_market_tabs.visible = not is_laptop_tab()
	_laptop_title.text = "Мастерская"
	if index == TAB_ADS:
		_laptop_title.text = "Интернет-реклама"
	elif index == TAB_PLOT_ESTIMATE:
		_laptop_title.text = "Смета участка"
	_laptop_caption.text = "НОУТБУК · ОФИС ОСТРОВА" if is_laptop_tab() else "СНАРЯЖЕНИЕ НА БЕРЕГУ"
	_scroll.scroll_vertical = 0
	if changed:
		tab_changed.emit()

func _resize_cards() -> void:
	_grid.columns = 3 if size.x >= 665 else 1
	_wardrobe_grid.columns = _grid.columns
	_growth_grid.columns = _grid.columns
	_tourism_grid.columns = _grid.columns
	_resort_grid.columns = _grid.columns
	_scoop_grid.columns = 2 if size.x >= 505 else 1
	_attraction_grid.columns = 2 if size.x >= 505 else 1
	_market_tabs.columns = 4 if size.x >= 685 else (3 if size.x >= 390 else 2)

func _add_card(id: String, spec: Array, target: Container) -> void:
	var growth := id.begins_with("tourism_") or id.begins_with("resort_") or id.begins_with("scoop_") or id.begins_with("attraction_") or id in ["resident_ship", "spicy_stall"] or id in ["stall", "advertising", "filter", "route", "laptop_advertising"]
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 197
	panel.name = id.to_pascal_case()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skin(panel, "panel", Color("#23434c"), Color("#50787c"), 11, 9 if growth else 12)
	target.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4 if growth else 6)
	panel.add_child(rows)
	if not growth:
		rows.add_child(_label(spec[1], 12, AMBER if id == "bucket" else AQUA))
	var item := HBoxContainer.new()
	item.add_theme_constant_override("separation", 8)
	rows.add_child(item)
	var icon := _icon(spec[3])
	if growth:
		icon.custom_minimum_size = Vector2(31, 31)
	item.add_child(icon)
	var title := _label(spec[0], 20 if growth else 22, CREAM)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.add_child(title)
	var level_badge := _label("", 12, AMBER)
	rows.add_child(level_badge)
	var gain := _label("—", 18 if growth else 21, AQUA)
	gain.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(gain)
	var description := _label(spec[2], 14, MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(description)
	var locked_price := _label("", 12, MUTED)
	rows.add_child(locked_price)
	var reason := _label("", 13, CORAL)
	reason.custom_minimum_size.y = 0 if growth else 25
	reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(reason)
	var secondary: Button
	var button := Button.new()
	_button_styles(button)
	button.custom_minimum_size.y = 35 if growth else 40
	button.pressed.connect(_clicked.bind(id))
	if id == "route":
		reason.custom_minimum_size.y = 0
		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation", 8)
		rows.add_child(actions)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(button)
		secondary = Button.new()
		_button_styles(secondary)
		secondary.custom_minimum_size.y = 40
		secondary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		secondary.pressed.connect(_clicked.bind(id, true))
		actions.add_child(secondary)
	else:
		rows.add_child(button)
	_cards[id] = {"gain": gain, "reason": reason, "level_badge": level_badge, "locked_price": locked_price,
		"button": button, "secondary": secondary, "level": -1,
		"title": title, "description": description, "icon": icon, "art": 1 if id == "bucket" else 0,
		"item_id": id}
	if id == "bucket":
		_icons[1] = icon.texture

func _refresh() -> void:
	_balance.text = str(_state.get("balance_text", "—"))
	_tourism_summary.text = str(_state.get("tourism_summary", "Вместимость острова: —"))
	_tourism_limit.text = str(_state.get("tourism_limit", ""))
	_resort_summary.text = str(_state.get("resort_summary", "Фонд курорта: —"))
	_resort_hint.text = str(_state.get("resort_hint", ""))
	_scoop_summary.text = str(_state.get("scoop_summary", ""))
	_attraction_summary.text = str(_state.get("attraction_summary", ""))
	_attraction_hint.text = str(_state.get("attraction_hint", ""))
	_weather_line.text = str(_state.get("weather_text", ""))
	_weather_line.visible = not _weather_line.text.is_empty()
	_laptop_status.text = str(_state.get("laptop_status", "Кампания не запущена"))
	var offers: Dictionary = _state.get("cards", {})
	for id: String in _cards:
		var ui: Dictionary = _cards[id]
		var offer: Dictionary = offers.get(id, {})
		var state := str(offer.get("button_state", "locked"))
		var price := str(offer.get("price_text", ""))
		ui.level = int(offer.get("level", -1))
		ui.level_badge.text = str(offer.get("level_text", ""))
		ui.level_badge.visible = not ui.level_badge.text.is_empty()
		ui.locked_price.text = str(offer.get("locked_price", ""))
		ui.locked_price.visible = not ui.locked_price.text.is_empty()
		ui.item_id = str(offer.get("item_id", id))
		ui.title.text = str(offer.get("title", ITEMS[id][0]))
		ui.description.text = str(offer.get("description", ITEMS[id][2]))
		var art := int(offer.get("art", 1))
		if id == "bucket" and art != int(ui.art):
			if TOOL_ICONS.has(art) and not _icons.has(art):
				_icons[art] = _icon_texture(TOOL_ICONS[art])
			ui.icon.texture = _icons.get(art, _icons[1])
			ui.art = art
		ui.gain.text = str(offer.get("gain", "—"))
		ui.reason.text = str(offer.get("reason", ""))
		if id.begins_with("tourism_") or id.begins_with("resort_") or id.begins_with("scoop_") or id.begins_with("attraction_") or id in ["resident_ship", "spicy_stall"] or id in ["stall", "advertising", "filter", "route", "laptop_advertising"]:
			ui.reason.visible = not ui.reason.text.is_empty()
		ui.button.disabled = state != "available"
		match state:
			"available":
				ui.button.text = "Купить  ·  " + price
			"insufficient":
				ui.button.text = "Не хватает жетонов"
			"bought":
				ui.button.text = "Куплено"
			"max":
				ui.button.text = "Максимум"
			_:
				ui.button.text = "Закрыто"
		if offer.has("button_text"):
			ui.button.text = str(offer.button_text)
		if is_instance_valid(ui.secondary):
			var alternative: Dictionary = offer.get("secondary", {})
			ui.secondary.visible = not alternative.is_empty()
			ui.secondary.disabled = alternative.is_empty() or not bool(alternative.get("enabled", true))
			ui.secondary.text = str(alternative.get("button_text", ""))
			ui["secondary_id"] = str(alternative.get("item_id", ""))

func _clicked(id: String, alternative := false) -> void:
	var ui: Dictionary = _cards[id]
	if alternative:
		if is_instance_valid(ui.secondary) and not ui.secondary.disabled:
			purchase_requested.emit(ui.secondary_id, -1)
	elif not ui.button.disabled:
		purchase_requested.emit(ui.item_id, ui.level)

func _label(words: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _icon_texture(art: String) -> ImageTexture:
	var image := Image.new()
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48"><rect x="2" y="2" width="44" height="44" rx="11" fill="#183542"/>' + art + '</svg>', 2.0)
	return ImageTexture.create_from_image(image)

func _icon(art: String) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = _icon_texture(art)
	rect.custom_minimum_size = Vector2(39, 39)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

func _button_styles(button: Button) -> void:
	button.add_theme_color_override("font_color", CREAM)
	button.add_theme_color_override("font_hover_color", CREAM)
	button.add_theme_color_override("font_disabled_color", CORAL)
	_skin(button, "normal", Color("#315f62"), Color("#72a89f"), 8, 8)
	_skin(button, "hover", Color("#3d726e"), AQUA, 8, 8)
	_skin(button, "pressed", Color("#2a5157"), AQUA, 8, 8)
	_skin(button, "focus", Color.TRANSPARENT, AMBER, 8, 8)
	_skin(button, "disabled", Color("#2b3f45"), Color("#53686b"), 8, 8)

func _skin(control: Control, slot: String, bg: Color, edge: Color, roundness: int, padding: int) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = edge
	box.set_corner_radius_all(roundness)
	box.set_border_width_all(1)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_content_margin(side, padding)
	control.add_theme_stylebox_override(slot, box)
