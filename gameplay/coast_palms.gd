extends Node3D
## Sculpted coastal palms. Drop-in add_palm(origin, style_seed), one draw surface/tree.
## Tree silhouettes are staged as lower hanging fronds, broad middle fronds and
## a small upright crown, with leaflets swept down the direction of their ribs.

const TRUNK := Color("#877358")
const DRY_COLLAR := Color("#a08b69")
const LEAF_DARK := Color("#2e674b")
const LEAF_LIT := Color("#689659")
const LEAF_TEAL := Color("#427c59")
const RIB := Color("#93a967")
const COCONUT := Color("#8e8248")
const PALM_FINISH = preload("res://gameplay/coast_palm_finish.gdshader")
const MICRODETAIL = preload("res://gameplay/surface_microdetail.png")
var _material: ShaderMaterial

func add_palm(local_pos: Vector3, style_seed: int) -> void:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = PALM_FINISH
		_material.set_shader_parameter("microdetail", MICRODETAIL)
	var rng := RandomNumberGenerator.new()
	rng.seed = style_seed
	var height := rng.randf_range(2.42, 2.92)
	var angle := rng.randf_range(0.0, TAU)
	var lean := Vector3(cos(angle), 0.0, sin(angle)) * rng.randf_range(0.15, 0.46)
	var crown := Vector3.UP * height + lean
	var tree_scale := rng.randf_range(0.91, 1.06)
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	_stem(out, height, lean, angle)
	_collar(out, crown, angle)
	# Wind-pressed back and forward crescents are fuller than a flat parasol.
	# Short lower skirt leaves never enlarge the roof-clearance envelope.
	for i in 8:
		var azimuth := angle + TAU * float(i) / 8.0 + rng.randf_range(-0.15, 0.15)
		var lower := i % 3 == 0
		var length := rng.randf_range(1.09, 1.37) * tree_scale
		var rise := rng.randf_range(0.13, 0.29) if lower else rng.randf_range(0.31, 0.51)
		var sag := rng.randf_range(0.57, 0.77) if lower else rng.randf_range(0.31, 0.54)
		var hue := LEAF_DARK.lerp(LEAF_TEAL, rng.randf_range(0.32, 0.91)) if lower else LEAF_TEAL.lerp(LEAF_LIT, rng.randf_range(0.22, 0.72))
		_frond(out, crown - Vector3.UP * (0.075 if lower else 0.015), azimuth, length, rise, sag, hue, 11 if lower else 12, rng)
	for i in 2:
		var azimuth := angle + 1.0 + i * 2.58
		_frond(out, crown + Vector3.UP * 0.035, azimuth, (0.62 + float(i) * 0.12) * tree_scale,
			0.34 + float(i) * 0.055, 0.04, LEAF_LIT.lerp(RIB, 0.21), 8, rng)
	for i in 3:
		var a := angle + 1.3 + i * 1.02
		var stem := crown + Vector3(cos(a), -0.46, sin(a)) * 0.11
		var center := stem + Vector3(cos(a) * 0.045, -0.083 - i * 0.016, sin(a) * 0.045)
		_nut(out, stem, center, a, i)
	out.index()
	var instance := MeshInstance3D.new()
	instance.mesh = out.commit()
	instance.material_override = _material
	instance.position = local_pos
	add_child(instance)

func _stem(out: SurfaceTool, height: float, lean: Vector3, phase: float) -> void:
	var rings := 32
	var sides := 12
	for i in rings:
		var t0 := float(i) / float(rings)
		var t1 := float(i + 1) / float(rings)
		var lower := _stem_curve(height,lean,t0)
		var upper := _stem_curve(height,lean,t1)
		var tangent := (upper-lower).normalized()
		for j in sides:
			var a := TAU * float(j) / float(sides)
			# Duplicated seam vertices carry continuous chart coordinates.
			var b := TAU * float(j+1) / float(sides)
			var p0 := _stem_point(lower, t0, a, phase)
			var p1 := _stem_point(lower, t0, b, phase)
			var p2 := _stem_point(upper, t1, b, phase)
			var p3 := _stem_point(upper, t1, a, phase)
			_stem_vertex(out, p0, a, t0, phase, tangent)
			_stem_vertex(out, p1, b, t0, phase, tangent)
			_stem_vertex(out, p2, b, t1, phase, tangent)
			_stem_vertex(out, p0, a, t0, phase, tangent)
			_stem_vertex(out, p2, b, t1, phase, tangent)
			_stem_vertex(out, p3, a, t1, phase, tangent)

func _stem_curve(height: float, lean: Vector3, t: float) -> Vector3:
	var elbow := Vector3(-lean.z, 0, lean.x)
	return Vector3.UP * height * t + lean * pow(t, 1.74) + elbow * (sin(PI*t) * t*.72)

func _stem_point(root: Vector3, t: float, a: float, phase: float) -> Vector3:
	var base := pow(1.0-t,14.0)
	var ribs := 0.039*cos(a*3.+phase+.82*t)+.024*sin(a*7.+phase)
	var foot := (0.071+(0.024*cos(a*5.+phase)))*base
	var radius := lerpf(0.114,0.050,t)+foot
	radius += 0.0058 * sin(t*TAU*8.0+sin(a+phase)*0.61) * (0.4+t*0.60)
	radius *= 1.0+ribs
	return root+Vector3(cos(a)*radius,0.0,sin(a)*radius)

