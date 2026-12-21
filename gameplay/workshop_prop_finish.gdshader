shader_type spatial;
render_mode cull_disabled;
uniform vec4 pigment : source_color = vec4(0.61, 0.38, 0.21, 1.0);
uniform bool vertex_tint = false;
uniform int preset : hint_range(0, 3) = 0; // 0 oiled wood, 1 dark varnish, 2 patinated metal, 3 rope
uniform vec3 grain_axis = vec3(1.0, 0.0, 0.0);
uniform float detail_scale : hint_range(0.5, 2.0) = 1.0;
varying vec3 object_pos;
varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1067));
	p += dot(p, p.yx + 19.19);
	return fract((p.x + p.y) * p.x);
}

float surface_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	object_pos = VERTEX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base = vertex_tint ? COLOR.rgb : pigment.rgb;
	vec3 axis = normalize(length(grain_axis) > 0.001 ? grain_axis : vec3(1.0, 0.0, 0.0));
	vec3 side = normalize(cross(axis, abs(axis.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(axis, side);
	vec2 uv = vec2(dot(object_pos, axis), dot(object_pos, side) + dot(object_pos, up) * 0.57) * detail_scale;
	float footprint = max(length(dFdx(world_pos)), length(dFdy(world_pos))) * detail_scale;
	float near_detail = 1.0 - smoothstep(0.007, 0.025, footprint);
	float body = surface_noise(uv * vec2(4.0, 8.0) + vec2(2.0, 5.0));
	float finish = 1.0;
	float gloss = 0.65;
	float metal = 0.0;

	if (preset == 2) {
		float oxide = smoothstep(0.50, 0.80, body);
		float brush = surface_noise(uv * vec2(4.0, 65.0)) - 0.5;
		finish += (body - 0.5) * 0.17 - oxide * 0.17 + brush * near_detail * 0.050;
		base *= mix(vec3(1.0), vec3(1.08, 0.91, 0.75), oxide * 0.40);
		gloss = mix(0.49, 0.77, oxide);
		metal = mix(0.45, 0.18, oxide);
	} else if (preset == 3) {
		float wrap = 0.5 + 0.5 * sin((uv.x + uv.y * 0.27) * 108.0);
		float bands = smoothstep(0.53, 0.87, wrap) * (1.0 - smoothstep(0.016, 0.042, footprint));
		float fibers = surface_noise(uv * vec2(110.0, 21.0)) - 0.5;
		finish += (body - 0.5) * 0.13 - bands * 0.15 + fibers * near_detail * 0.061;
		gloss = 0.87;
	} else {
		float waviness = surface_noise(uv * vec2(5.5, 9.0)) - 0.5;
		float grain = surface_noise(vec2(uv.x * 4.1, (uv.y + waviness * 0.030) * 32.0));
		float long_veins = smoothstep(0.52, 0.86, grain);
		long_veins *= 1.0 - smoothstep(0.019, 0.048, footprint);
		float fibers = surface_noise(uv * vec2(14.0, 108.0)) - 0.5;
		finish += (body - 0.5) * 0.18 - long_veins * (preset == 1 ? 0.14 : 0.21) + fibers * near_detail * 0.045;
		gloss = (preset == 1 ? 0.46 : 0.66) + (body - 0.5) * 0.10;
	}
	ALBEDO = base * finish;
	ROUGHNESS = clamp(gloss, 0.33, 0.95);
	METALLIC = metal;
	SPECULAR = 0.23;
}
