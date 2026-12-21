shader_type spatial;
// Same deformer and opaque-water depth masking as the current ray.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float water_cover = 1.0;
uniform float phase = 0.0;
varying vec3 world_p;
varying vec2 anatomy;

void vertex() {
	anatomy = VERTEX.xz;
	float wing = smoothstep(0.055, 0.45, abs(VERTEX.x)) * (1.0 - smoothstep(0.14, 0.33, VERTEX.z));
	float cycle = sin(phase * 2.85 - abs(VERTEX.x) * 5.85);
	VERTEX.z += (0.044 * cycle) * wing;
	VERTEX.x *= 1.0 - wing * (0.055 + 0.053 * cycle);
	VERTEX.x += smoothstep(0.24, 0.72, VERTEX.z) * 0.025 * sin(phase * 1.80 + VERTEX.z * 7.3);
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 sight = normalize(CAMERA_POSITION_WORLD - world_p);
	float d = distance(CAMERA_POSITION_WORLD, world_p);
	float readable = smoothstep(0.085, 0.36, abs(sight.y));
	float distance_fade = 1.0 - smoothstep(12.0, 25.0, d);
	float core = smoothstep(0.10, 0.50, COLOR.r);
	float near_detail = 1.0 - smoothstep(2.4, 6.0, d);
	float head = (1.0 - smoothstep(0.13, 0.32, length((anatomy + vec2(0.0, 0.18)) * vec2(1.7, 0.9))));
	float band_shape = (anatomy.y + abs(anatomy.x) * 0.46) * 59.0;
	float band = sin(band_shape + sin(anatomy.x * 24.0) * 0.52);
	band *= 1.0 - smoothstep(0.30, 1.6, fwidth(band_shape));
	float ripple = sin(world_p.x * 6.1 + world_p.z * 5.7 + phase * 1.58);
	vec3 wing = vec3(0.23, 0.43, 0.46);
	vec3 back = vec3(0.135, 0.335, 0.375);
	ALBEDO = mix(wing, back, core * 0.72 + head * 0.18) * (1.0 + band * near_detail * 0.049);
	float density = 0.75 + core * 0.44 + head * 0.068 + band * near_detail * 0.035;
	ALPHA = 0.51 * clamp(water_cover, 0.0, 1.0) * readable * distance_fade * density * (0.96 + 0.04 * ripple);
}
