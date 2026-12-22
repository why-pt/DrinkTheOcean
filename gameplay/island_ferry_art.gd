extends Node3D
## Passenger ferry meshes only. +X is the quay-facing side, -Z is the bow.
## The host owns voyages; the shore owns rigid-body pose and passenger timeline.
const Map = preload("res://gameplay/open_map.gd")
const Ferry = preload("res://economy/isle_resident_ferry.gd")
const Joinery = preload("res://gameplay/harbor_joinery.gd")
const BoardwalkInk = preload("res://gameplay/boardwalk_print/printed_sign.gd")

const DECK := 0.397
const MOOR_GATE := Vector2(3.35, -6.05)
const GATE_HALF := 0.46
const ROOF_HEIGHT := [1.76, 1.84, 1.91]
const STERN := 0.83
# Scaled around usable cabin dimensions and stated deck capacities, not node scale.
const HALF_BEAM := [0.74, 0.78, 0.83, 0.91, 0.95, 1.00, 1.04, 1.10, 1.15, 1.22, 1.28]
const BOW := [1.50, 1.66, 1.91, 2.19, 2.39, 2.66, 3.04, 3.18, 3.36, 3.63, 3.93]
const TONES := ["#418789","#3c8d8a","#4a8e8d","#37777f","#3e7d89","#2b7882",
	"#346d7e","#356f82","#397486","#336379","#265d75"]
const CALLSIGNS := ["ЧАЙКА", "ВЕТЕРОК", "БУХТА", "ПРИЧАЛ", "ПРИЛИВ", "БРИЗ",
	"ЯНТАРЬ", "ОСТРОВ", "ГОРИЗОНТ", "ЛАЗУРЬ", "ОКЕАН"]

var _rank := -1
var _art: Node3D
var _batch: Dictionary = {}
var _materials: Dictionary = {}

func set_rank(value: int) -> void:
	var rank := clampi(value, 0, 10)
	if _rank == rank:
		return
	_rank = rank
	if is_instance_valid(_art):
		remove_child(_art)
		_art.queue_free()
	_art = Node3D.new()
	_art.name = "FerryRank%02d" % rank
	add_child(_art)
	_build()

func rank() -> int:
	return maxi(_rank, 0)

func beam_half() -> float:
	return HALF_BEAM[rank()]

func boarding_local() -> Vector3:
	return Vector3(beam_half(), DECK, 0.0)

func berth_center() -> Vector2:
	return MOOR_GATE - Vector2(beam_half(), 0.0)

## Same harbor, deeper water. Offset is determined by the local shoreline
## slope, never by rank, clients' world position, or render frame speed.
func berth_for_water(surface_y: float) -> Vector2:
	var below_slack := maxf(0.0, Map.TIDE_FULL - surface_y - 0.09)
	return berth_center() - Vector2(0.0, below_slack / Map.SHORE_SLOPE)

func passenger_local(slot: int) -> Vector3:
	var r := rank()
	var count: int = Ferry.SEAT_COUNTS[r]
	var i := clampi(slot, 0, count - 1)
	if r <= 2:
		var positions := [Vector2(-0.33, -0.06), Vector2(-0.08, -0.49), Vector2(0.37, -0.65)]
		var p: Vector2 = positions[i]
		return Vector3(p.x, DECK, p.y)
	var columns := 2 if r < 6 else (3 if r < 9 else 4)
	var rows := ceili(float(count) / columns)
	var row := i / columns
	var col := i % columns
	var pos_z := 0.47 if row == 0 else lerpf(-0.56, -float(BOW[r]) + 1.17,
		float(row - 1) / maxf(1.0, rows - 2.0))
	var reach := 0.31 if columns == 2 else (0.65 if columns == 3 else 0.83)
	return Vector3(lerpf(-reach,reach,float(col) / float(columns - 1)), DECK, pos_z)

func _ink() -> void:
	var side := 1.0
	var sign := BoardwalkInk.new()
	sign.name = "VesselName"
	sign.text = CALLSIGNS[_rank]
	sign.font_size = 34
	sign.pixel_size = 0.00155
	sign.modulate = Color("#ffefc9")
	sign.painted_face_size = Vector2(0.44, 0.084)
	sign.painted_face_color = Color("#274e58")
	sign.rotation.y = side * PI * 0.5
	sign.position = Vector3(side * (beam_half() * 0.961 + 0.008), 0.300, -0.68)
	_art.add_child(sign)