func _stem_vertex(out: SurfaceTool, p: Vector3, a: float, t: float, phase: float, tangent: Vector3) -> void:
	var broad := sin(a*2.0 + t*8.0 + phase)*.123
	var band := sin(t*TAU*8.0 + sin(a + phase)*.66)
	var stripe := .17*pow(.5+.5*band,2.1)
	var old_collars := pow(.5+.5*sin(t*TAU*7.8+sin(a*2.0+phase)*.7+sin(t*18.0)),4.)
	var bark_ribbon := pow(.5+.5*sin(a*5.0+t*11.0+phase),3.)
	var gray := TRUNK.lerp(DRY_COLLAR,.26+stripe+broad+.117*bark_ribbon)
	var tone := gray.lerp(Color("#9f8865"),.13*pow(sin(a+t*4.5+phase),2.))
	tone = tone.darkened(.17*pow(1.-t,9.)+maxf(0.,-band)*.069+old_collars*.16)
	var side := Vector3(cos(a),0,sin(a))
	out.set_normal((side-tangent*(side.dot(tangent)+.046)).normalized())
	out.set_color(tone)
	out.set_uv(Vector2(a/TAU,t))
	out.set_uv2(Vector2(1.0,0.0))
	out.add_vertex(p)

func _collar(out: SurfaceTool, crown: Vector3, phase: float) -> void:
	for i in 8:
		var a := phase + TAU * float(i) / 8.0
		var axis := Vector3(cos(a), 0, sin(a))
		var tangent := Vector3(-axis.z, 0, axis.x)
		var shoulder := crown + axis * 0.067 - Vector3.UP * (0.06 + 0.011 * i)
		var upper := crown + axis * (0.15 + 0.02 * sin(a)) + Vector3.UP * 0.025
		var lower := crown + axis * 0.061 - Vector3.UP * (0.14 + 0.014 * i)
		var hue := DRY_COLLAR.lerp(LEAF_DARK, 0.38 + 0.17 * sin(a))
		_face(out, lower, shoulder - tangent * 0.035, upper, hue.darkened(0.14), axis)
		_face(out, lower, upper, shoulder + tangent * 0.030, hue, axis)

func _frond(out: SurfaceTool, crown: Vector3, azimuth: float, length: float, rise: float,
		sag: float, hue: Color, leaflet_count: int, rng: RandomNumberGenerator) -> void:
	var axis := Vector3(cos(azimuth), 0, sin(azimuth))
	var side := Vector3(-axis.z, 0, axis.x)
	var bend := rng.randf_range(-0.16, 0.16)
	var segments := 10
	for i in segments:
		var u0 := float(i) / float(segments)
		var u1 := float(i + 1) / float(segments)
		var a := _arc(crown, axis, side, length, rise, sag, bend, u0)
		var b := _arc(crown, axis, side, length, rise, sag, bend, u1)
		var w0 := lerpf(0.023, 0.0016, pow(u0, 0.68))
		var w1 := lerpf(0.023, 0.0016, pow(u1, 0.68))
		var ridge_a := a + Vector3.UP * w0 * 0.41
		var ridge_b := b + Vector3.UP * w1 * 0.41
		var tint := RIB.lerp(hue, u0 * 0.65)
		_face(out, a - side * w0, b - side * w1, ridge_b, tint.darkened(0.07), Vector3.UP)
		_face(out, a - side * w0, ridge_b, ridge_a, tint.darkened(0.07), Vector3.UP)
		_face(out, ridge_a, ridge_b, b + side * w1, tint, Vector3.UP)
		_face(out, ridge_a, b + side * w1, a + side * w0, tint, Vector3.UP)
	for i in leaflet_count:
		for sign_at: float in [-1.0, 1.0]:
			var u := 0.16 + 0.78 * float(i) / float(leaflet_count) + (0.011 if sign_at > 0 else -0.005)
			var root := _arc(crown, axis, side, length, rise, sag, bend, u)
			var upstream := _arc(crown, axis, side, length, rise, sag, bend, maxf(0.0, u - 0.012))
			var downstream := _arc(crown, axis, side, length, rise, sag, bend, u + 0.016)
			var sweep := (downstream - upstream).normalized()
			var fan := pow(sin(PI * (u - 0.065) / 0.96), 0.86)
			var reach := length * fan * rng.randf_range(0.205, 0.262)
			var span := reach * rng.randf_range(0.132, 0.164)
			var reach_dir := (side * sign_at + sweep * (0.35 + u * 0.48)).normalized()
			var drop := reach * rng.randf_range(0.39, 0.64)
			var color := hue.lerp(LEAF_LIT, 0.11 + 0.17 * fan).darkened(rng.randf_range(0.0, 0.07))
			_leaflet(out, root, reach_dir, sweep, reach, span, drop, sign_at, color)
	var cap := _arc(crown, axis, side, length, rise, sag, bend, 0.91)
	var point := _arc(crown, axis, side, length, rise, sag, bend, 1.05)
	_face(out, cap - side * 0.022, point, cap + side * 0.022, hue.lightened(0.07), Vector3.UP)

