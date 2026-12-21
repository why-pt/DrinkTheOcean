shader_type spatial;

uniform vec3 hemp_color : source_color = vec3(0.80, 0.682, 0.502);
uniform vec3 crease_color : source_color = vec3(0.57, 0.45, 0.31);
uniform bool wrap_band = false;
uniform float axial_cycles_per_m : hint_range(4.0, 40.0) = 18.0;
varying vec3 local_pos;
varying vec3 world_pos;

float grain(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * 0.1031);
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

void vertex() {
	local_pos = VERTEX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Segment endpoints have separate local origins, so the longitudinal phase
	// follows the shared pier-world Z axis and remains unbroken at their joins.
	vec2 cross = wrap_band ? local_pos.xz : local_pos.yz;
	float angle = atan(cross.y, cross.x + 0.00001);
	float phase = wrap_band
		? angle * 29.0 - local_pos.y * 147.0
		: world_pos.z * (6.2831853 * axial_cycles_per_m) + angle * 3.0;
	// Avoid taking derivatives directly through atan's branch cut.
	float area = max(length(dFdx(cross)), length(dFdy(cross)));
	float phase_width = (wrap_band ? 29.0 : 3.0) * area / max(length(cross), 0.009);
	if (wrap_band) {
		phase_width += 147.0 * fwidth(local_pos.y);
	} else {
		phase_width += 6.2831853 * axial_cycles_per_m * fwidth(world_pos.z);
	}
	float fine_fade = 1.0 - smoothstep(0.35, 2.15, phase_width);
	float twill = sin(phase);
	float broad_ridge = (0.50 + 0.50 * twill) * fine_fade;
	float groove = smoothstep(0.55, 0.98, -twill) * fine_fade;
	float fiber_fade = 1.0 - smoothstep(0.18, 0.73, phase_width);
	float micro_phase = phase * 4.0 + (wrap_band ? angle * 7.0 : angle * -2.0);
	float micro = sin(micro_phase) * 0.026 * fiber_fade;
	float strands = grain(floor(vec2(world_pos.z * 83.0, (cos(angle) + sin(angle)) * 14.0))) - 0.5;
	float under = wrap_band ? 1.0 - smoothstep(-0.006, 0.006, local_pos.y)
		: 1.0 - smoothstep(-0.009, 0.005, local_pos.y);
	// Warm ambient color is retained; recesses feel pressed, not painted black.
	float recess = 0.33 * groove + under * 0.16;
	ALBEDO = mix(hemp_color, crease_color, recess) * (0.95 + 0.13 * broad_ridge + micro
		+ strands * 0.029 * fiber_fade);
	ROUGHNESS = clamp(0.84 + under * 0.065 - broad_ridge * 0.085, 0.72, 0.95);
	SPECULAR = 0.23;
}
