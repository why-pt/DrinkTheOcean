extends Control
const VERSION := "v0.2.0-preview.12"
const CORE := "DrinkTheOceanLauncherCore.exe"
const CORE_BYTES := 6607872
const CORE_DIGEST := "2363840c7627e8cb41ec17824f9ebc7df7217b0d57ccf2925a9f509a80541d66"
const SAIL = preload("res://assets/port.svg")
const NAVY := Color("#163d45")
const INK := Color("#12383e")
const PAPER := Color("#fff1d2")
const MUTED := Color("#b4ccc3")
const GOLD := Color("#f3c780")
const PALE := Color("#88d4c3")
const DISPLAY_HELP := "Обновлено локально. Автообновление из интернета пока не настроено."
const CFG := "user://launcher.cfg"
var side:=Panel.new()
var mark:=TextureRect.new()
var edition:=Label.new()
var place:=Label.new()
var title1:=Label.new()
var title2:=Label.new()
var story:=Label.new()
var rule:=ColorRect.new()
var play:=Button.new()
var journal:=Button.new()
var verify:=Button.new()
var directory:=Button.new()
var status:=Label.new()
var release:=Label.new()
var channel:=Label.new()
var motion:=Button.new()
var plaque:=Panel.new()
var location:=Label.new()
var caption:=Label.new()
var lead:=ColorRect.new()
var worker:Thread
var pending:=""
var handing_off:=false
var layout_pending:=false
var selected_reduce:=false
var anim_tween:Tween
var view:Node3D
var display_font:FontVariation
var medium_font:FontVariation

func _ready() -> void:
	view=get_node("../../TropicalHarbor")
	display_font=FontVariation.new();display_font.base_font=ThemeDB.fallback_font;display_font.variation_embolden=.65
	medium_font=FontVariation.new();medium_font.base_font=ThemeDB.fallback_font;medium_font.variation_embolden=.25
	side.name="TicketDesk"; _panel(side,NAVY,0); add_child(side)
	side.mouse_filter=Control.MOUSE_FILTER_IGNORE
	mark.texture=SAIL;mark.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;mark.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_add_to(side,mark,"HarborEmblem")
	_text(side,edition,"МОРСКОЙ ВОКЗАЛ",14,PALE,true)
	_text(side,place,"БИЛЕТ НА ОСТРОВ    /    01",12,MUTED)
	_text(side,title1,"Выпей",59,PAPER,true,true);_text(side,title2,"океан",64,GOLD,true,true)
	_text(side,story,"Компас ведёт к цели.\nПредметы на 1–5.",18,PAPER)
	rule.color=Color("#44646a"); _add_to(side,rule,"Rule")
	_button(side,play,"Играть",true);play.name="Play";play.tooltip_text="Запустить проверенную локальную версию"
	_button(side,journal,"Запуск с журналом"); journal.name="RunWithLog";journal.tooltip_text="Запустить игру и записать новый журнал в папку logs"
	_button(side,verify,"Проверить файлы");verify.name="Verify"
	_button(side,directory,"Папка игры");directory.name="GameFolder"
	_text(side,status,"Локальная сборка. Проверка при запуске.",14,MUTED)
	status.name="ActionFeedback";status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_text(side,release,VERSION+"   ·   ЛАУНЧЕР 1.0",13,PAPER,true)
	_text(side,channel,DISPLAY_HELP,12,MUTED);channel.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_button(self,motion,"");motion.name="Motion";motion.toggle_mode=true
	_panel(plaque,Color("#173c44f2"),9); _add_to(self,plaque,"SceneryPlaque")
	lead.color=GOLD; _add_to(plaque,lead,"GoldMark")
	_text(plaque,location,"01   /   БУХТА",11,PALE,true)
	_text(plaque,caption,"Паромный причал",19,PAPER,true)
	play.pressed.connect(func(): _dispatch("play"))
	journal.pressed.connect(func(): _dispatch("log"))
	verify.pressed.connect(func(): _dispatch("verify"))
	directory.pressed.connect(_open_folder)
	motion.pressed.connect(_toggle_motion)
	var cfg:=ConfigFile.new()
	if cfg.load(CFG)==OK:selected_reduce=bool(cfg.get_value("display","reduced_motion",false))
	_apply_motion()
	var buttons:Array[Button]=[play,journal,verify,directory,motion]
	for i in buttons.size():
		var b:=buttons[i]
		var next:=b.get_path_to(buttons[(i+1)%buttons.size()]);var prev:=b.get_path_to(buttons[posmod(i-1,buttons.size())])
		b.focus_next=next;b.focus_previous=prev;b.focus_neighbor_bottom=next;b.focus_neighbor_top=prev
	verify.focus_neighbor_right=verify.get_path_to(directory);directory.focus_neighbor_left=directory.get_path_to(verify)
	get_window().min_size=Vector2i(850,505)
	# Godot can settle its font minimums AFTER the window resize event.
	# Refit on that signal too, rather than retaining stale oversampled label bounds.
	for c:Control in [edition,place,title1,title2,story,play,journal,verify,directory,status,release,channel,motion,location,caption]:
		c.minimum_size_changed.connect(_queue_layout)
	resized.connect(_queue_layout);_layout()
	play.grab_focus()
	set_process(false)