func _arc(crown: Vector3, axis: Vector3, side: Vector3, length: float, rise: float, sag: float, bend: float, t: float) -> Vector3:
	var along := length * (t + 0.058 * sin(PI * t))
	var yr := rise * sin(PI * 0.86 * t) - sag * t * t * t
	return crown + axis * along + side * (bend * sin(t * PI * 0.5) * t) + Vector3.UP * yr

func _leaflet(out: SurfaceTool, root: Vector3, direction: Vector3, along: Vector3, reach: float,
		width: float, drop: float, side: float, hue: Color) -> void:
	# Two curved shoulders taper down a raised midrib to a pointed tip.
	var spine0 := root + direction * (reach * 0.34) - Vector3.UP * (drop * 0.12)
	var spine1 := root + direction * (reach * 0.69) + along * (reach * 0.06) - Vector3.UP * (drop * 0.46)
	var tip := root + direction * reach + along * (reach * 0.16) - Vector3.UP * drop
	var a0 := spine0 - along * width - Vector3.UP * (width * 0.33)
	var b0 := spine0 + along * width - Vector3.UP * (width * 0.56)
	var a1 := spine1 - along * (width * 0.63) - Vector3.UP * (width * 0.24)
	var b1 := spine1 + along * (width * 0.65) - Vector3.UP * (width * 0.54)
	var top := hue.lightened(0.075)
	var shaded := hue.darkened(0.17)
	var shade_a := top if side > 0.0 else shaded
	var shade_b := shaded if side > 0.0 else top
	_face(out, root, a0, spine0, shade_a, Vector3.UP, Vector2(0.50,0), Vector2(0,0.34), Vector2(0.50,0.34), true)
	_face(out, a0, a1, spine1, shade_a, Vector3.UP, Vector2(0,0.34), Vector2(0,0.69), Vector2(0.50,0.69), true)
	_face(out, a0, spine1, spine0, shade_a, Vector3.UP, Vector2(0,0.34), Vector2(0.50,0.69), Vector2(0.50,0.34), true)
	_face(out, a1, tip, spine1, shade_a.lightened(0.035), Vector3.UP, Vector2(0,0.69), Vector2(0.50,1), Vector2(0.50,0.69), true)
	_face(out, root, spine0, b0, shade_b, Vector3.UP, Vector2(0.50,0), Vector2(0.50,0.34), Vector2(1,0.34), true)
	_face(out, spine0, spine1, b1, shade_b, Vector3.UP, Vector2(0.50,0.34), Vector2(0.50,0.69), Vector2(1,0.69), true)
	_face(out, spine0, b1, b0, shade_b, Vector3.UP, Vector2(0.50,0.34), Vector2(1,0.69), Vector2(1,0.34), true)
	_face(out, spine1, tip, b1, shade_b.lightened(0.035), Vector3.UP, Vector2(0.50,0.69), Vector2(0.50,1), Vector2(1,0.69), true)

func _nut(out: SurfaceTool, stem: Vector3, center: Vector3, azimuth: float, style: int) -> void:
	var above := center + Vector3.UP * 0.070
	var below := center - Vector3.UP * (0.081 + 0.005 * style)
	var middle := center - Vector3.UP * 0.009
	for i in 8:
		var a := azimuth + TAU * float(i) / 8.0
		var b := azimuth + TAU * float((i + 1) % 8) / 8.0
		var pa := middle + Vector3(cos(a) * 0.054, 0, sin(a) * 0.057)
		var pb := middle + Vector3(cos(b) * 0.054, 0, sin(b) * 0.057)
		var hue := COCONUT.lerp(RIB, float(i % 3) * 0.092)
		var rad := Vector3(cos((a+b)*0.5), 0, sin((a+b)*0.5))
		_face(out, above, pa, pb, hue.lightened(0.11), rad + Vector3.UP * 0.3)
		_face(out, pa, below, pb, hue.darkened(0.15), rad - Vector3.UP * 0.3)
	var v := Vector3(cos(azimuth), 0.0, sin(azimuth)) * 0.012
	_face(out, stem - v, stem + v, above + v, LEAF_DARK, Vector3.UP)
	_face(out, stem - v, above + v, above - v, LEAF_DARK, Vector3.UP)

func _face(out: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color, toward: Vector3,
		ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO, leaflet := false) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var facing := normal.dot(toward) >= 0.0
	var lit_normal := normal if facing else -normal
	var smoothing := toward.normalized().lerp(lit_normal,0.68).normalized() if leaflet else lit_normal
	out.set_normal(smoothing)
	out.set_color(color)
	out.set_uv2(Vector2(0, 1 if leaflet else 0))
	out.set_uv(ua)
	out.add_vertex(a)
	out.set_uv(ub if facing else uc)
	out.add_vertex(b if facing else c)
	out.set_uv(uc if facing else ub)
	out.add_vertex(c if facing else b)
