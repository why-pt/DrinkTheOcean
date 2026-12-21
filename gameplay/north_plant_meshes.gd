extends RefCounted
## Embedded, vertex-coloured prototype palette. The placement layer owns all transforms.
## Every variant is one surface; no textures, scene nodes, animation or collisions.

static func meshes() -> Dictionary:
	return {
		"canopy": [_wind_pine(), _juniper()],
		"understory": [_salt_shrub(), _fern()],
		"coastal": [_grass(true), _dune_rosette()],
		"meadow": [_grass(false)],
		"flowers": [_flower_tuft()],
	}

static func _surface() -> SurfaceTool:
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	return out

static func _finish(out: SurfaceTool) -> ArrayMesh:
	out.index()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.90
	material.metallic_specular = 0.21
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	out.set_material(material)
	return out.commit()

static func _wind_pine() -> ArrayMesh:
	var out := _surface()
	var a := Vector3.ZERO
	var b := Vector3(0.10, 0.96, -0.02)
	var c := Vector3(0.31, 1.83, -0.03)
	var d := Vector3(0.66, 2.64, -0.05)
	var bark := Color("#6a5550")
	_branch(out, a, b, 0.13, 0.087, bark)
	_branch(out, b, c, 0.087, 0.058, bark)
	_branch(out, c, d, 0.058, 0.022, bark)
	var pine := Color("#3d6853")
	for i in 4:
		var y := 1.49 + float(i) * 0.39
		var m := 1.0 - float(i) * 0.136
		var x := 0.38 + float(i) * 0.16
		var z := 0.18 * sin(float(i) * 2.77)
		var center := Vector3(x, y, z)
		_branch(out, Vector3(x * 0.53, y - 0.22, -0.02), center,
			0.054 * m, 0.028 * m, bark)
		_cluster(out, center, Vector3(0.79, 0.27, 0.62) * m,
			pine.lightened(0.024 * float(i)), float(i) * 1.83, 11)
		if i < 3:
			_cluster(out, center + Vector3(0.37, 0.08, 0.20 * cos(float(i))) * m,
				Vector3(0.51, 0.24, 0.43) * m, Color("#4c7557"), 4.7 + float(i), 9)
	_cluster(out, Vector3(0.92, 2.78, -0.08), Vector3(0.39, 0.27, 0.34), Color("#5d805d"), 4.1, 10)
	return _finish(out)

static func _juniper() -> ArrayMesh:
	var out := _surface()
	var bark := Color("#765c4b")
	var joint := Vector3(-0.15, 0.84, 0.03)
	_branch(out, Vector3.ZERO, joint, 0.15, 0.105, bark)
	for i in 5:
		var phase := float(i) * 2.399
		var radius := 0.59 if i < 4 else 0.22
		var center := Vector3(cos(phase)*radius, 1.48 + 0.16 * float(i), sin(phase)*radius)
		_branch(out, joint, center, 0.075, 0.025, bark)
		_cluster(out, center, Vector3(0.72, 0.49, 0.66),
			Color("#497357").lerp(Color("#617958"), float(i) / 5.0), phase, 11)
		if i < 4:
			_cluster(out, center + Vector3(cos(phase)*0.46, 0.16, sin(phase)*0.36),
				Vector3(0.45, 0.32, 0.42), Color("#507867"), phase + 1.8, 9)
	return _finish(out)

static func _salt_shrub() -> ArrayMesh:
	var out := _surface()
	var bark := Color("#79664a")
	var leaf := Color("#657b51")
	for i in 6:
		var angle := float(i) * 2.399
		var radius := 0.30 if i < 4 else 0.16
		var start := Vector3(cos(angle) * radius * 0.26, 0.012, sin(angle) * radius * 0.26)
		var top := Vector3(cos(angle)*radius, 0.23 + float(i) * 0.037, sin(angle)*radius)
		_branch(out, start, top, 0.025, 0.009, bark)
		_cluster(out, top, Vector3(0.31, 0.15, 0.24), leaf.lightened(0.014*float(i)), angle, 9)
		_cluster(out, top + Vector3(cos(angle)*0.16, 0.10, sin(angle)*0.08),
			Vector3(0.18, 0.105, 0.19), Color("#81905d"), angle + 1.0, 7)
	return _finish(out)

