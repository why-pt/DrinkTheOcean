shader_type spatial;
// Pigment layer uses current opaque surface depth; never enable no_depth_test.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float coverage = 1.0;
uniform vec4 pigment : source_color = vec4(0.13, 0.39, 0.43, 0.62);
varying vec3 world_p;
varying vec2 anatomy;

void vertex() {
	anatomy = VERTEX.xz;
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 sight = normalize(CAMERA_POSITION_WORLD - world_p);
	float d = distance(CAMERA_POSITION_WORLD, world_p);
	float near_detail = 1.0 - smoothstep(2.4, 5.2, d);
	// At grazing angles, the sky reflection should overwhelm submerged colour.
	float tilt = smoothstep(0.09, 0.37, abs(sight.y));
	float fade = 1.0 - smoothstep(12.0, 24.0, d);
	float spine = 1.0 - smoothstep(0.005, 0.038, abs(anatomy.y) + abs(anatomy.x + 0.008) * 0.038);
	float flank = smoothstep(0.012, 0.048, abs(anatomy.y));
	float cross_band = sin(anatomy.x * 47.0 + anatomy.y * 19.0);
	float rib_phase = anatomy.x * 142.0 + anatomy.y * 88.0;
	float rib = sin(rib_phase) * (1.0 - smoothstep(0.36, 1.8, fwidth(rib_phase)));
	float detail = (cross_band * 0.052 + rib * 0.033) * near_detail;
	float gill = smoothstep(0.050, 0.064, anatomy.x) * (1.0 - smoothstep(0.064, 0.093, anatomy.x)) * spine;
	float overlap = sin(world_p.x * 5.7 + world_p.z * 6.1 + TIME * 1.38);
	ALBEDO = pigment.rgb * (0.94 + 0.14 * flank - 0.11 * detail - gill * near_detail * 0.055);
	float density = 0.87 + spine * 0.13 - flank * 0.13 + detail * 0.30;
	ALPHA = pigment.a * tilt * fade * clamp(coverage, 0.0, 1.0)
		* density * (0.96 + 0.04 * overlap);
}