func _panel(p:Panel,col:Color,r:int) -> void:
	var box:=StyleBoxFlat.new();box.bg_color=col;box.set_corner_radius_all(r)
	p.add_theme_stylebox_override("panel",box);p.mouse_filter=Control.MOUSE_FILTER_IGNORE

func _add_to(parent:Control,child:Control,id:String)->void:
	child.name=id;parent.add_child(child);child.mouse_filter=Control.MOUSE_FILTER_IGNORE

func _text(parent:Control,l:Label,t:String,s:int,c:Color,bold:=false,display_:=false)->void:
	parent.add_child(l);l.text=t;l.mouse_filter=Control.MOUSE_FILTER_IGNORE;l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size",s);l.add_theme_color_override("font_color",c)
	if bold:l.add_theme_font_override("font",display_font if display_ else medium_font)

func _boxstyle(bg:Color,edge:Color,rad:int,border:int)->StyleBoxFlat:
	var sty:=StyleBoxFlat.new();sty.bg_color=bg;sty.set_corner_radius_all(rad);sty.set_border_width_all(border);sty.border_color=edge
	sty.content_margin_left=8;sty.content_margin_right=8;sty.content_margin_top=3;sty.content_margin_bottom=3
	return sty

func _button(parent:Control,b:Button,t:String,primary:=false)->void:
	parent.add_child(b);b.text=t;b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND;b.focus_mode=Control.FOCUS_ALL
	b.add_theme_font_override("font",medium_font);b.add_theme_font_size_override("font_size",22 if primary else 15)
	for st:String in ["normal","hover","pressed","disabled"]:
		var bg:Color
		if primary: bg=GOLD if st=="normal" else (Color("#ffdea7") if st=="hover" else Color("#dcaa6b"))
		else: bg=Color("#214c52") if st=="normal" else (Color("#326269") if st=="hover" else Color("#153f46"))
		if st=="disabled":bg=Color("#3c585a")
		b.add_theme_stylebox_override(st,_boxstyle(bg,Color("#55787b") if not primary else bg,8,1))
		var cc:Color=INK if primary else PAPER
		b.add_theme_color_override("font_color" if st=="normal" else "font_"+st+"_color",MUTED if st=="disabled" else cc)
	b.add_theme_color_override("font_focus_color",INK if primary else PAPER)
	var ring:=_boxstyle(Color.TRANSPARENT,Color("#9fe8d2"),9,2);ring.draw_center=false
	ring.expand_margin_left=2;ring.expand_margin_top=2;ring.expand_margin_right=2;ring.expand_margin_bottom=2
	b.add_theme_stylebox_override("focus",ring)

func _rect(c:Control,x:float,y:float,w:float,h:float)->void:
	c.position=Vector2(roundf(x),roundf(y));c.size=Vector2(roundf(w),roundf(h))

func _queue_layout()->void:
	if layout_pending:return
	layout_pending=true
	call_deferred("_layout")

func _layout()->void:
	layout_pending=false
	if side.get_parent()==null:return
	var w:=size.x;var h:=size.y
	if w<10 or h<10:return
	var sw:=clampf(w*.37,364.,510.);var pad:=clampf(sw*.086,27.,43.);var inner:=sw-2.*pad
	_rect(side,0,0,sw,h);_rect(mark,pad-4,24,49,49)
	_rect(edition,pad+53,26,inner-53,21);_rect(place,pad+53,47,inner-52,16)
	var head_y:=maxf(83.,h*.15)
	_rect(title1,pad,head_y,inner,84)
	_rect(title2,pad,head_y+56,inner,90)
	_rect(story,pad+2,head_y+151,inner,58)
	var ay:=maxf(head_y+218,h*.491)
	_rect(rule,pad,ay-12,inner,1)
	_rect(play,pad,ay,inner,53);_rect(journal,pad,ay+62,inner,41)
	var half:=floorf((inner-8)*.55)
	_rect(verify,pad,ay+111,half,38);_rect(directory,pad+half+8,ay+111,inner-half-8,38)
	_rect(status,pad,ay+157,inner,maxf(42.,h-(ay+157)-74.))
	_rect(release,pad,h-64,inner,19);_rect(channel,pad,h-44,inner,31)
	_rect(motion,w-194,22,171,36)
	_rect(plaque,sw+22,h-83,234,61);_rect(lead,0,12,3,37)
	_rect(location,15,7,212,17);_rect(caption,15,23,214,31)
	if is_instance_valid(view):view.frame_left=sw/w; view._compose()