static func _grass(stiff: bool) -> ArrayMesh:
	var out := _surface()
	var count := 12 if stiff else 9
	var base := Color("#536440") if stiff else Color("#4f6943")
	var tip := Color("#a49b64") if stiff else Color("#899455")
	for i in count:
		var phi := float(i) * 2.399
		var forward := Vector3(cos(phi), 0.0, sin(phi))
		var side := Vector3(-forward.z, 0.0, forward.x)
		var spread := 0.028 + 0.015 * sin(float(i) * 2.73)
		var h := (0.34 if stiff else 0.25) * (0.81 + 0.29 * sin(float(i)*2.12))
		var lean := (0.21 if stiff else 0.16) * (0.8 + 0.23 * cos(float(i)*1.61))
		var w := (0.026 if stiff else 0.022) * (0.82 + 0.18 * sin(float(i)*2.6))
		var last_c := forward * spread
		var last_r := last_c + side * w * 0.55
		var last_l := last_c - side * w * 0.55
		var old_color := base
		for k in range(1, 5):
			var t := float(k) / 4.0
			var center := forward * (spread + lean * t*t) + Vector3.UP * h * (t - t*t*t*0.12)
			var width := w * sin((0.18 + t*0.82) * PI) if k < 4 else 0.0
			var fold := center + forward * width * 0.40
			var right := center + side * width
			var left := center - side * width
			var col := base.lerp(tip, t * (0.81 + 0.18 * sin(float(i))))
			var n := (forward * 0.48 + Vector3.UP).normalized()
			if k < 4:
				_tri(out, last_l, last_c, left, n, n, n, old_color, old_color, col)
				_tri(out, last_c, fold, left, n, n, n, old_color, col, col)
				_tri(out, last_c, last_r, right, n, n, n, old_color, old_color, col)
				_tri(out, last_c, right, fold, n, n, n, old_color, col, col)
			else:
				_tri(out, last_l, last_c, center, n, n, n, old_color, old_color, col)
				_tri(out, last_c, last_r, center, n, n, n, old_color, old_color, col)
			last_c = fold
			last_r = right
			last_l = left
			old_color = col
	return _finish(out)

# Folded, vertex-coloured ribbon. Use the same silhouette on backfaces, but
# keep a slightly brighter ridge so the underside does not read as flat confetti.
static func _folded_leaf(out: SurfaceTool, start: Vector3, end: Vector3,
		face: Vector3, width: float, lift: float, shade: Color, tip: Color) -> void:
	var axis := (end - start).normalized()
	var side := axis.cross(face).normalized()
	if side.is_zero_approx():
		side = axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.FORWARD).normalized()
	var center := start.lerp(end, 0.46)
	var ridge := center + face * lift
	var left := center - side * width
	var right := center + side * width
	var left_normal := (face - side * 0.27).normalized()
	var right_normal := (face + side * 0.27).normalized()
	var mid := shade.lerp(tip, 0.51)
	_tri(out, start, ridge, left, face, face, left_normal, shade, mid.lightened(0.06), mid.darkened(0.05))
	_tri(out, ridge, end, left, face, face, left_normal, mid.lightened(0.06), tip, mid.darkened(0.05))
	_tri(out, start, right, ridge, face, right_normal, face, shade, mid.darkened(0.025), mid.lightened(0.06))
	_tri(out, ridge, right, end, face, right_normal, face, mid.lightened(0.06), mid.darkened(0.025), tip)

