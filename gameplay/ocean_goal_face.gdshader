shader_type spatial;
// One enamel face: the backing, divider and all inks have identical depth.
uniform sampler2D fixed_ink : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D live_ink : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 sheet_size = vec2(1.17, 0.471);
varying vec2 sheet_uv;
varying float facing;

void vertex() {
	sheet_uv = VERTEX.xy / sheet_size * vec2(1.0, -1.0) + vec2(0.5);
	facing = NORMAL.z;
}

void fragment() {
	vec3 base = vec3(0.021, 0.078, 0.090);
	vec3 paint = base;
	float coverage = 0.0;
	if (facing > 0.9) {
		vec2 uv = sheet_uv;
		// Thin painted rule instead of a horizontal wood strip or text tile.
		float rule = (1.0 - smoothstep(0.003, 0.006, abs(uv.y - 0.387))) * smoothstep(0.05, 0.063, uv.x) * (1.0 - smoothstep(0.937,0.95,uv.x));
		paint = mix(paint, vec3(0.083, 0.282, 0.264), rule);
		// Small sun-stamp printed flat at the left of the title.
		float stamp = length((uv - vec2(0.105,0.199)) * vec2(sheet_size.x / sheet_size.y, 1.0));
		float trim = 1.0 - smoothstep(0.058,0.065,stamp);
		float core = 1.0 - smoothstep(0.043,0.048,stamp);
		paint = mix(paint, vec3(0.78,0.57,0.25), trim);
		paint = mix(paint, vec3(0.110,0.373,0.327), core);
		coverage = texture(fixed_ink, uv).r;
		vec3 letters = uv.y < 0.387 ? vec3(1.0,0.89,0.66) : vec3(0.81,0.99,0.91);
		if (uv.y >= 0.714 && uv.y <= 0.963) {
			float live = texture(live_ink, vec2(uv.x, (uv.y - 0.714) / 0.249)).r;
			coverage = max(coverage, live);
			letters = vec3(1.0,0.87,0.59);
		}
		paint = mix(paint, letters, coverage);
	}
	ALBEDO = paint;
	// Readable at the pier after sunset without a luminous billboard face.
	EMISSION = paint * (0.13 + 0.18 * coverage);
	ROUGHNESS = 0.94;
}
