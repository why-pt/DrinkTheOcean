extends RefCounted
## Embedded, vertex-coloured prototype palette. The placement layer owns all transforms.
## Every variant is one surface; no textures, scene nodes, animation or collisions.
const CROWN_FINISH = preload("res://gameplay/north_canopy_finish.gdshader")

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

static func _finish(out: SurfaceTool, canopy: bool = false) -> ArrayMesh:
	out.index()
	if canopy:
		var sc := ShaderMaterial.new()
		sc.shader = CROWN_FINISH
		# Godot chooses lower index arrays for distant tiles. This keeps the
		# existing one shared surface and the same MultiMesh submission.
		if ClassDB.can_instantiate(&"ImporterMesh"):
			var generated := ClassDB.instantiate(&"ImporterMesh") as Resource
			if generated and generated.has_method("generate_lods"):
				generated.call("add_surface",Mesh.PRIMITIVE_TRIANGLES,out.commit_to_arrays(),[],{},sc)
				generated.call("generate_lods",60.0,45.0,[])
				var simplified := generated.call("get_mesh") as ArrayMesh
				if simplified:
					return simplified
		# Export templates stripped of importer APIs use the trimmed base mesh.
		out.set_material(sc)
		return out.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.90
	material.metallic_specular = 0.21
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	out.set_material(material)
	return out.commit()

static func _wind_pine() -> ArrayMesh:
	var out := _surface()
	var bark := Color("#6a5548")
	var scrub := Color("#3d6753")
	var stem: Array[Vector3] = [Vector3(0,-.045,0), Vector3(-.055,.25,.018), Vector3(-.018,.66,.033),
		Vector3(.10,1.14,.056), Vector3(.26,1.64,.008), Vector3(.47,2.14,-.066),
		Vector3(.63,2.56,-.11), Vector3(.78,2.82,-.10)]
	_wood(out, stem, [.183,.118,.100,.081,.068,.050,.031,.011], bark, 8, .8)
	_roots(out,bark,3.8,.24)
	# Opposing shoots and a swept crown give a shelter-grown trunk rather than
	# a vertical pile of identical green plates. Keep little gaps for sky.
	_pine_arm(out, stem[3], Vector3(-.48,1.56,.23), Vector3(-.12,.13,.26),.64,.3, bark, scrub.darkened(.09))
	_pine_arm(out, stem[4], Vector3(.62,1.84,.32), Vector3(.16,.13,.36),.79,1.9, bark, scrub)
	_pine_arm(out, stem[4]+Vector3(.09,.22,-.02), Vector3(.67,2.08,-.43), Vector3(-.18,.12,-.20),.77,3.1, bark, scrub.lightened(.065))
	_pine_arm(out, stem[5], Vector3(.25,2.52,.23), Vector3(.14,.08,.23),.59,4.4, bark, scrub.lightened(.075))
	_crown(out, Vector3(.74,2.72,-.08), Vector3(.46,.305,.366), scrub.lightened(.125),5.4)
	_crown(out, Vector3(.95,2.84,-.16), Vector3(.28,.225,.245), Color("#5d805c"), 6.1,8)
	return _finish(out,true)

static func _pine_arm(out: SurfaceTool, joint: Vector3, sweep: Vector3, fork_offset: Vector3,
		size: float, seed_val: float, bark: Color, leaf: Color) -> void:
	var direction := sweep-joint
	var shoulder := joint + direction * .47 - Vector3.UP * .04
	var elbow := sweep - direction * .18 - Vector3.UP*.14
	var fork := sweep+fork_offset
	_wood(out,[joint,shoulder,elbow,sweep],[.070*size,.050*size,.032*size,.008],bark,6,seed_val)
	_wood(out,[shoulder,elbow.lerp(fork,.48),fork],[.044*size,.027*size,.006],bark,5,seed_val+1.6)
	var yaw := atan2(direction.z,direction.x)
	_crown(out,sweep,Vector3(.69,.36,.48)*size,leaf,seed_val,9,yaw)
	_crown(out,fork,Vector3(.47,.35,.37)*size,leaf.lightened(.095),seed_val+1.25,8,yaw+.4)

static func _juniper() -> ArrayMesh:
	var out := _surface()
	var bark := Color("#725846")
	var base := Vector3(0,-.04,0)
	var joint := Vector3(-.09,.75,.03)
	_wood(out,[base,Vector3(-.034,.23,.012),Vector3(-.085,.47,.04),joint,Vector3(.025,1.06,.02)],
		[.188,.133,.115,.091,.065],bark,8,2.1)
	_roots(out,bark,1.9,.26)
	var shade := Color("#426b53")
	var lit := Color("#668556")
	for i in 4:
		var az := float(i)*2.399+.3
		var side := Vector3(cos(az),0,sin(az))
		var tangent := Vector3(-side.z,0,side.x)
		var drift: float = [.57,.50,.70,.41][i]
		var y: float = [1.50,1.73,1.43,1.95][i]
		var top := side*drift+Vector3.UP*y
		var fork := top+side*(.21+.035*sin(az))+tangent*.138+Vector3.UP*(.12+.05*cos(az))
		var shoulder := (joint+Vector3.UP*.19).lerp(top,.46)-side*.09
		_wood(out,[joint,shoulder,top+Vector3.DOWN*.195,top],[.094,.068,.039,.013],bark,6,az)
		_wood(out,[shoulder,top.lerp(fork,.62)+Vector3.DOWN*.21,fork],[.048,.025,.006],bark,5,az+1.2)
		var hue := shade.lerp(lit,.21+.18*sin(az*1.39)+float(i)*.055)
		_crown(out,top,Vector3(.63,.52+.07*cos(az),.507),hue,az,9,az)
		_crown(out,fork,Vector3(.385,.31+.045*sin(az),.327),hue.lightened(.08),az+1.4,8,az)
	var top := Vector3(-.20,2.22,.04)
	_wood(out,[joint,Vector3(.025,1.27,.086),Vector3(-.068,1.81,-.019),top],
		[.092,.071,.047,.011],bark,8,4.9)
	_crown(out,top,Vector3(.52,.44,.504),Color("#567c56"),5.9)
	_crown(out,top+Vector3(.23,.115,.08),Vector3(.32,.33,.31),Color("#648358"),6.7,8)
	return _finish(out,true)