static func _fern() -> ArrayMesh:
	var out := _surface()
	var root := Color("#4c7050")
	var top := Color("#8f995b")
	# Alternating almost-vertical and drooping fronds produce a fern silhouette
	# with 12 sparse pinnae per arm instead of balls or alpha-card texture.
	for arm in 5:
		var theta := float(arm) * TAU / 5.0 + 0.16 * sin(float(arm) * 2.7)
		var heading := Vector3(cos(theta),0,sin(theta))
		var side := Vector3(-heading.z,0,heading.x)
		var face := (Vector3.UP + heading * 0.36).normalized()
		var spread := 0.46 + 0.13 * sin(float(arm) * 2.12)
		var rise := 0.34 + 0.11 * cos(float(arm) * 2.18)
		var base := heading * 0.021
		for i in range(1,8):
			var t := float(i) / 7.0
			var axis_at := heading * (0.023 + spread * t) + Vector3.UP * (rise * (sin(t*2.25)+0.085*t))
			_folded_leaf(out, base, axis_at, face, 0.0075 - 0.0030*t, 0.0026, root, top.darkened(0.10))
			base = axis_at
			if i == 7:
				continue
			var width := (0.11 + 0.028 * cos(float(arm) + t*PI)) * sin((0.16 + 0.81*t)*PI)
			for left: int in [-1,1]:
				var end := axis_at + side * width * float(left)
				end += heading * (0.029 + 0.028*t) + Vector3.UP * (0.012 - 0.027*t)
				var tint := root.lerp(top, 0.40 + 0.36*t).lightened(0.035 if left == 1 else 0.0)
				_folded_leaf(out, axis_at, end, face, width * 0.27, 0.009, root.lightened(0.04), tint)
	return _finish(out)

static func _dune_rosette() -> ArrayMesh:
	var out := _surface()
	var sage := Color("#59755e")
	var salt := Color("#9ea57a")
	var straw := Color("#b2a271")
	for i in 9:
		var phi := float(i) * 2.399
		var forward := Vector3(cos(phi), 0, sin(phi))
		var extent := 0.225 + 0.084 * sin(float(i) * 1.73)
		var tall := 0.12 + 0.06 * cos(float(i) * 2.12)
		var face := (Vector3.UP + forward * 0.39).normalized()
		var start := forward * 0.012 + Vector3.UP * 0.012
		var knee := forward * extent * 0.54 + Vector3.UP * tall
		var end := forward * extent + Vector3.UP * (tall * 0.58)
		var tint := sage.lerp(salt, 0.42 + 0.28 * sin(float(i) * 1.7))
		_folded_leaf(out, start, knee, face, 0.030, 0.019, sage, tint)
		_folded_leaf(out, start.lerp(knee,0.64), end, face, 0.025, 0.013, tint.darkened(0.07), salt)
	for i in 5:
		var ang := 1.06 + float(i) * 0.68
		var forward := Vector3(cos(ang),0,sin(ang))
		var face := (Vector3.UP + forward*0.49).normalized()
		var base := forward * (0.08 + 0.027 * float(i))
		var middle := base + forward * 0.057 + Vector3.UP * (0.20 + 0.04 * sin(float(i)))
		var end := middle + forward * (0.12 + 0.039 * cos(float(i))) + Vector3.UP * 0.07
		_folded_leaf(out, base, middle, face, 0.013, 0.009, sage.darkened(0.084), salt)
		_folded_leaf(out, middle, end, face, 0.011, 0.006, salt, straw)
	return _finish(out)

static func _flower_tuft() -> ArrayMesh:
	var out := _surface()
	var foliage := Color("#5d783e")
	var young := Color("#899455")
	var ivory := Color("#e6d6a5")
	var coral := Color("#cb9188")
	var honey := Color("#ba8d55")
	for i in 7:
		var phase := float(i) * 2.399
		var direction := Vector3(cos(phase),0,sin(phase))
		var mark := direction * (0.025 + 0.018 * sin(float(i) * 1.71))
		var tip := mark + direction * (0.12 + 0.038*sin(float(i))) + Vector3.UP * (0.14 + 0.034 * cos(float(i)))
		_folded_leaf(out, mark, tip, (Vector3.UP + direction*0.40).normalized(), 0.020, 0.011, foliage, young)
	for stalk in 4:
		var angle := float(stalk) * 2.399 + 0.1
		var direction := Vector3(cos(angle),0,sin(angle))
		var base := direction * 0.035
		var bend := direction * (0.067 + 0.010*float(stalk)) + Vector3.UP * 0.20
		var height := 0.29 + 0.043 * float(stalk)
		var head := direction * (0.098 + 0.025*float(stalk)) + Vector3.UP * height
		_branch(out, base, bend, 0.0058, 0.0047, foliage)
		_branch(out, bend, head, 0.0047, 0.0029, young)
		var face := (Vector3.UP + direction * (0.37 + 0.09*float(stalk))).normalized()
		var u := face.cross(Vector3.FORWARD).normalized()
		var v := face.cross(u).normalized()
		var pollen := honey.lightened(0.08 if stalk == 3 else 0.0)
		var colors := ivory if stalk % 3 != 1 else coral
		for petal in 5:
			var a := TAU * float(petal) / 5.0 + angle
			var radial := u*cos(a) + v*sin(a)
			var tangent := -u*sin(a) + v*cos(a)
			var root := head + radial * 0.009
			var apex := head + radial * (0.044 + 0.006*sin(float(petal)*1.8)) + face*0.013
			_folded_leaf(out, root, apex, face, 0.0125, 0.005, colors.darkened(0.12), colors)
			var b := a + TAU / 5.0
			var next := head + (u*cos(b) + v*sin(b))*0.012
			_tri(out, head + face*0.006, root + tangent*0.002, next, face, face, face, pollen, honey, pollen)
	return _finish(out)

