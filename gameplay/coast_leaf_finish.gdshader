shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// RGB carries the original botanical pigment. UV y follows the blade,
// UV x runs margin-to-margin; UV2 y identifies shrub (1) versus grass (2).

uniform sampler2D microdetail : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 world_p;
varying float grass_selector;

void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	grass_selector = UV2.y;
}

void fragment() {
	float t = clamp(UV.y, 0.0, 1.0);
	float side = abs(UV.x - 0.5);
	float is_grass = step(1.5, grass_selector);
	float chart = t * 7.9 - side * 2.8 + sin(t * 16.0) * 0.065;
	float phase = abs(fract(chart + 0.5) - 0.5);
	float aa = max(fwidth(chart), 0.012);
	float veinlet = (1.0 - smoothstep(0.035, 0.035 + aa, phase))
		* (1.0 - smoothstep(0.13, 0.45, aa)) * (1.0 - is_grass);
	float longitudinal = UV.x * 7.0 + sin(t * 6.2) * 0.10;
	float strands_aa = fwidth(longitudinal);
	float strands = sin(longitudinal * 6.2831853) * is_grass
		* (1.0 - smoothstep(0.12, 0.49, strands_aa));
	float midrib = (1.0 - smoothstep(0.018, 0.049 + fwidth(side), side))
		* smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.80, 1.0, t));
	float variation = sin(dot(world_p, vec3(5.5, 3.1, 4.9))) * 0.52
		+ cos(dot(world_p, vec3(17.8, 8.3, -12.4))) * 0.25;
	vec3 leaf = COLOR.rgb * mix(vec3(0.88, 1.11, 0.89), vec3(0.87,1.08,0.83), is_grass);
	leaf = mix(leaf, vec3(0.49, 0.53, 0.24), smoothstep(0.75, 1.0, t) * mix(0.14,0.22,is_grass));
	leaf *= 0.95 + 0.10 * t + 0.057 * variation + 0.034 * strands;
	leaf += vec3(0.078, 0.112, 0.045) * midrib * 0.55
		+ vec3(0.049, 0.071, 0.026) * veinlet * mix(0.28, 0.49, t);
	if (!FRONT_FACING) {
		leaf *= vec3(0.93, 0.96, 0.92);
	}
	// Single shared linear-detail lookup. The new atlas is generated natively
	// at 6144px; chart stays fixed in leaf units (not extra repeats).
	vec2 chart_uv = vec2(UV.x * 0.161 + t*t*0.058, t * 0.221 + UV.x*t*0.036);
	chart_uv += world_p.xz * 0.027 + vec2(world_p.y*0.091, world_p.y*0.061);
	float relief = texture(microdetail, chart_uv).g - 0.5;
	float guard = 1.0 - smoothstep(0.016, 0.062, max(fwidth(t), fwidth(UV.x)));
	relief *= guard * mix(1.0,0.64,is_grass);

	ALBEDO = leaf * (1.0 + relief * 0.067);
	ROUGHNESS = 0.80 - 0.072 * midrib + variation * 0.046 + relief * 0.069;
	SPECULAR = 0.23;
}
