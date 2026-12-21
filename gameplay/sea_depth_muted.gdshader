shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never, shadows_disabled;
uniform float water_surface_y = -0.245;
varying float submergence;
varying float distance_to_view;
void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float depth_at_root = water_surface_y - (world.y - UV.y);
	float grown = smoothstep(0.055, 0.47, depth_at_root);
	float bent = smoothstep(0.0, 0.29, UV.y) * grown;
	float phase = TIME * 1.15 + UV.x + world.x * 0.09;
	world.y = water_surface_y + 0.003;
	world.x += UV.y * 0.28 + sin(phase) * bent * 0.040;
	world.z += -UV.y * 0.31 + cos(phase * 0.93 + 0.8) * bent * 0.026;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	submergence = depth_at_root;
	distance_to_view = length(world - CAMERA_POSITION_WORLD);
}
void fragment() {
	float depth_fade = smoothstep(0.45, 1.0, submergence);
	vec3 submerged = mix(COLOR.rgb, vec3(0.32, 0.48, 0.43), 0.30 + depth_fade * 0.31);
	ALBEDO = submerged;
	float grazing = smoothstep(0.19, 0.53, abs(dot(VIEW, normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz))));
	ALPHA = 0.23 * smoothstep(0.05, 0.36, submergence) * (1.0 - depth_fade * 0.7)
		* (1.0 - smoothstep(6.7, 12.5, distance_to_view)) * mix(0.47, 1.0, grazing);
}