func _build() -> void:
	_batch.clear()
	var h := beam_half()
	var b: float = BOW[_rank]
	var paint := Color(TONES[_rank])
	_mat("hull", paint, 0.61, 0.05)
	_mat("keel", Color("#453f42").lerp(paint, 0.16), 0.75)
	_mat("bottom", Color("#a85644"), 0.78)
	_mat("trim", Color("#f0d7a2"), 0.56)
	_mat("deck", Color("#ae875e"), 0.93)
	_mat("deck_dark", Color("#77563d"), 0.90)
	_mat("steel", Color("#4c6069"), 0.44, 0.32)
	_mat("glazing", Color("#284b5d"), 0.32, 0.27)
	_mat("glass_sky", Color("#79a9b0"), 0.50)
	_mat("canvas", paint.lightened(0.29), 0.86)
	_mat("linen", Color("#e8cca3"), 0.88)
	_mat("red", Color("#df765a"), 0.66)
	_mat("green", Color("#85b49c"), 0.64)
	_mat("brass", Color("#c3975c"), 0.53, 0.42)
	_hull(h, b)
	_fittings(h, b)
	if _rank < 3:
		_open_launch(h, b)
	else:
		_wheelhouse(h, b)
		if _rank <= 5:
			_canopy(h, -b + 0.95, 0.46, ROOF_HEIGHT[0])
		else:
			_canopy(h, -b + 1.20, 0.55, ROOF_HEIGHT[1] if _rank < 9 else ROOF_HEIGHT[2])
		_mast(h,b)
		_side_bench(h,b)
	_ink()
	var mesh := ArrayMesh.new()
	for tool: SurfaceTool in _batch.values():
		tool.index()
		tool.commit(mesh)
	var draw := MeshInstance3D.new()
	draw.name = "FerryBatchedMesh"
	draw.mesh = mesh
	_art.add_child(draw)
	_batch.clear()

func _rim(h: float, b: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(0,-b), Vector2(h*0.52,-b*0.92), Vector2(h*0.82,-b*0.78),
		Vector2(h*0.98,-b*0.53), Vector2(h,-b*0.24), Vector2(h,0.44),
		Vector2(h*0.90,0.72), Vector2(h*0.66,STERN), Vector2(-h*0.66,STERN),
		Vector2(-h*0.90,0.72), Vector2(-h,0.44), Vector2(-h,-b*0.24),
		Vector2(-h*0.98,-b*0.53), Vector2(-h*0.82,-b*0.78), Vector2(-h*0.52,-b*0.92)])

func _section(p: Vector2, height: float, width: float, b: float) -> Vector3:
	var bow_kick := 1.0 - smoothstep(-b, -b*0.59, p.y)
	# Kick lifts the low keel under the stem; the whole deck stays exactly flat.
	return Vector3(p.x * width, height + bow_kick * clampf((DECK-height)*0.43, 0.0, 0.17), p.y * lerpf(0.68, 1.0, width))

func _hull(h: float, b: float) -> void:
	var rim := _rim(h,b)
	var ys := [-0.13,-0.046,0.033,0.072,0.296,0.33,DECK]
	var widths := [0.55,0.77,0.89,0.91,0.959,0.973,1.0]
	var names := ["keel","bottom","keel","hull","trim","hull"]
	for j in rim.size():
		var a := rim[j]
		var next := rim[(j+1)%rim.size()]
		var e := next-a
		for i in names.size():
			_quad(names[i], _section(a,ys[i],widths[i],b), _section(next,ys[i],widths[i],b),
				_section(next,ys[i+1],widths[i+1],b), _section(a,ys[i+1],widths[i+1],b),
				Vector3(e.y, 0.0, -e.x).normalized())
		_triangle("deck",Vector3(0,DECK,-b*0.25),Vector3(a.x,DECK,a.y),Vector3(next.x,DECK,next.y),Vector3.UP)
		_triangle("keel",Vector3(0,-0.13,-b*0.25),_section(a,ys[0],widths[0],b),_section(next,ys[0],widths[0],b),Vector3.DOWN)
	# Continuous long dark plank joints lie on the deck; never substitute for the actual deck.
	for col in range(-4,5):
		var x := float(col)*h*0.178
		var front := -b*(0.89-0.18*absf(float(col)/4.0))
		_box("deck_dark",Vector3(x,DECK+0.001,(front+0.72)*0.5),Vector3(0.006,0.002,0.72-front))
	# Rounded rubbing strake at upper sheer joins each segment without duplicate skin.
	for j in rim.size():
		var a := rim[j] * 0.991
		var c := rim[(j+1)%rim.size()] * 0.991
		_rod("steel",Vector3(a.x,DECK-0.031,a.y),Vector3(c.x,DECK-0.031,c.y),0.027,0.027)