static func _roots(out: SurfaceTool, bark: Color, offset: float, reach: float) -> void:
	for i in 3:
		var az := float(i)*2.106+offset
		var side := Vector3(cos(az),0,sin(az))
		_wood(out,[Vector3.UP*.125+side*.074,side*.178,side*(reach+.048*sin(az))+Vector3.DOWN*.036],
			[.067,.041,.013],bark.darkened(.07),5,az)

# Shared rings at the turning joints avoid gaps and cylinders stacked like
# blocks. Color grain follows each branch and the trunk narrows organically.
static func _wood(out: SurfaceTool, points: Array[Vector3], radii: Array, bark: Color, sides: int, phase: float) -> void:
	out.set_uv2(Vector2.ZERO)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for i in points.size():
		var axis := (points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]).normalized()
		var u := axis.cross(Vector3.FORWARD).normalized() if absf(axis.z)<.88 else axis.cross(Vector3.RIGHT).normalized()
		var v := axis.cross(u)
		for j in sides:
			var a := TAU*float(j)/float(sides)
			var n := u*cos(a)+v*sin(a)
			var relief := cos(a*3.+phase+.48*float(i))*.081+sin(a*5.+phase*.8)*.04
			var base := bark.lerp(Color("#a28462"),.19+.129*sin(a*2.+phase)+.062*cos(float(i)*1.5+a))
			vertices.append(points[i]+n*float(radii[i])*(1.+relief))
			normals.append((n+axis*.075).normalized())
			colors.append(base.darkened(.11+(.10 if i==0 else .03)*(.6+.4*sin(a*4.+phase))))
	for i in points.size()-1:
		for j in sides:
			var a := i*sides+j
			var b := i*sides+(j+1)%sides
			var c := a+sides
			var d := b+sides
			_tri(out,vertices[a],vertices[b],vertices[c],normals[a],normals[b],normals[c],colors[a],colors[b],colors[c])
			_tri(out,vertices[b],vertices[d],vertices[c],normals[b],normals[d],normals[c],colors[b],colors[d],colors[c])

# A light, irregular crown with different silhouettes and sun-warmed tips.
# Keep the tiny gaps between neighbouring volumes; no transparencies, extra
# materials, atlas, or heavyweight shader in the instanced woods.
static func _crown(out: SurfaceTool, center: Vector3, radii: Vector3, leaf: Color, seed_val: float,
		sides: int = 9, yaw: float = 0.0) -> void:
	var rings := 4 if sides <= 8 else 5
	out.set_uv2(Vector2.RIGHT)
	var pts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var twist := Basis(Vector3.UP,-yaw)
	for i in rings+1:
		for j in sides:
			var phi := PI*float(i)/rings
			var theta := TAU*float(j)/float(sides)+.22*float(i%2)+.18*seed_val
			var dir := Vector3(cos(theta)*sin(phi), cos(phi), sin(theta)*sin(phi))
			var puff := sin(dir.x*7.7+dir.z*4.8+dir.y*2.6+seed_val)*.088+cos(dir.z*6.2-dir.x*4.+dir.y*4.4+seed_val*1.8)*.064
			var small := sin(dir.x*12.+dir.z*13.+dir.y*6.2+seed_val)*.041
			var local := dir*radii*(1.+puff+small)
			local.x += radii.x*(.10*dir.y+.08*dir.y*dir.y)
			pts.append(center+twist*local)
			normals.append(twist*(dir/radii+Vector3(puff,small,-puff)*.46).normalized())
			var vein := sin(dir.z*9.1-dir.x*4.6+dir.y*13.4+seed_val)
			var fresh := clampf(.52+dir.y*.285+vein*.12+puff*.82,0.,1.)
			colors.append(leaf.darkened(.20).lerp(leaf.lerp(Color("#88a66a"),.29),fresh))
	for i in rings:
		for j in sides:
			var a := i*sides+j
			var b := i*sides+(j+1)%sides
			var c := a+sides
			var d := b+sides
			if i>0:
				_tri(out,pts[a],pts[b],pts[c],normals[a],normals[b],normals[c],colors[a],colors[b],colors[c])
			if i<rings-1:
				_tri(out,pts[c],pts[b],pts[d],normals[c],normals[b],normals[d],colors[c],colors[b],colors[d])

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
