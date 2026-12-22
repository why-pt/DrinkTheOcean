extends Node3D
## An identity-local, non-interactive overlay. Set height_at before add_child().
## Callable expects and returns actual island coordinates, not arbitrary progress.

const Housing = preload("res://gameplay/isle_housing_layout.gd")
const TradeBase = preload("res://gameplay/trade_base_layout.gd")
const WestRing = preload("res://gameplay/isle_west_ring.gd")
const SouthTerrace = preload("res://gameplay/south_terrace_layout.gd")

var height_at := Callable()
@export var sand_middle := Color("#b79b70")
@export var sand_edge := Color("#ba9d75")

func _ready() -> void:
	rebuild()

func rebuild() -> void:
	for old in get_children():
		remove_child(old)
		old.queue_free()
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_smooth_group(0)
	# Public visitors and manual water deliveries have different lanes. The
	# original harbor circuit led to the removed stations; don't layer new trails over it.
	_ribbon(mesh,TradeBase.START_TO_SHORE,0.89,0.2)
	# Shares the short shore head with the entrance; never draw both strips coplanar.
	_ribbon(mesh,TradeBase.WATER_TO_TANK.slice(1),0.84,4.7)
	_ribbon(mesh,TradeBase.WATER_TO_MARKET,0.92,18.4)
	_ribbon(mesh,TradeBase.TANK_TO_WORKSHOP,0.78,5.1)
	_ribbon(mesh,TradeBase.WORKSHOP_TO_BEACON,0.72,8.94)
	_ribbon(mesh,TradeBase.ARRIVAL_TO_JUNCTION,0.97,1.65)
	_ribbon(mesh,TradeBase.PUBLIC_MARKET_SPUR,0.74,2.2)
	_ribbon(mesh,TradeBase.INLAND_SPUR,0.93,2.65)
	_ribbon(mesh,TradeBase.COVE_SPUR,0.66,3.0)
	# Continue from the existing hill route. The bend at (-2,10.8) skirts the
	# original solid terrace cores before the north-west neck.
	_ribbon(mesh, [Vector2(-0.02, 9.84), Vector2(-2, 10.8), Vector2(-4.65, 12.62),
		Vector2(-8, 14), Vector2(-8.6, 19), Vector2(-8, 25), Vector2(-7.23, 30.0),
		Vector2(-6.98, 34.05), Vector2(-2.44, 40.12), Vector2(-0.18, 48.68)], 1.21, 6.35)
	# A compact western spur and a sweeping eastern route branch separately.
	_ribbon(mesh, [Vector2(-7.34, 34.31), Vector2(-13.1, 36.0), Vector2(-19.1, 40.62),
		Vector2(-25.55, 45.1), Vector2(-31.70, 47.92)], 0.91, 8.3)
	_ribbon(mesh, [Vector2(-0.05, 48.85), Vector2(7.5, 47.6), Vector2(16.1, 46.49),
		Vector2(23.61, 43.76), Vector2(30.53, 44.06), Vector2(35.74, 45.78)], 1.02, 9.65)
	_ribbon(mesh, [Vector2(-0.13, 49.14), Vector2(-0.15, 56.0), Vector2(-2.35, 64.8),
		Vector2(-4.64, 73.27), Vector2(-5.71, 83.35), Vector2(-8.32, 92.15), Vector2(-8.09, 99.61)], 1.04, 13.4)
	# A wider common village street and narrower individual door approaches.
	var paths := Housing.routes()
	for i in paths.size():
		_ribbon(mesh, paths[i], 1.72 if i == 0 else .93, 16.4 + i*.79)
	# Residential connection branches off the through traffic on the village street.
	_ribbon(mesh,SouthTerrace.BRANCH,1.24,29.3)
	# West coast circuit and the two short rest-stop approaches join this same
	# batch: no new long-path surfaces, or overlapping physical terrain.
	var west := WestRing.paths()
	for i in west.size():
		_ribbon(mesh,west[i],1.29 if i==0 else .96,21.5 + float(i)*1.71)
	mesh.index()
	mesh.generate_normals()
	var shade := Shader.new()
	shade.code = """
shader_type spatial;
render_mode cull_disabled, depth_draw_never;
varying vec3 world_p;

float trail_hash(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * 0.1031);
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float trail_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 w = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(trail_hash(i), trail_hash(i + vec2(1.0, 0.0)), w.x),
		mix(trail_hash(i + vec2(0.0, 1.0)), trail_hash(i + vec2(1.0)), w.x), w.y);
}

void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float along = UV.x;
	float across = UV.y;
	vec2 ground = world_p.xz;
	float edge = smoothstep(0.19, 0.48, abs(across));
	float compact = 1.0 - smoothstep(0.11, 0.43, abs(across + (trail_noise(vec2(along * 0.42, 3.2)) - 0.5) * 0.10));
	// Metre-scale erosion and shorter sand deposits read from walking height,
	// without conspicuous prints, gravel sprites or hard drawn borders.
	float patch = trail_noise(ground * vec2(0.77, 0.92));
	float silt = trail_noise(vec2(along * 2.9, across * 4.65) + patch * 2.4);
	float shoulder = smoothstep(0.25, 0.82, trail_noise(ground * 3.3 - vec2(patch, 0.0)));
	float pixels = max(length(dFdx(ground)), length(dFdy(ground)));
	float meso = 1.0 - smoothstep(0.11, 0.37, pixels);
	float grain_weight = 1.0 - smoothstep(0.035, 0.085, pixels);
	float grain = trail_noise(ground * 14.0) - 0.5;
	vec2 gravel_uv = ground * 17.0;
	vec2 gravel_cell = floor(gravel_uv);
	vec2 gravel_center = vec2(trail_hash(gravel_cell), trail_hash(gravel_cell + vec2(3.2, 1.7))) * 0.54 + 0.23;
	float particle = length(fract(gravel_uv) - gravel_center);
	float speck = 1.0 - smoothstep(0.135, 0.235 + fwidth(particle), particle);
	speck *= grain_weight * smoothstep(0.51, 0.79, trail_hash(gravel_cell + vec2(9.4, 17.1)));
	vec3 ink = COLOR.rgb * mix(vec3(0.84, 0.82, 0.75), vec3(1.09, 1.065, 0.98), patch);
	ink *= 0.96 + (silt - 0.5) * 0.22 * meso + grain * grain_weight * 0.095;
	ink = mix(ink, COLOR.rgb * vec3(0.73, 0.71, 0.64), compact * mix(0.20, 0.41, 1.0 - patch));
	ink = mix(ink, COLOR.rgb * vec3(1.13, 1.08, 0.96), speck * (0.30 + edge * 0.38));
	ALBEDO = ink;
	ROUGHNESS = 0.96 - compact * 0.068;
	SPECULAR = 0.10;
	float crumble = mix(1.0, mix(0.42, 0.98, shoulder), edge * meso);
	ALPHA = COLOR.a * (1.0 + 0.25 * compact) * crumble;
}
"""
	var finish := ShaderMaterial.new()
	finish.shader = shade
	var ribbon := MeshInstance3D.new()
	ribbon.mesh = mesh.commit()
	ribbon.material_override = finish
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ribbon)