func _fittings(h: float, b: float) -> void:
	var rail_y := DECK + (0.33 if _rank < 3 else 0.49)
	for side: float in [-1,1]:
		var threshold := h*side*0.965
		var posts: Array[float] = [-b*0.77, -b*0.52, -GATE_HALF, GATE_HALF, 0.68]
		for z in posts:
			var taper := 0.79 if z < -b*0.68 else (0.91 if z > 0.60 else 1.0)
			var x := threshold*taper
			_rod("steel",Vector3(x,DECK+0.012,z),Vector3(x,rail_y,z),0.022)
			_box("brass",Vector3(x,rail_y+0.003,z),Vector3(0.056,0.032,0.056),0.008)
		for j in posts.size()-1:
			if side > 0 and j == 2:
				continue # The whole 0.92m starboard opening is free to board.
			var a := posts[j]
			var c := posts[j+1]
			var x0 := threshold * (0.79 if a < -b*0.68 else 1.0)
			var x1 := threshold * (0.91 if c > 0.60 else 1.0)
			_rod("steel",Vector3(x0,rail_y,a),Vector3(x1,rail_y,c),0.019)
			if _rank >= 3:
				_rod("steel",Vector3(x0,rail_y-0.20,a),Vector3(x1,rail_y-0.20,c),0.011)
		for z in [-b*0.52, -0.66]:
			_cylinder("steel",Vector3(h*side*0.985,0.26,z),0.045,0.058,0.18,Vector3.UP)
		var nav := "green" if side > 0 else "red"
		_box("steel",Vector3(h*side*0.78,rail_y,-b*0.78),Vector3(0.095,0.055,0.072),0.012)
		_box(nav,Vector3(h*side*0.795,rail_y+0.036,-b*0.78),Vector3(0.057,0.046,0.049),0.012)
	# A nearly flush entry sill is the only geometry in the opening. The shore's gangway
	# meets BOARDING_LOCAL (not an overlaid temporary rail or a closed gate).
	_box("brass",Vector3(h-0.034,DECK-0.008,0),Vector3(0.074,0.016,0.88),0.002)
	for x in [-h*0.69,h*0.69]:
		_cylinder("steel",Vector3(x,DECK+0.047,0.692),0.037,0.052,0.09,Vector3.UP)
		_box("steel",Vector3(x,DECK+0.093,0.692),Vector3(0.13,0.037,0.079),0.008)
	# Stern flag on a slender rigid pole, away from the gangway and walkway.
	var pole := Vector3(-h*0.73, DECK, 0.685)
	_rod("steel",pole,pole+Vector3.UP*(0.72 if _rank<6 else 0.96),0.015)
	var flag_top := pole + Vector3.UP*(0.71 if _rank<6 else 0.95)
	_quad("red",flag_top,flag_top+Vector3(0.31,-0.035,0.069),flag_top+Vector3(0.29,-0.155,0.074),
		flag_top+Vector3(0,-0.177,0),Vector3.FORWARD,true)
	# A spare ring fixed to the far-rail exterior.
	_ring(Vector3(-h*0.98,rail_y-0.13,-0.37),0.14,0.033)

func _open_launch(h: float, b: float) -> void:
	# Two short benches on the opposite side, with a clear walk from the gangway.
	for z in [0.40, -0.91]:
		_box("deck_dark",Vector3(-h*0.64,DECK+0.112,z),Vector3(0.12,0.24,0.28))
		_box("linen",Vector3(-h*0.59,DECK+0.243,z),Vector3(h*0.51,0.053,0.27),0.012)
		_box("canvas",Vector3(-h*0.855,DECK+0.35,z),Vector3(0.057,0.25,0.28),0.009)
	var drive := Vector3(0,DECK+0.19,-b*0.79)
	_box("hull",drive,Vector3(0.30+0.03*_rank,0.35,0.27),0.023)
	_box("glazing",drive+Vector3(0,0.197,0.018),Vector3(0.29,0.041,0.20),0.01)
	_cylinder("brass",drive+Vector3(0,0.13,0.166),0.092,0.093,0.018,Vector3.FORWARD)
	if _rank == 2:
		_box("glass_sky",drive+Vector3(0,0.32,-0.081),Vector3(0.41,0.205,0.023),0.012)
		_rod("steel",Vector3(-0.211,DECK+0.36,-b*0.79-0.09),Vector3(-0.211,DECK+0.63,-b*0.79-0.09),0.018)
		_rod("steel",Vector3(0.211,DECK+0.36,-b*0.79-0.09),Vector3(0.211,DECK+0.63,-b*0.79-0.09),0.018)

