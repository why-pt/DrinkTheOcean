shader_type spatial;

// Intended for the existing navy inset, NOT for the pale wave/pennant geometry
// or Label3D text. Existing dimensions, approach and silhouette remain unchanged.
uniform vec4 paint_color : source_color = vec4(0.204, 0.329, 0.388, 1.0);
uniform vec4 exposed_wood : source_color = vec4(0.49, 0.35, 0.24, 1.0);
uniform vec3 board_center = vec3(0.0);
uniform float board_yaw = -0.29;
uniform vec2 board_half_size = vec2(0.42, 0.125);
varying vec3 world_p;

float hash21(vec2 cell) {
	vec3 v = fract(vec3(cell.xyx) * 0.1031);
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float noise2(vec2 uv) {
	vec2 cell = floor(uv);
	vec2 f = fract(uv);
	vec2 w = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(cell), hash21(cell + vec2(1.0, 0.0)), w.x),
		mix(hash21(cell + vec2(0.0, 1.0)), hash21(cell + vec2(1.0, 1.0)), w.x),
		w.y);
}

float resolved(float footprint, float frequency) {
	return 1.0 - smoothstep(0.24, 0.72, footprint * frequency);
}

void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 p = world_p - board_center;
	vec2 plane = vec2(dot(p.xz, vec2(cos(board_yaw), -sin(board_yaw))), p.y);
	float footprint = max(length(dFdx(plane)), length(dFdy(plane)));
	vec2 safe_half = max(board_half_size, vec2(0.01));
	vec2 rim_margin = safe_half - abs(plane);
	float margin = min(rim_margin.x, rim_margin.y);
	float roll = noise2(plane * vec2(5.1, 21.0) + vec2(18.2, 4.7));
	float glaze = noise2(plane * vec2(4.0, 7.3) + vec2(7.5, 28.1));
	float grain = noise2(plane * vec2(31.0, 84.0) + vec2(12.3, 5.2));
	float wear_map = noise2(plane * vec2(38.0, 47.0) + vec2(6.7, 17.1));
	float rim = 1.0 - smoothstep(0.006, 0.029, margin + 0.006 * (wear_map - 0.5));
	float chip = rim * smoothstep(0.60, 0.87, wear_map) * resolved(footprint, 47.0);
	float waterline = (1.0 - smoothstep(0.024, 0.061, rim_margin.y)) * step(plane.y, 0.0);

	// Keep the central field legible: only a few percent of luminance change.
	float glaze_value = (glaze - 0.5) * 0.047
		+ (roll - 0.5) * 0.038 * resolved(footprint, 21.0)
		+ (grain - 0.5) * 0.038 * resolved(footprint, 84.0)
		+ rim * 0.048 * (0.25 + 0.75 * glaze) + waterline * 0.019;
	vec3 color = paint_color.rgb * (1.0 + glaze_value);
	ALBEDO = mix(color, exposed_wood.rgb, chip * 0.50);
	ROUGHNESS = clamp(0.65 + chip * 0.18 + (glaze - 0.5) * 0.075 + rim * 0.058, 0.57, 0.87);
	SPECULAR = 0.25;
}
