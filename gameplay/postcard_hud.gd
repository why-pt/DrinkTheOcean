extends Control
## A non-modal viewfinder with a shutter and an accepted-frame receipt.
## Only an authoritative new mask bit fires acknowledgement. Local focus and
## remote progress never pose the player's hands or change their equipment.
const Postcard = preload("res://economy/isle_photo_postcard.gd")
const CREAM := Color("#fff1d2")
const MINT := Color("#a3e6cf")
const AMBER := Color("#ffd299")
const INK := Color("#122e3bee")
const LINE := Color("#829c91")
const FLASH_MS := 115
const RECEIPT_MS := 2400
const TARGET_GAP := 18.0
var _caption: Label
var _toast: Label
var _receipt_subtitle: Label
var _site := -1
var _mask := -1
var _holding := false
var _aligned := false
var _progress := 0.0
var _flash_until := 0
var _toast_until := 0
var _mode := false
var _success := false
var _screen_target := Vector2.INF
var _frame_half := Vector2(102,61)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption = _label(15)
	_toast = _label(15)
	_receipt_subtitle = _label(13)
	_receipt_subtitle.add_theme_color_override("font_color", CREAM)
	resized.connect(_layout)
	_layout()
	hide()

func show_notice(message: String) -> void:
	# Session uses this only to report failure (disk/write or a capped till).
	# Failure should never look like the shutter or the receipt of a new frame.
	_success = false
	_flash_until = 0
	_toast.text = "Кадр не засчитан"
	_toast.add_theme_color_override("font_color", AMBER)
	_receipt_subtitle.text = message
	_toast_until = Time.get_ticks_msec() + 2900
	show()

func present(enabled: bool, site: int, mask: int, focus: Dictionary, holding: bool, progress: int) -> void:
	if not enabled:
		_mask = -1
		_mode = false
		_site = -1
		_flash_until = 0
		_toast_until = 0
		hide()
		return
	var now := Time.get_ticks_msec()
	if _mask >= 0:
		var added := mask & ~_mask
		if added != 0:
			# Neutral world confirmation if someone else shot, or if both
			# aimed at the same spot. Only the local, aligned exposure at
			# the accepted site gets a camera flash.
			var confirmed_here := site >= 0 and site == _site and (added & (1 << site)) != 0
			if confirmed_here and _holding and _aligned:
				_flash_until = now + FLASH_MS
			_receipt(mask, added, now)
	_mask = mask
	_site = site
	_holding = holding
	_aligned = bool(focus.get("aligned", false))
	_screen_target = focus.get("screen_target", Vector2.INF)
	_progress = clampf(float(progress)/Postcard.HOLD_MS, 0.0, 1.0)
	_mode = site >= 0 and not Postcard.has_shot(mask, site)
	var title := ""
	if _mode:
		var action := "Наведи рамку на цель"
		if not bool(focus.get("clear", true)):
			action = "Цель за склоном · смени позицию"
		elif _aligned:
			action = "Экспозиция…" if _holding else "Фокус · удерживай C"
		title = "%s  ·  %s" % [Postcard.LABELS[site], action]
	elif site >= 0:
		title = "Открытка готова · 2/2" if mask == Postcard.ALL_SHOTS else "Кадр в открытке · ищи вторую рамку"
	if _caption.text != title:
		_caption.text = title
	_caption.visible = not title.is_empty()
	_toast.visible = now < _toast_until
	_receipt_subtitle.visible = _toast.visible and not _receipt_subtitle.text.is_empty()
	visible = _caption.visible or _toast.visible or now < _flash_until
	if visible:
		queue_redraw()

func _receipt(mask: int, added: int, now: int) -> void:
	_success = true
	_toast.add_theme_color_override("font_color", MINT)
	_toast.text = "Открытка собрана · +6 жет." if mask == Postcard.ALL_SHOTS else "Кадр принят · %d/%d" % [Postcard.capture_count(mask), Postcard.SITE_COUNT]
	var subject := ""
	for site in Postcard.SITE_COUNT:
		if (added & (1 << site)) != 0:
			subject = Postcard.LABELS[site] if subject.is_empty() else "Обе точки сняты"
	_receipt_subtitle.text = subject
	_toast_until = now + RECEIPT_MS

