extends RefCounted
## Thin cosmetic route finish for Living Isle. Existing OpenTrails still owns
## the long ribbons; this module connects their fork ends and survey approaches.
const Map = preload("res://gameplay/open_map.gd")
const ROOT_NAME := &"IsleRouteFinish"
const LIFT := 0.025
const TRAIL := Color("#b79b70")
const SAMPLE := 0.235
const TIDE_WORST := Map.TIDE_FULL + 0.12

static func populate(parent: Node3D, terrain_height: Callable, include_landmark_spurs := true) -> Node3D:
	var old := parent.get_node_or_null(NodePath(ROOT_NAME)) as Node3D
	if is_instance_valid(old):
		return old
	var atlas := Node3D.new()
	atlas.name = ROOT_NAME
	parent.add_child(atlas)
	var surface := _sand_finish()
	_fork(atlas, surface, terrain_height, &"NorthNeckJunction", Vector2(-7.09,34.34),
		[Vector2(-7.23,31.9), Vector2(-9.45,35.05), Vector2(-5.28,36.57)])
	_fork(atlas, surface, terrain_height, &"BasinJunction", Vector2(-0.15,49.0),
		[Vector2(-0.68,46.75), Vector2(-0.10,51.42), Vector2(2.40,48.51)])
	if include_landmark_spurs:
		_spur(atlas, surface, terrain_height, &"WestSurveyApproach",
			[Vector2(-31.66,47.87), Vector2(-32.02,48.09), Vector2(-30.45,49.32),
			Vector2(-28.36,49.88), Vector2(-27.20,50.60)], 0.75)
		_spur(atlas, surface, terrain_height, &"BasinCampApproach",
			[Vector2(0.52,49.04), Vector2(1.59,49.74), Vector2(2.86,50.55), Vector2(3.96,51.56)], 0.80)
		_spur(atlas, surface, terrain_height, &"EastSurveyApproach",
			[Vector2(35.62,45.68), Vector2(36.04,46.01), Vector2(37.24,46.72),
			Vector2(38.45,47.73), Vector2(39.08,48.55)], 0.72)
		# Approach from the south of the existing float shed, stopping short
		# of the wreck's reserved X49–55/Z50.2–54.7 art footprint.
		_spur(atlas, surface, terrain_height, &"FarBayWreckOverlook",
			[Vector2(36.88,46.47), Vector2(38.52,45.59), Vector2(41.55,45.77),
			Vector2(44.2,46.83), Vector2(46.1,48.10), Vector2(47.20,49.24)], 0.75)
		_spur(atlas, surface, terrain_height, &"NorthSurveyApproach",
			[Vector2(-8.14,99.45), Vector2(-8.05,100.10), Vector2(-7.03,101.22),
			Vector2(-5.97,102.00), Vector2(-5.05,102.61)], 0.76)
	return atlas

static func _fork(parent: Node3D, finish: Material, ground: Callable, title: StringName,
		center: Vector2, downstream: Array[Vector2]) -> void:
	const SIDES := 43
	var rings: Array[PackedVector2Array] = []
	var values: Array[PackedFloat32Array] = []
	for tier in 8:
		var ring := PackedVector2Array()
		var opacity := PackedFloat32Array()
		var step := float(tier) / 7.0
		for i in SIDES:
			var angle := TAU * float(i) / float(SIDES)
			var radial := Vector2(cos(angle), sin(angle))
			var reach := 0.61
			for dest in downstream:
				var arm := dest - center
				var along := radial.dot(arm.normalized())
				reach = maxf(reach, 0.58 + (arm.length() - 0.58) * pow(maxf(0.0, along), 27.0))
			var edge := 1.0 + 0.06 * sin(angle * 5.0 + center.y) + 0.036 * cos(angle * 9.0)
			ring.append(center + radial * reach * step * edge)
			opacity.append(0.29 * (1.0 - smoothstep(0.37, 1.0, step)))
		rings.append(ring)
		values.append(opacity)
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_smooth_group(0)
	for tier in range(7):
		for i in SIDES:
			var j := (i + 1) % SIDES
			var a := rings[tier][i]
			var b := rings[tier + 1][i]
			var c := rings[tier + 1][j]
			if tier > 0:
				_triangle(mesh, ground, a, rings[tier][j], c, values[tier][i], values[tier][j], values[tier+1][j])
			_triangle(mesh, ground, a, c, b, values[tier][i], values[tier+1][j], values[tier+1][i])
	_place(parent, title, mesh, finish)