func _wheelhouse(h: float, b: float) -> void:
	# Wheelhouse forward of the boarding/passenger deck. Angled cheeks keep the
	# silhouette nautical without replacing the windows with an opaque cube.
	var long := _rank >= 6
	var front := -b*0.90
	var rear := -b + (0.91 if long else 0.74)
	var w := h * (0.58 if long else 0.49)
	var high := 1.48 if _rank < 6 else (1.69 if _rank < 9 else 1.96)
	var belt := high - 0.48
	var body_pts: Array[Vector2] = [Vector2(-w*0.68,front),Vector2(w*0.68,front),
		Vector2(w,rear-0.13),Vector2(w*0.93,rear),Vector2(-w*0.93,rear),Vector2(-w,rear-0.13)]
	var mid := (front+rear)*0.5
	for i in body_pts.size():
		var a := body_pts[i]
		var z := body_pts[(i+1)%body_pts.size()]
		var axis := z-a
		var n := Vector3(axis.y,0,-axis.x).normalized()
		var toward := Vector3((a.x+z.x)*0.5,0,(a.y+z.y)*0.5-mid)
		if n.dot(toward) < 0:
			n = -n
		_quad("hull",Vector3(a.x,DECK,a.y),Vector3(z.x,DECK,z.y),Vector3(z.x,belt,z.y),Vector3(a.x,belt,a.y),n)
		_quad("trim",Vector3(a.x,belt,a.y),Vector3(z.x,belt,z.y),Vector3(z.x,high,z.y),Vector3(a.x,high,a.y),n)
		var bins := 3 if i == 0 and long else (2 if i == 0 else 1)
		for k in bins:
			var lo := a.lerp(z,float(k)/bins+0.054)
			var hi := a.lerp(z,float(k+1)/bins-0.054)
			_quad("glazing",Vector3(lo.x,belt+0.05,lo.y)+n*0.004,Vector3(hi.x,belt+0.05,hi.y)+n*0.004,
				Vector3(hi.x,high-0.055,hi.y)+n*0.004,Vector3(lo.x,high-0.055,lo.y)+n*0.004,n)
			var glint := lo.lerp(hi,0.52)
			_quad("glass_sky",Vector3(lo.x,high-0.117,lo.y)+n*0.006,Vector3(glint.x,high-0.080,glint.y)+n*0.006,
				Vector3(glint.x,high-0.074,glint.y)+n*0.006,Vector3(lo.x,high-0.094,lo.y)+n*0.006,n)
		_triangle("trim",Vector3(0,high,mid),Vector3(a.x,high,a.y),Vector3(z.x,high,z.y),Vector3.UP)
	_box("canvas",Vector3(0,high+0.017,mid),Vector3(w*2.08,0.062,rear-front+0.075),0.052)
	if _rank >= 9:
		_box("steel",Vector3(0,high+0.061,mid-0.08),Vector3(w*1.14,0.067,0.26),0.03)
		_cylinder("brass",Vector3(-0.30,high+0.111,mid+0.08),0.055,0.073,0.104,Vector3.UP)

func _canopy(h: float, back: float, front: float, height: float) -> void:
	var w := h*0.88
	for side: float in [-1,1]:
		for z: float in [back+0.08,front-0.04]:
			_rod("steel",Vector3(side*w,DECK,z),Vector3(side*w,height,z),0.025)
	var segments := 8 if _rank >= 6 else 6
	for i in segments:
		var xa := lerpf(-w,w,float(i)/segments)
		var xb := lerpf(-w,w,float(i+1)/segments)
		var a := height + 0.135*(1.0-pow(xa/w,2))
		var b := height + 0.135*(1.0-pow(xb/w,2))
		var material := "canvas" if i%2==0 else "linen"
		_quad(material,Vector3(xa,a,back),Vector3(xb,b,back),Vector3(xb,b,front),Vector3(xa,a,front),Vector3.UP,true)
		for z: float in [back,front]:
			_quad(material,Vector3(xa,a,z),Vector3(xb,b,z),Vector3(xb,b-0.087,z),Vector3(xa,a-0.087,z),Vector3(0,0,1),true)
	for side: float in [-1,1]:
		_rod("trim",Vector3(side*w,height,back),Vector3(side*w,height,front),0.021)