static func _cluster(out: SurfaceTool, center: Vector3, radii: Vector3,
		color: Color, phase: float, sectors: int) -> void:
	var rings := 5
	for y in rings:
		for x in sectors:
			var a := _direc(y, x, rings, sectors)
			var b := _direc(y, x + 1, rings, sectors)
			var c := _direc(y + 1, x, rings, sectors)
			var d := _direc(y + 1, x + 1, rings, sectors)
			if y != 0:
				_clump_tri(out, center, radii, color, phase, a, b, c)
			if y < rings - 1:
				_clump_tri(out, center, radii, color, phase, c, b, d)

static func _direc(y: int, x: int, count: int, sectors: int) -> Vector3:
	var h := PI * float(y) / float(count)
	var alpha := TAU * float(x) / float(sectors) + float(y % 2) * 0.24
	return Vector3(cos(alpha)*sin(h), cos(h), sin(alpha)*sin(h))

static func _shape(dir: Vector3, phase: float) -> float:
	var a := sin(dir.x*7.0 + dir.z*4.3 + dir.y*2.7 + phase)
	var b := sin(dir.x*-4.5 + dir.z*6.1 - dir.y*3.1 + phase*1.72)
	return 1.0 + 0.106*a + 0.056*b

static func _leaf_color(color: Color, dir: Vector3, phase: float) -> Color:
	var warm := 0.50 + 0.15*sin(dir.z*6.0 + dir.x*5.0 + phase) + dir.y*0.22
	return color.darkened(0.12).lerp(color.lightened(0.10), clampf(warm, 0.0, 1.0))

static func _clump_tri(out: SurfaceTool, center: Vector3, r: Vector3,
		color: Color, phase: float, a: Vector3, b: Vector3, c: Vector3) -> void:
	_tri(out, center + r*a*_shape(a, phase), center + r*b*_shape(b, phase), center + r*c*_shape(c, phase),
		(a/r).normalized(), (b/r).normalized(), (c/r).normalized(),
		_leaf_color(color,a,phase), _leaf_color(color,b,phase), _leaf_color(color,c,phase))

static func _branch(out: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, color: Color) -> void:
	var axis := (b - a).normalized()
	var u := axis.cross(Vector3.RIGHT).normalized()
	var v := axis.cross(u).normalized()
	for i in 7:
		var t0 := TAU * float(i) / 7.0
		var t1 := TAU * float(i + 1) / 7.0
		var n0 := u*cos(t0) + v*sin(t0)
		var n1 := u*cos(t1) + v*sin(t1)
		var low_color := color.darkened(0.17)
		var high_color := color.lightened(0.034)
		var a0 := a + n0*r0
		var a1 := a + n1*r0
		var b0 := b + n0*r1
		var b1 := b + n1*r1
		_tri(out,a0,a1,b0,n0,n1,n0,low_color,low_color,high_color)
		_tri(out,a1,b1,b0,n1,n1,n0,low_color,high_color,high_color)

static func _tri(out: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		na: Vector3, nb: Vector3, nc: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	if (b-a).cross(c-a).dot(na + nb + nc) > 0.0:
		_v(out, a, na, ca)
		_v(out, c, nc, cc)
		_v(out, b, nb, cb)
	else:
		_v(out, a, na, ca)
		_v(out, b, nb, cb)
		_v(out, c, nc, cc)

static func _v(out: SurfaceTool, point: Vector3, normal: Vector3, color: Color) -> void:
	out.set_normal(normal)
	out.set_color(color)
	out.add_vertex(point)
