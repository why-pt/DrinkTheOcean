shader_type spatial;
// Leave paint, floor, and inner cap two-sided. The delivered inner liner relies
// on it to close the bow from inside; this material never uses alpha.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 pigment : source_color = vec4(0.66, 0.43, 0.27, 1.0);
// 0=bare wood, 1=red hull paint, 2=cream trim, all on the original mesh batches.
uniform int finish_kind : hint_range(0, 2) = 0;
uniform vec3 exposed_timber : source_color = vec3(0.64, 0.46, 0.31);
uniform vec3 salt_chalk : source_color = vec3(0.83, 0.79, 0.66);
uniform float water_height_world = -0.245;
uniform float micro_normal_strength : hint_range(0.0, 1.0) = 0.56;

varying vec3 plank_p;
varying vec3 plank_n;
varying vec3 world_p;

float hash21(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * 0.1031);
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float value_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	vec2 w = local * local * (3.0 - 2.0 * local);
	return mix(
		mix(hash21(cell), hash21(cell + vec2(1.0, 0.0)), w.x),
		mix(hash21(cell + vec2(0.0, 1.0)), hash21(cell + vec2(1.0, 1.0)), w.x),
		w.y);
}

float detail_guard(vec2 uv, float limit) {
	float step_px = max(length(dFdx(uv)), length(dFdy(uv)));
	return 1.0 - smoothstep(limit * 0.40, limit, step_px);
}

void vertex() {
	plank_p = VERTEX;
	plank_n = NORMAL;
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 p = plank_p;
	vec3 face = normalize(plank_n);
	float top = abs(face.y);
	// The static skiff batches store geometry in boat-local coordinates. Floor
	// boards, rails, sides and oars use Z grain. Seat thwarts use crosswise X.
	float seat_z = min(min(abs(p.z + 0.53), abs(p.z - 0.16)), abs(p.z - 0.61));
	float is_seat = (1.0 - smoothstep(0.106, 0.126, seat_z))
		* smoothstep(0.161, 0.181, p.y) * (1.0 - smoothstep(0.224, 0.247, p.y))
		* (1.0 - smoothstep(0.394, 0.452, abs(p.x))) * smoothstep(0.45, 0.83, top);
	if (finish_kind == 1) {
		is_seat = 0.0;
	}
	float across_side = p.y * 1.21 + p.x * 0.18;
	vec2 long_plank = vec2(p.z, mix(across_side, p.x, smoothstep(0.34, 0.91, top)));
	vec2 cross_plank = vec2(p.x, p.z);
	vec2 board_uv = mix(long_plank, cross_plank, is_seat);
	float painted = float(finish_kind > 0);
	float white_trim = float(finish_kind == 2);

	// Soft latewood and short longitudinal scratches (both disappear gracefully
	// at distance). No regular sine stripe over all the boards.
	float knots = value_noise(board_uv * vec2(4.35, 18.0) + vec2(12.1, 18.3));
	vec2 streak_uv = board_uv * vec2(3.31, 56.0) + vec2(0.0, knots * 1.87);
	float streak = value_noise(streak_uv);
	float broad = value_noise(board_uv * vec2(2.45, 9.3) + vec2(0.0, knots * 0.57));
	float streak_mask = detail_guard(streak_uv, 0.62);
	vec2 fibre_uv = board_uv * vec2(17.0, 137.0) + vec2(2.3, knots * 4.1);
	float fibre = value_noise(fibre_uv);
	float fibre_mask = detail_guard(fibre_uv, 0.77);
	float pore = (fibre - 0.5) * fibre_mask;
	float lines = (streak - 0.5) * streak_mask;

	// Chalking happens preferentially on exposed edges of painted hull and trim.
	// Old failures remain filled by the textured inner cap, never cut-out alpha.
	float dry_grain = (broad - 0.5) * 0.17 + lines * mix(0.20, 0.137, painted) + pore * 0.074;
	vec3 color = pigment.rgb * (1.0 + dry_grain);
	float rail_side = smoothstep(0.24, 0.49, abs(p.x));
	float upper_edge = smoothstep(0.18, 0.36, p.y);
	float sun_wear = smoothstep(0.42, 0.81, top * 0.40 + upper_edge * 0.42 + rail_side * 0.18);
	float scrub = smoothstep(0.56, 0.82, knots * 0.43 + streak * 0.36 + broad * 0.21) * streak_mask;
	float paint_loss = painted * scrub * (0.27 + sun_wear * 0.64) * mix(0.44, 0.28, white_trim);
	vec3 revealed_wood = exposed_timber * (0.84 + streak * 0.31);
	color = mix(color, revealed_wood, paint_loss);
	color = mix(color, salt_chalk, painted * (0.027 + broad * 0.07) * sun_wear);

	// Keep the decorative salt band plausible if the caller drives it from the
	// existing render sea height. Wetting alters color/spec only, not buoyancy.
	float above = world_p.y - water_height_world;
	float damp = (1.0 - smoothstep(-0.027, 0.075, above)) * mix(0.83, 0.33, top);
	float salt_band = (1.0 - smoothstep(0.035, 0.133, abs(above - 0.084 + (broad - 0.5) * 0.040)))
		* smoothstep(0.36, 0.74, knots) * painted * (1.0 - top * 0.66);
	color = mix(color, salt_chalk, salt_band * 0.18);
	color *= 1.0 - damp * (0.095 + broad * 0.10);

	// Very shallow texture-gradient normals; broad hull facets and joinery are
	// unchanged. This works on the original batched faces without UV tangents.
	vec3 normal = normalize(NORMAL);
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 rx = cross(dpdy, normal);
	vec3 ry = cross(normal, dpdx);
	float determinant = dot(dpdx, rx);
	float height = (lines * 0.00133 + pore * 0.00052) * mix(1.0, 0.56, painted);
	vec3 bump = (rx * dFdx(height) + ry * dFdy(height))
		* sign(determinant) / max(abs(determinant), 0.000001);
	bump /= max(1.0, length(bump) * 7.5);
	NORMAL = normalize(normal - bump * micro_normal_strength);

	ALBEDO = color;
	ROUGHNESS = clamp(mix(0.81, 0.73, painted) + lines * 0.073 + sun_wear * 0.054 - damp * 0.115, 0.52, 0.91);
	SPECULAR = mix(0.23, 0.31, painted) + damp * 0.073;
}