func _apply_motion()->void:
	view.reduced=selected_reduce
	motion.set_pressed_no_signal(selected_reduce)
	motion.text="Анимация: выкл." if selected_reduce else "Анимация: вкл."
	motion.tooltip_text="Остановить или возобновить движение воды, парома и камеры"

func _toggle_motion()->void:
	selected_reduce=not selected_reduce;_apply_motion()
	var cfg:=ConfigFile.new()
	cfg.set_value("display","reduced_motion",selected_reduce);cfg.save(CFG)

func _feedback(msg:String,ok:bool=true)->void:
	status.text=msg
	status.add_theme_color_override("font_color",PALE if ok else Color("#ffc2a3"))
	if selected_reduce:return
	if anim_tween and anim_tween.is_valid():anim_tween.kill()
	status.modulate.a=.6; anim_tween=create_tween();anim_tween.tween_property(status,"modulate:a",1.,.18)

func _root_dir()->String:
	return OS.get_executable_path().get_base_dir()

func _open_folder()->void:
	if OS.get_name()!="Windows" or not OS.has_feature("template"):
		_feedback("Папка игры доступна в Windows-сборке.",false);return
	var err:=OS.shell_open(_root_dir())
	if err!=OK:_feedback("Не удалось открыть папку игры.",false)

# No download, shell command, registry install or game-save access.
func _dispatch(mode:String)->void:
	if handing_off or worker!=null or mode not in ["verify","play","log"]:return
	if OS.get_name()!="Windows" or not OS.has_feature("template"):
		_feedback("Запуск игры доступен в локальной Windows-сборке.",false);return
	pending=mode;worker=Thread.new()
	for b:Button in [play,journal,verify]:b.disabled=true
	_feedback("Проверяю файлы сборки…")
	var err:=worker.start(_call_core.bind(_root_dir(),mode))
	if err!=OK:
		worker=null;_end_action();_feedback("Не удалось начать проверку.",false);return
	set_process(true)

func _core_ready(folder:String)->String:
	var exe:=folder.path_join(CORE)
	if not FileAccess.file_exists(exe):return "Не найден модуль запуска. Распакуйте весь архив в одну папку."
	var f:=FileAccess.open(exe,FileAccess.READ)
	if not f:return "Модуль запуска недоступен для чтения."
	var bytes:=f.get_length();f.close()
	if bytes!=CORE_BYTES or FileAccess.get_sha256(exe)!=CORE_DIGEST:return "Не удалось подтвердить модуль запуска. Распакуйте архив заново."
	return ""

func _call_core(folder:String,mode:String)->Dictionary:
	if mode not in ["verify","play","log"]:return {"ok":false,"message":"Неизвестная команда."}
	var err:=_core_ready(folder)
	if not err.is_empty():return {"ok":false,"message":err}
	for f:String in ["DrinkTheOcean.exe","DrinkTheOcean.pck"]:
		if not FileAccess.file_exists(folder.path_join(f)):
			return {"ok":false,"message":"Нет "+f+". Распакуйте лаунчер рядом с игрой."}
	var output:Array=[]
	var code:=OS.execute(folder.path_join(CORE),PackedStringArray(["--"+mode]),output,true,false)
	if code!=0:
		return {"ok":false,"message":"Проверка или запуск не удались. Распакуйте полную сборку в одну папку."}
	var text:="Файлы проверены. Можно играть."
	if mode=="play":text="Игра запущена."
	elif mode=="log":text="Игра запущена. Новый журнал будет в папке logs."
	return {"ok":true,"message":text}

func _end_action()->void:
	set_process(false)
	for b:Button in [play,journal,verify]:b.disabled=false
	if pending=="play":play.grab_focus()
	elif pending=="log":journal.grab_focus()
	else:verify.grab_focus()
	pending=""

func _process(_delta:float)->void:
	if worker==null or worker.is_alive():return
	var result:Dictionary=worker.wait_to_finish();worker=null
	if bool(result.ok) and pending in ["play","log"]:
		# Child has started. Keep launch buttons disabled until this window
		# exits, so a second click cannot open another copy on the same save.
		handing_off=true;set_process(false);_feedback(str(result.message))
		await get_tree().create_timer(.32).timeout
		get_tree().quit()
		return
	_end_action();_feedback(str(result.message),bool(result.ok))

func _exit_tree()->void:
	if worker!=null and worker.is_started():worker.wait_to_finish()
