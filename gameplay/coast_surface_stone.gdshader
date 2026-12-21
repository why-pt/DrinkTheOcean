shader_type spatial;
render_mode cull_disabled;

// Drop-in for coast_surface_stone: preserve painted mesh colors and lighting normals.
uniform vec4 pigment : source_color = vec4(1.0);
uniform bool vertex_tint = false;
uniform bool coastal_finish = false;
uniform float water_surface_y = -0.245;

varying vec3 world_p;

float pebble_hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float earthy_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(pebble_hash(i), pebble_hash(i + vec3(1,0,0)), f.x),
		    mix(pebble_hash(i + vec3(0,1,0)), pebble_hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(pebble_hash(i + vec3(0,0,1)), pebble_hash(i + vec3(1,0,1)), f.x),
		    mix(pebble_hash(i + vec3(0,1,1)), pebble_hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}

void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base = vertex_tint ? COLOR.rgb : pigment.rgb;
	float footprint = max(length(dFdx(world_p)), length(dFdy(world_p)));
	// Bedrock coloring spans several polygon faces, independent of tessellation.
	vec3 q = world_p * vec3(1.0, 0.81, 1.0);
	float weather = earthy_noise(q * 2.26 + vec3(11.0, 2.0, 7.0));
	float mass = earthy_noise(q * 3.65 + vec3(5.0, 21.0, 4.0));
	float chips = earthy_noise(q * 10.1 + vec3(1.0, 15.0, 3.0));
	float detail = 1.0 - smoothstep(0.013, 0.065, footprint);

	// Oblique beds break into lenses rather than wrapping each rock in rings.
	float bed = dot(q, vec3(3.2, 10.6, -2.7)) + (weather - 0.5) * 2.8;
	float seam = abs(sin(bed));
	float fracture = smoothstep(0.31, 0.76, mass * 0.82 + chips * 0.18);
	float bed_fade = 1.0 - smoothstep(0.23, 1.4, fwidth(bed));
	float dark_vein = (1.0 - smoothstep(0.038, 0.245, seam)) * fracture * bed_fade;
	float mineral_edge = smoothstep(0.13, 0.29, seam)
		* (1.0 - smoothstep(0.29, 0.58, seam)) * fracture * bed_fade;

	// Sparse weathered recesses, about a hand wide, with only a weak pigment cue.
	// Anisotropic density gives pits a slightly elongated shape across the bedding.
	vec3 erosion_q = vec3(q.x + q.y * 0.23, q.y - q.z * 0.17, q.z);
	float erosion = earthy_noise(erosion_q * vec3(8.9, 12.4, 8.9) + vec3(6, 12, 21));
	float erosion_fade = 1.0 - smoothstep(0.012, 0.065, footprint);
	float pit_shape = (1.0 - smoothstep(0.16, 0.35, erosion))
		* smoothstep(0.25, 0.64, mass);
	float pit = pit_shape * erosion_fade;
	// Surface-gradient bump in view space, no tangent/UV requirement. Apply to the
	// smooth incoming normal; keep silhouettes and avoid exaggerated grazing relief.
	float relief = -pit_shape * 0.007;
	vec3 grad_x = cross(dFdy(VERTEX), NORMAL);
	vec3 grad_y = cross(NORMAL, dFdx(VERTEX));
	float area = dot(dFdx(VERTEX), grad_x);
	vec3 gradient = grad_x * dFdx(relief) + grad_y * dFdy(relief);
	vec3 slope = gradient * sign(area) / max(abs(area), 0.00000001);
	float slope_len = length(slope);
	NORMAL = normalize(NORMAL - slope * erosion_fade * smoothstep(0.28, 0.60, abs(dot(NORMAL, VIEW))) * min(1.0, 0.16 / max(slope_len, 0.0001)));

	float wet = 0.0;
	if (coastal_finish) {
		float ragged = (chips - 0.5) * 0.072;
		wet = 1.0 - smoothstep(0.025, 0.245, world_p.y - water_surface_y + ragged);
	}
	float block = smoothstep(0.23, 0.77, weather);
	vec3 old_mineral = mix(vec3(0.90, 0.96, 0.99), vec3(1.12, 1.065, 0.94), block);
	float finish = 1.0 + (mass - 0.5) * 0.19
		+ (chips - 0.5) * 0.095 * detail - pit * 0.115
		- dark_vein * 0.17 + mineral_edge * 0.095;
	ALBEDO = base * old_mineral * finish * mix(vec3(1.0), vec3(0.67, 0.74, 0.74), wet * 0.76);
	ROUGHNESS = clamp(0.82 + (weather - 0.5)*0.13 + dark_vein*0.058 - mineral_edge*0.084 - wet*0.24, 0.55,0.96);
	SPECULAR = 0.23 + wet*0.10;
}
