extends RefCounted
## Remains of the far bay's landing. Everything is decoration, placed at
## island-local coordinates; the collapsed ramp is deliberately not a footpath.

const NAME := &"FarBayLanding"
const SHORE := Vector2(51.92, 51.55)
const ALONG := Vector2(-0.19, 0.982)
const ACROSS := Vector2(0.982, 0.19)
const TIMBER := Color("#877262")
const END_GRAIN := Color("#9c8570")
const SHADE := Color("#675548")
const PAINT := Color("#a7694d")
const ROPE := Color("#a98f6c")

static func populate(parent: Node3D, terrain_height: Callable) -> void:
	if not terrain_height.is_valid() or parent.has_node(NodePath(NAME)):
		return
	var root := Node3D.new()
	root.name = NAME
	parent.add_child(root)
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Broken hand-laid landing, aligned along its original posts. Jagged foot
	# boards lie against sand; an open span separates them from the sea posts.
	for i in 4:
		for side in [-1, 1]:
			var x := float(side)*0.82
			var z := -0.64 + float(i)*1.20
			var at := _at(x,z)
			var floor_y: float = terrain_height.call(at)
			var tall := [0.81,0.51,0.31,0.19][i] as float
			tall += (0.08 if side < 0 else -0.055) * (1.0 + float(i)*0.36)
			var top := Vector3(at.x + 0.065*sin(float(i+side)*2.1), maxf(floor_y + 0.29,tall),at.y)
			var foot := Vector3(at.x, floor_y - 0.19, at.y)
			_beam(out, foot, top, 0.18 if i < 2 else 0.145, 0.17, TIMBER, 2.3+float(i+side))
			if i > 0:
				# Waterline darkening is a short partially wet tie, not a painted band.
				var wrap := top.lerp(foot, 0.28)
				var axis := (top-foot).normalized()
				for j in 3:
					var height := 0.023*float(j)
					_beam(out, wrap + axis*height, wrap + axis*(height+0.013), 0.21, 0.204,
						ROPE.darkened(0.20), 0.0)

	for i in 7:
		var z := -1.72 + float(i) * 0.235
		var left := _ground_point(_at(-0.72,z), terrain_height, 0.055 + float(i)*0.010)
		var right := _ground_point(_at(0.77 - 0.032*float(i),z + sin(float(i)*2.0)*0.055),
			terrain_height, 0.15 + float(i)*0.020)
		_beam(out,left,right,0.201,0.082,TIMBER.lerp(END_GRAIN,0.38 + 0.26*sin(float(i)*2.9)),float(i)*0.64)

	# Two ruined braces connect normal load-bearing posts, but no plank crosses
	# the open broken span: the silhouette can't be mistaken for a usable pier.
	_beam(out, _point(-0.83, -0.6, 0.51), _point(-0.88, 0.83, 0.25), 0.13, 0.10, SHADE, 0.4)
	_beam(out, _point(0.77, -0.51, 0.41), _point(0.66, 0.85, 0.07), 0.125, 0.11, TIMBER, 2.1)
	_beam(out, _point(-0.83, 1.77, 0.13), _point(0.79, 1.83, 0.05), 0.09, 0.10, SHADE, 4.1)
	_strand(out, _point(-0.90,-0.65,0.64), _point(-0.90,0.53,0.36), 0.13)

	# Old painted mooring bollard and a low driftwood rack, offset from the landing.
	var bollard := _ground_point(_at(-2.44,-1.80), terrain_height, 0.0)
	_beam(out,bollard-Vector3.UP*0.13,bollard+Vector3.UP*0.83,0.166,0.185,PAINT,5.1)
	_beam(out,bollard+Vector3.UP*0.62-Vector3(0.22,0,0),bollard+Vector3.UP*0.62+Vector3(0.22,0,0),
		0.093,0.098,PAINT.lightened(0.12),0.3)
	for i in 3:
		var p := _ground_point(_at(1.95 + float(i)*0.29,-1.97 - float(i)*0.48),terrain_height,0.04)
		var q := _ground_point(_at(2.44 - float(i)*0.10,-3.18 - float(i)*0.21),terrain_height,0.08)
		_beam(out,p,q,0.07,0.095,END_GRAIN.darkened(0.08*float(i)),2.9*float(i))

	# A broken pair of spars closer to the district approach leads the eye downhill.
	var drift := Vector2(44.33,48.91)
	_beam(out,_ground_point(drift,terrain_height,0.08),
		_ground_point(drift+Vector2(1.23,0.68),terrain_height,0.17),0.17,0.18,END_GRAIN,1.6)
	_beam(out,_ground_point(drift+Vector2(0.24,0.51),terrain_height,0.04),
		_ground_point(drift+Vector2(1.07,0.85),terrain_height,0.09),0.089,0.08,SHADE,0.5)

	# Uneven muted sandstone and small shells pick out the wash rather than
	# forming a periodic trim or a loot-marker pattern.
	for i in 16:
		var f := float(i)
		var side := -1.0 if i % 4 < 2 else 1.0
		var p := _at(side*(1.55 + 0.31*float(i%5)) + 0.29*sin(f*2.7), -0.62 + 2.4*sin(f*3.93))
		var size := 0.10 + 0.29 * pow(absf(sin(f*1.72)), 2.0)
		var color := Color("#a49b88").lerp(Color("#888f84"), 0.46 + 0.44*sin(f*2.19))
		_stone(out, _ground_point(p,terrain_height,-size*0.06), size, color, f*1.4)
	for i in 6:
		var shell_at := _at(2.35 + sin(float(i)*2.71)*0.61, -0.47 + cos(float(i)*3.11)*0.88)
		_stone(out,_ground_point(shell_at,terrain_height,0.007),0.065 + 0.009*float(i%3),
			Color("#c2ae93").lerp(Color("#d4c3a9"),float(i%4)/3.0),float(i)*3.4)

	out.generate_normals()
	out.index()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.93
	material.metallic_specular = 0.19
	out.set_material(material)
	var mesh := MeshInstance3D.new()
	mesh.name = &"RuinedLandingAndWash"
	mesh.mesh = out.commit()
	root.add_child(mesh)

