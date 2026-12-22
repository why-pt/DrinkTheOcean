shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float spread : hint_range(0.2, 1.0) = 0.5;
uniform vec3 ink : source_color = vec3(1.0, 0.86, 0.53);

void vertex() {
	// Optical reflection, not a light source. Keep terrain depth-testing.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) / spread;
	float d = length(p);
	float halo = 1.0 - smoothstep(0.05, 0.95, d);
	float core = 1.0 - smoothstep(0.07, 0.27, d);
	float flare = (1.0-smoothstep(0.0, 0.13, min(abs(p.x),abs(p.y))))
		* (1.0 - smoothstep(0.17, 0.92, d));
	ALBEDO = mix(ink, vec3(1.0), core);
	ALPHA = clamp((core + halo*0.22 + flare*0.45)*strength, 0.0, 1.0);
}
