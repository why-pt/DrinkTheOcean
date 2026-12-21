shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Keep the palette per roof strip: set this to the existing coral/cream/gold.
// All shading is local; repeated neighbouring awning stripes line up.
uniform vec3 base_color : source_color = vec3(0.82, 0.39, 0.27);
uniform float weathering : hint_range(0.0, 1.0, 0.01) = 0.46;
uniform bool stitched_edges = true;
uniform float strip_half_width : hint_range(0.02, 0.6, 0.001) = 0.1045;
varying vec3 canvas_pos;
varying vec3 canvas_normal;
varying vec3 origin;

float cell(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * 0.1031);
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 w = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(cell(i), cell(i + vec2(1.0, 0.0)), w.x),
		mix(cell(i + vec2(0.0, 1.0)), cell(i + vec2(1.0)), w.x), w.y);
}

float yarn(float angular_phase, float softness) {
	float fade = 1.0 - smoothstep(0.27, 1.45, fwidth(angular_phase));
	return pow(0.5 + 0.5 * cos(angular_phase), softness) * fade;
}

void vertex() {
	canvas_pos = VERTEX;
	canvas_normal = NORMAL;
	origin = MODEL_MATRIX[3].xyz;
}

void fragment() {
	vec3 n = abs(normalize(canvas_normal));
	// Box strips are long in local Z on the roof. Select the corresponding
	// physical face coordinates for the ordinary boxed valance when desired.
	vec2 p = n.y >= n.x && n.y >= n.z ? canvas_pos.xz : (n.z >= n.x ? canvas_pos.xy : canvas_pos.zy);
	float seed = cell(floor(origin.xz * 11.0));
	float grain_x = p.x * 1260.0;
	float grain_y = p.y * 1190.0;
	float warp = yarn(grain_x, 3.9);
	float weft = yarn(grain_y + sin(grain_x * 0.5) * 0.20, 3.8);
	float interlock = warp - weft;
	float macro = noise2(p * vec2(15.0, 3.2) + vec2(seed * 1.7, 4.0));
	float soft_bands = noise2(p * vec2(7.5, 6.0) + vec2(11.0, seed * 1.1));
	float bleached = smoothstep(0.28, 0.83, macro * 0.48 + soft_bands * 0.52);
	float fade_amount = weathering * (0.057 + bleached * 0.11) * (0.7 + 0.3 * n.y);
	float seam = 0.0;
	float stitches = 0.0;
	if (stitched_edges && n.y > 0.8) {
		float offset = abs(abs(canvas_pos.x) - max(strip_half_width - 0.011, 0.001));
		float edge_aa = fwidth(canvas_pos.x);
		float seam_visibility = 1.0 - smoothstep(0.0035, 0.012, edge_aa);
		seam = (1.0 - smoothstep(0.0025, 0.0065 + edge_aa, offset)) * seam_visibility;
		float thread_line = 1.0 - smoothstep(0.001, 0.0023 + edge_aa, offset);
		stitches = thread_line * yarn(canvas_pos.z * 225.0, 2.5) * seam_visibility;
	}
	// A neutral sun tint warms muted cloth without turning the gold/cream/coral into pastels.
	vec3 sun_cloth = mix(base_color, vec3(0.90, 0.82, 0.69), fade_amount);
	vec3 thread_tone = mix(sun_cloth, vec3(0.94, 0.85, 0.74), 0.29);
	ALBEDO = mix(sun_cloth * (0.97 + soft_bands * 0.065 + interlock * 0.029 - seam * 0.056),
		thread_tone, stitches * 0.45);
	ROUGHNESS = clamp(0.87 + bleached * weathering * 0.09 + weft * 0.018, 0.0, 1.0);
	SPECULAR = 0.11;
}