func _side_bench(h: float, b: float) -> void:
	# A fitted wall bench sits outside the arranged passengers on the open deck.
	var x := -h*0.905
	var extent := 0.67 if _rank < 6 else 1.30
	var z := -b*0.43
	_box("steel",Vector3(x,DECK+0.114,z),Vector3(0.084,0.23,extent*0.96))
	_box("linen",Vector3(x+0.008,DECK+0.251,z),Vector3(h*0.12,0.046,extent),0.009)
	_box("canvas",Vector3(x-h*0.056,DECK+0.36,z),Vector3(0.040,0.21,extent),0.006)
	# Life-safety locker on the side opposite the boarding route.
	if _rank >= 8:
		_box("steel",Vector3(-h*0.86,DECK+0.12,0.37),Vector3(0.16,0.24,0.247),0.02)
		_box("red",Vector3(-h*0.855,DECK+0.252,0.37),Vector3(0.175,0.035,0.26),0.01)

func _mast(h: float, b: float) -> void:
	if _rank < 5:
		return
	var z := -b*0.82
	var y := 1.60 if _rank < 6 else (1.80 if _rank < 9 else 2.09)
	_rod("steel",Vector3(-h*0.20,y-0.07,z),Vector3(-h*0.20,y+0.41,z),0.021)
	_rod("steel",Vector3(-h*0.34,y+0.31,z),Vector3(h*0.05,y+0.31,z),0.013)
	_cylinder("trim",Vector3(-h*0.2,y+0.425,z),0.035,0.038,0.042,Vector3.UP)
	if _rank >= 8:
		_box("trim",Vector3(-h*0.21,y+0.345,z),Vector3(0.27,0.041,0.081),0.014)
	if _rank >= 7:
		_cylinder("steel",Vector3(h*0.30,y-0.005,z+0.08),0.037,0.044,0.206,Vector3.UP)
		_cylinder("brass",Vector3(h*0.30,y+0.104,z+0.08),0.052,0.05,0.033,Vector3.UP)

func _ring(at: Vector3, r: float, tube: float) -> void:
	for segment in 16:
		var a := TAU*float(segment)/16
		var b := TAU*float(segment+1)/16
		var tag := "trim" if segment%4 < 2 else "red"
		_rod(tag,at+Vector3(0,r*cos(a),r*sin(a)),at+Vector3(0,r*cos(b),r*sin(b)),tube)

func _mat(key: String,tint: Color,rough: float,metal := 0.0) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = rough
	mat.metallic = metal
	_materials[key] = mat

func _tool(key: String) -> SurfaceTool:
	if not _batch.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(_materials[key])
		_batch[key] = st
	return _batch[key]

func _triangle(key: String,a: Vector3,b: Vector3,c: Vector3,aim: Vector3) -> void:
	var n := (c-a).cross(b-a).normalized()
	if n.is_zero_approx():
		return
	var st := _tool(key)
	var flip := n.dot(aim)<0.0
	if flip:
		n = -n
	for p: Vector3 in [a,c,b] if flip else [a,b,c]:
		st.set_normal(n)
		st.add_vertex(p)

func _quad(key: String,a: Vector3,b: Vector3,c: Vector3,d: Vector3,n: Vector3,two_sides := false) -> void:
	_triangle(key,a,b,c,n)
	_triangle(key,a,c,d,n)
	if two_sides:
		_triangle(key,a,c,b,-n)
		_triangle(key,a,d,c,-n)

func _box(key: String,p: Vector3,size: Vector3,bevel := 0.006) -> void:
	_tool(key).append_from(Joinery.make(size,bevel),0,Transform3D(Basis.IDENTITY,p))

func _cylinder(key: String,p: Vector3,top: float,bottom: float,height: float,axis: Vector3) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 8
	mesh.rings = 0
	_tool(key).append_from(mesh,0,Transform3D(Basis(Quaternion(Vector3.UP,axis)),p))

func _rod(key: String,a: Vector3,b: Vector3,r: float,bottom := -1.0) -> void:
	_cylinder(key,(a+b)*0.5,r,r if bottom<0.0 else bottom,a.distance_to(b),(b-a).normalized())
