extends RefCounted
## Low-cost 2D props: flat paper faces for data, textured/bevelled rims only.
## Drawing is cached by the canvas until panel size changes. No images, fonts,
## SubViewports, input handlers or materials to load from disk.

const INK := Color("#39291d")
const SOFT := Color("#634d37")
const MOSS := Color("#245e55")
const RED := Color("#8c3a2a")
const PAPER := Color("#fbefd6")
const WOOD := Color("#9c6543")
const SAND := Color("#debc83")
const WATER := Color("#3d796f")
const TERRACOTTA := Color("#a85a40")

class EdgeFace extends Node2D:
	var frame: PanelContainer
	var kind := "ticket"
	var base: StyleBoxFlat
	var rim: StyleBoxFlat
	var face: StyleBoxFlat
	func _draw() -> void:
		if not is_instance_valid(frame):
			return
		var sz := frame.size
		if sz.x < 32 or sz.y < 21:
			return
		var active := kind == "gear"
		var plain := kind == "notice" or kind == "classic"
		draw_style_box(base,Rect2(Vector2(1,3),sz))
		draw_style_box(rim,Rect2(Vector2.ZERO,sz))
		var inset := 4.0 if active else 3.0
		draw_style_box(face,Rect2(Vector2(inset,inset),sz-Vector2.ONE*inset*2.0))
		# Worn flecks only on the edge; all text sits on the solid paper face.
		if not plain:
			for i in mini(int(sz.x / 7.0),60):
				var fx := 10.0+fposmod(float(i * 29),sz.x-20.0)
				var fy := 1.5+float(i % 3)*.65
				draw_line(Vector2(fx,fy),Vector2(fx+1.6+float(i % 4)*.7,fy),
					Color(1,.92,.72,.26 if i % 2 == 0 else .13),1.0)
				var by := sz.y-1.6-float(i % 2)*.75
				draw_line(Vector2(fx,by),Vector2(fx+2.4,by),
					Color(.38,.22,.11,.14),1.0)
		if kind == "ticket":
			# Side holes of a stand order ticket, outside the label column.
			var punch := Color("#bd986b")
			for count in mini(9,int((sz.y-16.0)/9.0)):
				var level := 11.0+float(count)*9.0
				draw_circle(Vector2(sz.x-5.0,level),1.1,punch,true,-1.0,true)
		if active:
			# A marker cut into the frame + explicit В РУКАХ label, not color alone.
			var mark := PackedVector2Array([Vector2(sz.x*.5-6,1),Vector2(sz.x*.5+6,1),Vector2(sz.x*.5,8)])
			draw_colored_polygon(mark,Color("#4f3927"))
		if kind == "ocean" and sz.x >= 170.0:
			# Mini printed wave mark sits in the reserved right margin.
			var ox := sz.x-30.0
			for i in 2:
				var oy := 12.0+float(i)*4.0
				draw_polyline(PackedVector2Array([Vector2(ox,oy+1),Vector2(ox+5,oy-1),Vector2(ox+10,oy+1),
					Vector2(ox+15,oy-1),Vector2(ox+20,oy+1)]),WATER,1.3,true)

static func mount(panel: PanelContainer, kind: String, pad_x: int, pad_y: int) -> void:
	var layout := box(Color.TRANSPARENT,Color.TRANSPARENT,0,pad_x)
	layout.content_margin_top = pad_y
	layout.content_margin_bottom = pad_y
	panel.add_theme_stylebox_override("panel",layout)
	var face := EdgeFace.new()
	face.frame = panel
	face.kind = kind
	var active := kind == "gear"
	face.base = box(Color(0.13,0.07,0.04,.28),Color.TRANSPARENT,8,0)
	face.rim = box(WOOD if active else SAND,Color("#6c4731") if active else Color("#9c7750"),8,0)
	face.face = box(PAPER if kind != "hint" else Color("#f8ecd5"),Color.TRANSPARENT,6,0)
	face.show_behind_parent = true
	panel.add_child(face)
	panel.resized.connect(face.queue_redraw)

static func box(body: Color, outline: Color, radius: int, pad: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = body
	style.border_color = outline
	style.set_border_width_all(0 if outline.a == 0 else 1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = pad
	style.content_margin_right = pad
	style.content_margin_top = pad
	style.content_margin_bottom = pad
	return style

static func keycap() -> StyleBoxFlat:
	var key := box(Color("#fff6e3"),WOOD,4,0)
	key.content_margin_left = 5
	key.content_margin_right = 5
	key.content_margin_top = 1
	key.content_margin_bottom = 1
	key.border_width_bottom = 2
	return key

static func quiet_button() -> StyleBoxFlat:
	return box(Color("#eddbba"),WOOD,5,5)