static func _at(x: float, z: float) -> Vector2:
	return SHORE + ACROSS * x + ALONG * z

static func _point(x: float, z: float, y: float) -> Vector3:
	var p := _at(x,z)
	return Vector3(p.x,y,p.y)

static func _ground_point(p: Vector2, height: Callable, above: float) -> Vector3:
	return Vector3(p.x, float(height.call(p)) + above, p.y)

static func _strand(out: SurfaceTool, a: Vector3, b: Vector3, sag: float) -> void:
	var previous := a
	for i in range(1, 9):
		var t := float(i)/8.0
		var next := a.lerp(b,t) - Vector3.UP * sin(PI*t)*sag
		_beam(out,previous,next,0.028,0.027,ROPE,0.0)
		previous = next

static func _beam(out: SurfaceTool, a: Vector3, b: Vector3,
		width: float, depth: float, color: Color, seed: float) -> void:
	var axis := (b-a).normalized()
	var frame := Vector3.UP if absf(axis.y) < 0.94 else Vector3.RIGHT
	var u := axis.cross(frame).normalized()
	var v := axis.cross(u).normalized()
	var start := PackedVector3Array()
	var middle := PackedVector3Array()
	var finish := PackedVector3Array()
	for i in 6:
		var t := TAU*float(i)/6.0 + 0.22
		var edge := u*cos(t)*width*0.68 + v*sin(t)*depth*0.64
		start.append(a + edge)
		middle.append(a.lerp(b,0.47+0.06*sin(float(i)*1.8+seed)) + edge*(1.0+0.06*sin(float(i)*3.0+seed)))
		finish.append(b + edge*(0.89 + 0.11*sin(float(i)*2.23+seed))
			+ axis*minf(0.06,a.distance_to(b)*0.15)*sin(float(i)*1.77+seed))
	for i in 6:
		var j := (i+1)%6
		var tint := color.lerp(SHADE,0.17+0.12*sin(float(i)*2.5+seed))
		var edge_color := tint.lerp(END_GRAIN,0.12)
		_tri(out,start[i],middle[i],start[j],tint,tint,tint)
		_tri(out,middle[i],middle[j],start[j],tint,edge_color,tint)
		_tri(out,middle[i],finish[i],middle[j],tint,edge_color,tint)
		_tri(out,finish[i],finish[j],middle[j],edge_color,edge_color,tint)
		_tri(out,a,start[i],start[j],tint,tint,tint)
		_tri(out,b,finish[j],finish[i],edge_color,edge_color,edge_color)

static func _stone(out: SurfaceTool, at: Vector3, size: float, color: Color, phase: float) -> void:
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	for i in 7:
		var theta := TAU * float(i)/7.0 + phase
		var v := Vector3(cos(theta),0.0,sin(theta))
		low.append(at + v*size*(0.84+0.14*cos(float(i)*2.5+phase)))
		high.append(at + v*size*(0.55+0.19*sin(float(i)*2.9+phase))
			+ Vector3.UP*size*(0.38+0.14*cos(float(i)*2.4)))
	var cap := at + Vector3(size*0.06,size*0.55,0.0)
	for i in 7:
		var j := (i+1)%7
		var shade := color.darkened(0.17)
		_tri(out,low[i],low[j],high[i],shade,shade,color)
		_tri(out,high[i],low[j],high[j],color,shade,color)
		_tri(out,high[i],high[j],cap,color,color,color.lightened(0.10))

static func _tri(out: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		ca: Color, cb: Color, cc: Color) -> void:
	out.set_color(ca)
	out.add_vertex(a)
	out.set_color(cb)
	out.add_vertex(b)
	out.set_color(cc)
	out.add_vertex(c)