func _ribbon(out: SurfaceTool, anchors: Array[Vector2], width: float, phase: float) -> void:
	var centers := PackedVector2Array()
	for i in range(anchors.size() - 1):
		var before := anchors[maxi(i - 1, 0)]
		var from := anchors[i]
		var to := anchors[i + 1]
		var after := anchors[mini(i + 2, anchors.size() - 1)]
		var subdivisions := maxi(2, ceili(from.distance_to(to) / 0.20))
		for step in subdivisions:
			centers.append(from.cubic_interpolate(to, before, after, float(step) / subdivisions))
	centers.append(anchors.back())
	var last := PackedVector3Array()
	var last_colors := PackedColorArray()
	var last_uv := PackedVector2Array()
	var arc_length := 0.0
	for i in centers.size():
		if i > 0:
			arc_length += centers[i - 1].distance_to(centers[i])
		var left := centers[maxi(0, i - 1)]
		var right := centers[mini(centers.size() - 1, i + 1)]
		var cross := (right - left).normalized().orthogonal()
		var progress := float(i) / float(centers.size() - 1)
		var taper := lerpf(0.22, 1.0, smoothstep(0.0, 0.10, progress) * (1.0 - smoothstep(0.90, 1.0, progress)))
		var breadth := width * taper * (0.90 + 0.11 * sin(i * 0.42 + phase))
		var next := PackedVector3Array()
		var ink := PackedColorArray()
		var uv := PackedVector2Array()
		for side: float in [-0.5, -0.31, 0.0, 0.32, 0.5]:
			var edge_mix := smoothstep(0.20, 0.50, absf(side))
			var edge_noise := sin(i * 1.87 + side * 4.0 + phase) * breadth * edge_mix * 0.04
			var sample := centers[i] + cross * (side * breadth + edge_noise)
			var y := float(height_at.call(sample)) if height_at.is_valid() else 0.0
			next.append(Vector3(sample.x, y + 0.016, sample.y))
			var color := sand_middle.lerp(sand_edge, edge_mix)
			color = color.lerp(sand_edge, 0.05 + sin(i * 0.48 + phase) * 0.05)
			color.a = (1.0 - edge_mix) * 0.44 * smoothstep(0.28, 0.85, taper)
			ink.append(color)
			uv.append(Vector2(arc_length + phase * 9.0, side))
		if not last.is_empty():
			for j in 4:
				_v(out, last[j], last_colors[j], last_uv[j])
				_v(out, next[j], ink[j], uv[j])
				_v(out, last[j + 1], last_colors[j + 1], last_uv[j + 1])
				_v(out, last[j + 1], last_colors[j + 1], last_uv[j + 1])
				_v(out, next[j], ink[j], uv[j])
				_v(out, next[j + 1], ink[j + 1], uv[j + 1])
		last = next
		last_colors = ink
		last_uv = uv

func _v(out: SurfaceTool, p: Vector3, color: Color, uv: Vector2) -> void:
	out.set_color(color)
	out.set_uv(uv)
	out.add_vertex(p)