func _layout() -> void:
	if not is_instance_valid(_caption):
		return
	var width := minf(440.0, size.x-20.0)
	_frame_half = Vector2(clampf(size.x * 0.112, 82.0, 116.0), clampf(size.y * 0.097, 47.0, 70.0))
	_caption.size = Vector2(width, 31)
	_caption.position = Vector2((size.x-width)*0.5, size.y*0.5 + _frame_half.y + 12.0)
	var receipt_width := minf(354.0, size.x-24.0)
	_toast.size = Vector2(receipt_width, 23)
	_toast.position = Vector2((size.x-receipt_width)*0.5, size.y*0.5 - _frame_half.y - 78.0)
	_receipt_subtitle.position = _toast.position + Vector2(0,23)
	_receipt_subtitle.size = Vector2(receipt_width, 20)

func _draw() -> void:
	var now := Time.get_ticks_msec()
	if now < _flash_until:
		var light := clampf(float(_flash_until-now)/float(FLASH_MS),0.0,1.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0,0.96,0.82,0.28*light*light))
	if _caption != null and _caption.visible:
		var panel := Rect2(_caption.position, _caption.size)
		draw_rect(panel, INK)
		draw_line(panel.position, panel.position+Vector2(panel.size.x,0), LINE, 1.0, true)
	if _toast != null and _toast.visible:
		var bounds := Rect2(_toast.position-Vector2(7,3), _toast.size+Vector2(14,26))
		var ink := MINT if _success else AMBER
		draw_rect(bounds, INK)
		draw_rect(Rect2(bounds.position, Vector2(3,bounds.size.y)), ink)
		draw_rect(bounds, Color(ink,0.60), false, 1.0)
		# Two stamps are line art: accepted frames fill, never an imagined preview.
		if _success:
			for i in Postcard.SITE_COUNT:
				var box := Rect2(bounds.end-Vector2(17.0+(Postcard.SITE_COUNT-1-i)*15.0,18.0),Vector2(10,9))
				draw_rect(box, Color(MINT,0.26), false, 1.0)
				if Postcard.has_shot(_mask, i):
					draw_rect(box.grow(-1), MINT)
	if not _mode:
		return
	var center := size*0.5
	var ink := MINT if _aligned else CREAM
	var inset := Vector2.ONE * (5.0*_progress if _holding else 0.0)
	for sx: float in [-1, 1]:
		for sy: float in [-1, 1]:
			var corner := center + (_frame_half-inset)*Vector2(sx,sy)
			for offset: Vector2 in [Vector2(17*sx,0), Vector2(0,17*sy)]:
				draw_line(corner,corner-offset,Color(INK,0.76),4.0,true)
				draw_line(corner,corner-offset,ink,1.8,true)
	if not _aligned and _screen_target.is_finite() and center.distance_to(_screen_target) > TARGET_GAP:
		var direction := (_screen_target-center).normalized()
		var edge := center + direction * (_frame_half.y - 10.0)
		_pointer(edge,direction,AMBER)
	if _holding:
		draw_rect(Rect2(center+Vector2(-58,-_frame_half.y-11),Vector2(116,7)), INK)
		draw_rect(Rect2(center+Vector2(-57,-_frame_half.y-10),Vector2(114*_progress,5)), ink)
		for f: float in [0.25,0.50,0.75]:
			var gap := center+Vector2(-57+114*f,-_frame_half.y-10)
			draw_line(gap,gap+Vector2.DOWN*5.0,INK,1.0,true)

func _pointer(point: Vector2, direction: Vector2, tint: Color) -> void:
	var lateral := direction.orthogonal()
	var tip := point + direction * 7.0
	var left := point - direction * 3.0 + lateral * 5.0
	var right := point - direction * 3.0 - lateral * 5.0
	draw_line(left,tip,INK,3.8,true)
	draw_line(tip,right,INK,3.8,true)
	draw_line(left,tip,tint,1.8,true)
	draw_line(tip,right,tint,1.8,true)

func _label(px: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", CREAM)
	add_child(label)
	return label