static func _spur(parent: Node3D, finish: Material, ground: Callable, title: StringName,
		anchors: Array[Vector2], width: float) -> void:
	var points := PackedVector2Array()
	for i in range(anchors.size() - 1):
		var a := anchors[i]
		var b := anchors[i + 1]
		var pre := anchors[maxi(i - 1, 0)]
		var post := anchors[mini(i + 2, anchors.size() - 1)]
		var count := maxi(2, ceili(a.distance_to(b) / SAMPLE))
		for j in count:
			points.append(a.cubic_interpolate(b, pre, post, float(j) / count))
	points.append(anchors.back())
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_smooth_group(0)
	var last := PackedVector2Array()
	var previous_opacity := PackedFloat32Array()
	for i in points.size():
		var tangent := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var cross := Vector2(-tangent.y, tangent.x)
		var t := float(i) / float(points.size() - 1)
		var taper := smoothstep(0.0, 0.17, t) * (1.0 - smoothstep(0.77, 1.0, t))
		var row := PackedVector2Array()
		var opacity := PackedFloat32Array()
		for side: float in [-0.5, -0.29, 0.0, 0.29, 0.5]:
			var jitter := 0.057 * absf(side) * sin(float(i) * 1.93 + side * 4.0)
			row.append(points[i] + cross * (side + jitter) * width * lerpf(0.50, 1.0, taper))
			opacity.append((1.0 - smoothstep(0.18, 0.50, absf(side))) * taper * 0.51)
		if not last.is_empty():
			for j in 4:
				_triangle(mesh, ground, last[j], row[j], last[j+1], previous_opacity[j], opacity[j], previous_opacity[j+1])
				_triangle(mesh, ground, last[j+1], row[j], row[j+1], previous_opacity[j+1], opacity[j], opacity[j+1])
		last = row
		previous_opacity = opacity
	_place(parent, title, mesh, finish)

static func _triangle(mesh: SurfaceTool, ground: Callable, a: Vector2, b: Vector2, c: Vector2,
		alpha_a: float, alpha_b: float, alpha_c: float) -> void:
	# All overlays remain optional. If a custom map moves the waterline, skip the
	# corresponding polygon instead of drawing a path through inaccessible terrain.
	if not (Map.walkable(a, TIDE_WORST) and Map.walkable(b, TIDE_WORST) and Map.walkable(c, TIDE_WORST)):
		return
	_vert(mesh, ground, a, alpha_a)
	_vert(mesh, ground, b, alpha_b)
	_vert(mesh, ground, c, alpha_c)

static func _vert(mesh: SurfaceTool, ground: Callable, p: Vector2, alpha: float) -> void:
	var y := float(ground.call(p)) if ground.is_valid() else Map.ground_y(p)
	var color := TRAIL
	color.a = alpha
	mesh.set_color(color)
	mesh.add_vertex(Vector3(p.x, y + LIFT, p.y))

static func _place(parent: Node3D, title: StringName, mesh: SurfaceTool, finish: Material) -> void:
	var data := mesh.commit_to_arrays()
	if data.is_empty() or data[Mesh.ARRAY_VERTEX] == null or data[Mesh.ARRAY_VERTEX].is_empty():
		return
	mesh.index()
	mesh.generate_normals()
	var instance := MeshInstance3D.new()
	instance.name = title
	instance.mesh = mesh.commit()
	instance.material_override = finish
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)

static func _sand_finish() -> ShaderMaterial:
	var shade := Shader.new()
	shade.code = """
shader_type spatial;
render_mode cull_disabled, depth_draw_never;
varying vec3 world_p;

float finish_hash(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * 0.1031);
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}
float silt(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 w = f * f * (3.0 - 2.0 * f);
	return mix(mix(finish_hash(i), finish_hash(i + vec2(1,0)), w.x),
		mix(finish_hash(i + vec2(0,1)), finish_hash(i + vec2(1,1)), w.x), w.y);
}
void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = world_p.xz;
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float coarse = silt(p * 0.86);
	float grain = (silt(p * 11.6) - 0.5) * (1.0 - smoothstep(0.04,0.12,footprint));
	float crumble = silt(p * 2.82 + vec2(coarse * 1.67, -coarse * 0.63));
	ALBEDO = COLOR.rgb * (0.86 + coarse * 0.20 + grain * 0.10);
	ROUGHNESS = 0.94;
	SPECULAR = 0.12;
	ALPHA = COLOR.a * mix(0.79, 1.0, crumble);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shade
	material.render_priority = 1
	return material
