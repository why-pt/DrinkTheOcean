extends RefCounted
## Main-island plot shells only. No NPC, economy, plots or collision side effects.
## +Z faces the street; local origin is at the pad center/base ground point.
enum Kind { COTTAGE = 1, CAFE = 2, RESTAURANT = 3 }
const BODY := [Vector2.ZERO, Vector2(2.84, 2.38), Vector2(4.05, 2.76), Vector2(5.40, 3.64)]
const PLOT := [Vector2.ZERO, Vector2(3.62, 3.75), Vector2(5.12, 4.90), Vector2(6.12, 5.00)]
const WALL := [0.0, 2.28, 2.48, 2.83]
const ROOT_NAMES := ["Empty", "CoastCottage", "CanvasCafe", "TerraceRestaurant"]
const GLYPHS := {
	"К": [17,18,20,24,20,18,17], "А": [14,17,17,31,17,17,17],
	"Ф": [4,14,21,21,21,14,4], "Е": [31,16,16,30,16,16,31],
	"Р": [30,17,17,30,16,16,16], "С": [15,16,16,16,16,16,15],
	"Т": [31,4,4,4,4,4,4], "О": [14,17,17,17,17,17,14],
	"Н": [17,17,17,31,17,17,17], "Д": [6,10,10,10,10,31,17],
	"М": [17,27,21,21,17,17,17], "2": [14,17,1,6,8,16,31],
}
const WARM := Color("#f7e1b5")
const BRASS := Color("#d09952")
const DARK := Color("#3c4038")
const SAND := Color("#c8af85")
const BLUE_GLASS := Color("#355761")
const COCO := Color("#715244")

static func footprint(kind: int) -> Vector2:
	return PLOT[kind] if kind >= 1 and kind < PLOT.size() else Vector2.ZERO

static func body_size(kind: int) -> Vector2:
	return BODY[kind] if kind >= 1 and kind < BODY.size() else Vector2.ZERO

## Approximate local XZ proxies for the authoritative movement integrator.
## Do not use the visual plot envelope as a collision wall. Steps are walkable.
## Caller rotates local offsets by its plot yaw and transforms floor elevations.
static func collision_descriptors(kind: int) -> Array[Dictionary]:
	if kind < 1 or kind >= BODY.size():
		return []
	var size: Vector2 = BODY[kind]
	var result: Array[Dictionary] = [{"center": Vector2.ZERO, "half": size * 0.5, "bottom": 0.0, "top": WALL[kind] + 0.22}]
	if kind == Kind.CAFE:
		for x: float in [-2.26, 2.26]:
			result.append({"center": Vector2(x, 1.83), "half": Vector2(0.055, 0.055), "bottom": 0.0, "top": 2.25})
		result.append({"center": Vector2(-1.60, 2.40), "half": Vector2(0.23, 0.32), "bottom": 0.0, "top": 0.83})
	elif kind == Kind.RESTAURANT:
		for x: float in [-2.35, 2.35]:
			result.append({"center": Vector2(x, 2.03), "half": Vector2(0.15, 0.11), "bottom": 0.0, "top": 0.67})
	return result

static func add_to(parent: Node3D, kind: int, level: int, foundation_depth: float = 0.60) -> Node3D:
	if parent == null or kind < 1 or kind >= BODY.size() or level <= 0:
		return null
	var art := Builder.new()
	var rank := clampi(level, 1, 10)
	art.foundation(BODY[kind], clampf(foundation_depth, 0.18, 2.4), kind)
	match kind:
		Kind.COTTAGE:
			art.cottage(rank)
		Kind.CAFE:
			art.cafe(rank)
		Kind.RESTAURANT:
			art.restaurant(rank)
	var result := MeshInstance3D.new()
	result.name = ROOT_NAMES[kind]
	result.mesh = art.finish()
	result.set_meta(&"plot_kind", kind)
	result.set_meta(&"visual_rank", rank)
	parent.add_child(result)
	return result

