extends Node2D
## Matte order slip and cash strip share one printable atlas. Redraw only on state change.
const RES := Vector2i(640, 200)
const INK := Color("#233d39")
const PAPER := Color("#eee0b9")
var customer := ""
var volume := ""
var till := ""
var full := false

func apply(order_name: String, order_volume: String, cash: String, cash_full: bool) -> void:
	customer = order_name
	volume = order_volume
	till = cash
	full = cash_full
	queue_redraw()
	(get_parent() as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE

func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, Vector2(RES)), PAPER)
	for i in 12:
		var y := (i * 43 + 8) % 133
		draw_line(Vector2(15, y), Vector2(620, y + 1), Color("#815f3a09"), 1)
	draw_line(Vector2(25, 115), Vector2(612, 115), Color("#a99c77"), 2)
	draw_line(Vector2(25, 122), Vector2(612, 122), Color("#bfb090"), 1)
	draw_string(font, Vector2(34, 45), "БЛАНК ЗАКАЗА", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color("#785139"))
	_line(Vector2(34, 97), customer if not customer.is_empty() else "Ожидаем покупателя", 323, 38, INK)
	_line(Vector2(356, 99), volume if not volume.is_empty() else "—", 248, 50, INK, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_rect(Rect2(0, 147, 640, 53), Color("#d2b88a"))
	draw_rect(Rect2(15, 151, 609, 44), Color("#e8c19a") if full else Color("#e1cca0"))
	draw_rect(Rect2(15, 151, 609, 44), Color("#8f6747"), false, 2)
	var cash_ink := Color("#762b1e") if full else Color("#46382b")
	_line(Vector2(39, 183), "КАССА ПОЛНА" if full else "КАССА", 260, 29, cash_ink)
	_line(Vector2(306, 183), till if not till.is_empty() else "—", 290, 32, cash_ink, HORIZONTAL_ALIGNMENT_RIGHT)

func _line(at: Vector2, value: String, width: float, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := ThemeDB.fallback_font
	var measured := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var fitted := maxi(13, floori(size * minf(1.0, width / maxf(measured, 1.0))))
	draw_string(font, at, value, align, width, fitted, color)