class Builder:
	var st := SurfaceTool.new()

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func finish() -> ArrayMesh:
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 0.82
		st.set_material(material)
		st.index()
		return st.commit()

	func triangle(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, color: Color) -> void:
		var vertices: Array = [a,b,c] if (b-a).cross(c-a).dot(normal) < 0.0 else [a,c,b]
		for vertex: Vector3 in vertices:
			st.set_normal(normal)
			st.set_color(color)
			st.add_vertex(vertex)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, color: Color) -> void:
		triangle(a,b,c,normal,color)
		triangle(a,c,d,normal,color)

	func box(center: Vector3, size: Vector3, color: Color, angles := Vector3.ZERO) -> void:
		var h := size * 0.5
		var b := Basis.from_euler(angles)
		var corners: Array[Vector3] = []
		for v: Vector3 in [Vector3(-1,-1,-1),Vector3(1,-1,-1),Vector3(1,1,-1),Vector3(-1,1,-1),
			Vector3(-1,-1,1),Vector3(1,-1,1),Vector3(1,1,1),Vector3(-1,1,1)]:
			corners.append(center + b * (v * h))
		var faces := [[0,1,2,3,Vector3.FORWARD], [4,5,6,7,Vector3.BACK],
			[0,4,7,3,Vector3.LEFT], [1,5,6,2,Vector3.RIGHT],
			[0,1,5,4,Vector3.DOWN], [3,2,6,7,Vector3.UP]]
		for f: Array in faces:
			var n: Vector3 = f[4]
			quad(corners[f[0]],corners[f[1]],corners[f[2]],corners[f[3]],b*n,color.darkened(0.035 if n.y < -0.5 else 0.0))

	func panel(x: float, y: float, z: float, w: float, h: float, color: Color) -> void:
		quad(Vector3(x-w*0.5,y-h*0.5,z),Vector3(x+w*0.5,y-h*0.5,z),
			Vector3(x+w*0.5,y+h*0.5,z),Vector3(x-w*0.5,y+h*0.5,z),Vector3.BACK,color)

	func foundation(size: Vector2, depth: float, kind: int) -> void:
		var stone := Color("#796f60") if kind == Kind.COTTAGE else Color("#9b8c76")
		box(Vector3(0,0.07-depth*0.5,0),Vector3(size.x+0.12,depth+0.14,size.y+0.12),stone)
		box(Vector3(0,0.165,0),Vector3(size.x+0.18,0.09,size.y+0.18),SAND)
		var front := size.y*0.5 + 0.062
		for row in clampi(ceili(depth/0.18),2,8):
			for col in ceili(size.x/0.34):
				var x := -size.x*0.5 + 0.10 + float(col)*0.34 + float(row%2)*0.12
				if x > size.x*0.5-0.09:
					continue
				panel(x,0.03-float(row)*0.17,front+float(col%3)*0.0007,0.20+0.07*absf(sin(float(col)*3.2)),0.13,
					stone.lightened(0.02+0.15*absf(sin(float(row*13+col)*5.19))))

	func gable(w: float, d: float, y: float, rise: float, color: Color, fascia: Color, fill: Color, seams: int) -> void:
		var side := w*0.5
		for sign_z: float in [-1,1]:
			var z := sign_z*d*0.5
			triangle(Vector3(-side,y,z),Vector3(side,y,z),Vector3(0,y+rise,z),Vector3(0,0,sign_z),fill)
		var extra := 0.27
		var lean := rise/side
		var panel_w := (side+extra)*sqrt(1.0+lean*lean)
		for sign_x: float in [-1,1]:
			var angle := -sign_x * atan(lean)
			var cx := (side+extra)*0.5*sign_x
			var cy := y+rise-absf(cx)*lean
			box(Vector3(cx,cy,0),Vector3(panel_w,0.10,d+0.53),color,Vector3(0,0,angle))
			for sign_z: float in [-1,1]:
				box(Vector3(cx,cy-0.012,sign_z*(d*0.5+0.267)),Vector3(panel_w,0.118,0.041),fascia,Vector3(0,0,angle))
			for line in seams:
				var z := lerpf(-d*0.5-0.18,d*0.5+0.18,float(line)/float(maxi(1,seams-1)))
				box(Vector3(cx+0.035*sin(-angle),cy+0.057,z),Vector3(panel_w-0.018,0.026,0.035),color.lightened(0.13),Vector3(0,0,angle))
		box(Vector3(0,y+rise+0.031,0),Vector3(0.122,0.098,d+0.59),fascia)

	func window(x: float,y: float,z: float,w: float,h: float,frame: Color,glass: Color,rail: bool = true) -> void:
		box(Vector3(x,y,z),Vector3(w+0.078,h+0.093,0.035),frame.darkened(0.17))
		panel(x,y,z+0.020,w,h,glass)
		var left := x-w*0.5
		var bottom := y-h*0.5
		var glint := Color("#698486").lerp(glass,0.40)
		quad(Vector3(left+0.04,bottom+h*0.20,z+0.022),Vector3(left+w*0.77,bottom+h*0.95,z+0.022),
			Vector3(left+w*0.92,bottom+h*0.95,z+0.022),Vector3(left+w*0.15,bottom+h*0.20,z+0.022),Vector3.BACK,glint)
		for a: float in [-1,1]:
			box(Vector3(x+a*(w*0.5+0.013),y,z+0.026),Vector3(0.05,h+0.064,0.033),frame)
			box(Vector3(x,y+a*(h*0.5+0.012),z+0.028),Vector3(w+0.074,0.049,0.037),frame)
		if rail:
			box(Vector3(x,y,z+0.026),Vector3(0.029,h,0.034),frame)
			box(Vector3(x,y-h*0.18,z+0.028),Vector3(w,0.032,0.034),frame)
		box(Vector3(x,y-h*0.5-0.044,z+0.035),Vector3(w+0.145,0.040,0.090),frame.lightened(0.08))

	func door(x: float,z: float,w: float,top: float,color: Color,frame: Color,glazed: bool = false) -> void:
		var base := 0.205
		var cy := (top+base)*0.5
		var height := top-base
		box(Vector3(x,cy,z),Vector3(w+0.10,height+0.022,0.06),frame)
		box(Vector3(x,cy,z+0.033),Vector3(w,height-0.055,0.025),color)
		if glazed:
			window(x, top-0.51,z+0.046,w-0.17,0.62,frame,BLUE_GLASS)
		box(Vector3(x,base+height*0.26,z+0.047),Vector3(w-0.19,height*0.27,0.024),color.darkened(0.18))
		box(Vector3(x+w*0.30,cy-0.02,z+0.067),Vector3(0.095,0.035,0.046),BRASS)
		box(Vector3(x,base+0.005,z+0.048),Vector3(w+0.13,0.028,0.157),WARM.darkened(0.17))

	func board(word: String, x: float,y: float,z: float,w: float,h: float,ink: Color,bg: Color,trim: Color) -> void:
		box(Vector3(x,y,z),Vector3(w+0.09,h+0.093,0.058),trim)
		box(Vector3(x,y,z+0.032),Vector3(w,h,0.030),bg)
		var cell := minf(h/9.3,w/float(maxi(1,word.length())*6+2))
		var left := x-cell*(float(word.length()*6-1)-1.0)*0.5
		var pale := lerpf(0.0,0.07,0.4)
		for i in word.length():
			var bits: Array = GLYPHS.get(word.substr(i,1),[])
			for row in bits.size():
				for col in 5:
					if int(bits[row]) & (1 << (4-col)) != 0:
						panel(left+float(i*6+col)*cell,y+float(3-row)*cell,z+0.048,cell,cell,ink.lightened(pale))
		for sign_x: float in [-1,1]:
			box(Vector3(x+sign_x*(w*0.5-0.058),y,z+0.051),Vector3(0.018,0.018,0.011),BRASS)

	func stoop(w: float,z: float,color: Color) -> void:
		box(Vector3(0,0.075,z+0.34),Vector3(w+0.16,0.15,0.42),color.darkened(0.14))
		box(Vector3(0,0.125,z+0.15),Vector3(w,0.19,0.40),color)
		for i in ceili(w/0.16):
			var x := -w*0.5+0.078+float(i)*0.16
			if x < w*0.5:
				box(Vector3(x,0.227,z+0.155),Vector3(0.010,0.008,0.305),color.darkened(0.28))

	func bloom(x: float,y: float,z: float,w: float,base: Color,count: int) -> void:
		box(Vector3(x,y+0.084,z),Vector3(w,0.16,0.25),base)
		box(Vector3(x,y+0.165,z),Vector3(w+0.027,0.035,0.273),base.lightened(0.18))
		box(Vector3(x,y+0.185,z),Vector3(w-0.037,0.012,0.212),COCO.darkened(0.17))
		for i in count:
			var vx := x+lerpf(-w*0.40,w*0.40,float(i)/float(maxi(1,count-1)))
			var vz := z+0.055*cos(float(i)*2.8)
			var h := 0.11+0.055*absf(sin(float(i)*3.1))
			box(Vector3(vx,y+0.188+h*0.5,vz),Vector3(0.025,h,0.025),Color("#476946"))
			box(Vector3(vx,y+0.17+h,vz-0.01),Vector3(0.09,0.047,0.068),Color("#72965a"),Vector3(0,0,0.22*sin(float(i))))
			box(Vector3(vx,y+0.215+h,vz),Vector3(0.083,0.052,0.079),Color("#dda05e") if i%2 else Color("#db736b"),Vector3(0,0.26,0))

	func lamp(x: float,y: float,z: float) -> void:
		box(Vector3(x,y+0.12,z),Vector3(0.08,0.06,0.13),DARK)
		box(Vector3(x,y+0.04,z+0.07),Vector3(0.142,0.038,0.136),DARK)
		box(Vector3(x,y-0.03,z+0.07),Vector3(0.105,0.110,0.106),Color("#fbe1a2"))
		box(Vector3(x,y-0.093,z+0.07),Vector3(0.134,0.028,0.131),DARK)
		for a: float in [-1,1]:
			box(Vector3(x+a*0.055,y-0.023,z+0.117),Vector3(0.012,0.107,0.012),DARK)

	func cottage(rank: int) -> void:
		var teal := Color("#679586").lerp(Color("#4e8d80"),float(rank-1)/9.0)
		var trim := Color("#edd6aa")
		var rust := Color("#a35d42") if rank < 7 else Color("#874c3b")
		var top := 2.28
		var d := 2.38
		var w := 2.84
		var z := d*0.5
		box(Vector3(0,1.235,0),Vector3(w,2.09,d),teal.darkened(0.16))
		for i in 12:
			var y := 0.284+float(i)*0.173
			var tint := teal.lightened(0.032+0.12*absf(sin(float(i)*2.87)))
			for side: float in [-1,1]:
				box(Vector3(0,y,side*z),Vector3(w-0.09,0.153,0.05),tint)
				box(Vector3(side*w*0.5,y,0),Vector3(0.05,0.153,d-0.081),tint.darkened(0.05))
		for x: float in [-1.40,1.40]:
			for sz: float in [-1,1]:
				box(Vector3(x,1.23,sz*z),Vector3(0.112,2.08,0.098),trim)
		gable(w,d,top,0.77,rust,COCO,teal,11)
		door(-0.49,z+0.052,0.74,2.03,Color("#936646"),trim,rank>=5)
		window(0.61,1.46,z+0.052,0.68,0.70,trim,BLUE_GLASS)

		for side: float in [-1,1]:
			box(Vector3(0.61+side*0.49,1.45,z+0.058),Vector3(0.23,0.755,0.048),Color("#617e6b"),Vector3(0,side*0.17,0))
			for slat in 7:
				box(Vector3(0.61+side*0.49,1.17+float(slat)*0.083,z+0.087),Vector3(0.181,0.028,0.017),teal.darkened(0.13))
		stoop(1.44,z+0.013,Color("#ad8760"))
		board("ДОМ",0.41,2.08,z+0.06,0.59,0.19,WARM,Color("#4e6352"),COCO)
		lamp(-1.04,1.92,z+0.055)
		bloom(0.61,0.80,z+0.09,0.72,COCO,4 if rank<4 else 6)
		box(Vector3(0.75,2.89,-0.69),Vector3(0.32,0.99,0.33),Color("#8c7764"))
		box(Vector3(0.75,3.37,-0.69),Vector3(0.40,0.093,0.40),Color("#ad986f"))
		if rank >= 4:
			for ax: float in [-0.95,0.95]:
				box(Vector3(ax,0.36,z+0.21),Vector3(0.095,0.51,0.095),COCO)
				box(Vector3(ax,0.63,z+0.21),Vector3(0.132,0.057,0.132),trim)
		if rank >= 7:
			var eave := 2.30
			box(Vector3(-0.51,eave,z+0.40),Vector3(1.40,0.082,0.68),rust,Vector3(0.15,0,0))
			box(Vector3(-0.51,eave-0.041,z+0.74),Vector3(1.43,0.116,0.046),trim)

	func cafe(rank: int) -> void:
		var ochre := Color("#e9b879").lerp(Color("#dcaa68"),float(rank-1)/9.0)
		var brown := Color("#624b3d")
		var coral := Color("#c66d58")
		var pale := Color("#f2d9a8")
		var z := 1.38
		box(Vector3(0,1.34,0),Vector3(4.05,2.28,2.76),ochre)
		box(Vector3(0,0.435,0),Vector3(4.09,0.40,2.80),Color("#9b795a"))
		for i in 3:
			box(Vector3(0,0.397+float(i)*0.079,z+0.028),Vector3(4.079,0.017,0.012),ochre.darkened(0.27))
		box(Vector3(0,2.50,0),Vector3(4.28,0.23,2.98),brown)
		box(Vector3(0,2.64,-0.14),Vector3(4.44,0.089,3.08),Color("#916248"),Vector3(-0.087,0,0))
		for i in 11:
			var x := -2.13+float(i)*0.42
			box(Vector3(x,2.692,-0.14),Vector3(0.030,0.032,3.08),ochre.darkened(0.32),Vector3(-0.087,0,0))
		window(-0.59,1.37,z+0.021,1.88,0.86,brown,Color("#3c5351"),false)
		for x: float in [-1.16,-0.57,0.02]:
			box(Vector3(x,1.37,z+0.048),Vector3(0.039,0.88,0.034),pale.darkened(0.42))
		box(Vector3(-0.59,0.912,z+0.18),Vector3(2.07,0.061,0.39),Color("#ac7953"))
		box(Vector3(-0.59,0.84,z+0.114),Vector3(2.03,0.106,0.145),brown)
		door(1.34,z+0.034,0.81,2.17,Color("#647e72"),brown,true)
		stoop(3.88,z+0.117,Color("#ad8259"))
		for x: float in [-2.26,2.26]:
			box(Vector3(x,1.08,1.83),Vector3(0.10,2.16,0.10),brown)
			box(Vector3(x,0.19,1.83),Vector3(0.161,0.30,0.161),Color("#ac9675"))
		var cloth := Color("#b85c50") if rank < 7 else Color("#39796e")
		for i in 13:
			var x := -2.245 + float(i)*0.375
			var col := cloth if i%2 == 0 else pale
			box(Vector3(x,2.26,z+0.504),Vector3(0.374,0.045,1.05),col,Vector3(0.207,0,0))
			box(Vector3(x,2.086,z+1.021),Vector3(0.374,0.128,0.031),col)
			triangle(Vector3(x-0.177,2.03,z+1.037),Vector3(x+0.177,2.03,z+1.037),Vector3(x,1.986,z+1.037),Vector3.BACK,col)
		board("КАФЕ",-0.46,2.60,z+0.169,1.58,0.325,WARM,coral,brown)
		lamp(1.90,1.82,z+0.058)
		var x := -1.60
		box(Vector3(x,0.40,2.40),Vector3(0.44,0.067,0.49),brown,Vector3(0,0,0))
		for side: float in [-1,1]:
			box(Vector3(x+side*0.18,0.37,2.40),Vector3(0.062,0.735,0.054),brown,Vector3(side*0.15,0,0))
		box(Vector3(x,0.58,2.40),Vector3(0.429,0.461,0.050),Color("#384e47"),Vector3(-0.19,0,0))
		for i in 4:
			box(Vector3(x-0.025,0.69-float(i)*0.066,2.436-float(i)*0.012),Vector3(0.27-0.015*float(i),0.015,0.015),pale,Vector3(-0.19,0,0))
		if rank >= 4:
			bloom(1.87,0.12,z+0.78,0.42,coral,3)
		if rank >= 7:
			for i in 4:
				var x1 := -1.34+float(i)*0.40
				box(Vector3(x1,0.977,z+0.09),Vector3(0.109,0.068,0.091),pale if i%2 == 0 else coral)

	func restaurant(rank: int) -> void:
		var limestone := Color("#e2cb9e")
		var green := Color("#476658").lerp(Color("#36594e"),float(rank-1)/9.0)
		var olive := Color("#5e7160")
		var walnut := Color("#6b4d39")
		var slate := Color("#4d6870") if rank < 7 else Color("#385b65")
		var d := 3.64
		var z := d*0.5
		var w := 5.40
		box(Vector3(0,1.50,0),Vector3(w,2.64,d),limestone)
		box(Vector3(0,0.51,0),Vector3(w+0.05,0.55,d+0.05),green)
		box(Vector3(0,0.81,0),Vector3(w+0.104,0.071,d+0.104),olive)
		box(Vector3(0,2.70,0),Vector3(w+0.11,0.11,d+0.105),WARM.darkened(0.15))
		for side: float in [-1,1]:
			for t in 4:
				var x := side*(0.78+float(t)*0.55)
				box(Vector3(x,0.53,z+0.039),Vector3(0.456,0.355,0.025),green.lightened(0.10))
				box(Vector3(x,0.54,z+0.051),Vector3(0.389,0.256,0.021),green.darkened(0.062))
			box(Vector3(side*2.65,1.77,z+0.031),Vector3(0.171,1.92,0.038),WARM.darkened(0.13))
			for q in 7:
				var y := 0.96 + float(q)*0.21
				box(Vector3(side*2.54,y,z+0.020),Vector3(0.26+0.10*float(q%2),0.14,0.032),limestone.darkened(0.068+0.044*float(q%3)))
		for x: float in [-1.33,1.33,-2.16,2.16]:
			window(x,1.68,z+0.044,0.66 if absf(x)>2.0 else 0.72,1.20,walnut,Color("#53716f"))
		door(0,z+0.040,1.04,2.30,green,walnut,true)
		stoop(1.74,z+0.09,limestone)
		gable(w,d,2.83,0.86,slate,WARM.darkened(0.24),limestone,16)
		# An almost flat entrance hood, precisely clear of signs and visitor heads.
		box(Vector3(0,2.395,z+0.40),Vector3(1.53,0.095,0.73),slate,Vector3(0.12,0,0))
		box(Vector3(0,2.36,z+0.777),Vector3(1.55,0.112,0.060),walnut)
		board("РЕСТОРАН",0,2.75,z+0.052,2.16,0.40,WARM,green,walnut)
		for x: float in [-0.75,0.75]:
			lamp(x,2.06,z+0.077)
		for x: float in [-2.35,2.35]:
			bloom(x,0.16,2.03,0.32,Color("#a66c51"),3 if rank<4 else 5)
		for x: float in [-2.724,2.724]:
			for yy in 5:
				for zz in 6:
					if (yy*13+zz*7)%4 == 0:
						box(Vector3(x,1.05+float(yy)*0.29,-1.30+float(zz)*0.48),Vector3(0.028,0.14,0.36),limestone.darkened(0.055+0.032*float(zz%3)))
		if rank >= 4:
			for x: float in [-1.45,1.45]:
				bloom(x,0.843,z+0.075,0.63,walnut,5)
		if rank >= 7:
			box(Vector3(0.04,3.76,-0.24),Vector3(0.74,0.25,0.83),slate)
			box(Vector3(0.04,3.91,-0.24),Vector3(0.86,0.078,0.98),WARM.darkened(0.34))
			for i in 4:
				box(Vector3(0.04,3.70+float(i)*0.047,0.193),Vector3(0.62,0.024,0.015),green.darkened(0.23))
