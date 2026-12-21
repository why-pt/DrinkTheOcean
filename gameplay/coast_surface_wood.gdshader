shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Keep existing CoastSurfaces.wood palette/axis layout. For an extra physically
// bounded contact edge pass set half_size to the actual BoxMesh size * 0.5.
// Set finish_kind=1 only on non-painted plates/riveted straps under the existing geometry.
uniform vec3 warm_color : source_color = vec3(0.72, 0.48, 0.28);
uniform vec3 faded_color : source_color = vec3(0.76, 0.64, 0.49);
uniform int grain_axis : hint_range(0, 2, 1) = 0;
uniform float age : hint_range(0.0, 1.0, 0.01) = 0.42;
uniform vec3 half_size = vec3(0.0);
uniform float salt_exposure : hint_range(0.0, 1.0, 0.01) = 0.48;
uniform sampler2D microdetail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform int finish_kind : hint_range(0, 1, 1) = 0;

varying vec3 piece_pos;
varying vec3 piece_face;
varying vec3 piece_origin;

float hash21(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * 0.1031);
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 w = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), w.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0)), w.x), w.y);
}

float antialiased_strand(float phase, float narrowness) {
	float footprint = fwidth(phase);
	float fine_visibility = 1.0 - smoothstep(0.25, 1.35, footprint);
	return pow(0.5 + 0.5 * sin(phase), narrowness) * fine_visibility;
}

vec3 across_axis(vec3 p) {
	return grain_axis == 1 ? p.yxz : (grain_axis == 2 ? p.zxy : p.xyz);
}

float edge_wear(vec3 p, vec3 face, vec3 half_extent, float wear_width) {
	if (min(half_extent.x, min(half_extent.y, half_extent.z)) <= 0.0001) {
		return 0.0;
	}
	vec3 edge = max(half_extent - abs(p), vec3(0.0));
	// Exclude the dominant face axis to avoid painting an entire flat face as an edge.
	float to_edge = face.x >= max(face.y, face.z) ? min(edge.y, edge.z)
		: (face.y >= face.z ? min(edge.x, edge.z) : min(edge.x, edge.y));
	float aa = max(fwidth(to_edge), 0.0002);
	float visible_edge = 1.0 - smoothstep(wear_width * 0.45, wear_width * 2.2, aa);
	return (1.0 - smoothstep(wear_width * 0.28, wear_width + aa, to_edge)) * visible_edge;
}

void vertex() {
	piece_pos = VERTEX;
	piece_face = abs(NORMAL);
	piece_origin = MODEL_MATRIX[3].xyz;
}

void fragment() {
	vec3 face = normalize(piece_face);
	vec3 pos = across_axis(piece_pos);
	vec3 timber_face = across_axis(face);
	float seed = hash21(floor(piece_origin.xz * 19.0 + piece_origin.y * 13.0));
	float across = pos.z * 0.90 + pos.y * 1.06;
	vec2 p = vec2(pos.x, across);
	vec2 coarse_p = p * vec2(1.25, 5.3) + vec2(seed * 34.0, seed * 5.0);
	float mottling = noise2(coarse_p);
	float cloud = noise2(coarse_p * 0.57 + vec2(6.7, -13.1));
	float weathered = smoothstep(0.30, 0.83, mottling * 0.54 + cloud * 0.46);
	float edge = edge_wear(piece_pos, face, half_size, mix(0.007, 0.015, age));
	float contact = edge * (0.25 + 0.75 * smoothstep(0.24, 0.81, mottling)) * (0.48 + 0.52 * age);

	if (finish_kind == 1) {
		vec2 metal_face = face.x >= max(face.y, face.z) ? piece_pos.yz :
			(face.y >= face.z ? piece_pos.xz : piece_pos.xy);
		float freckle = noise2(metal_face * 38.0 + seed * 9.0);
		float brushed_atlas = texture(microdetail, metal_face * vec2(0.61, 2.3) + seed).b - 0.5;
		float finish_edge = 1.0 - smoothstep(0.003, 0.016,
			max(length(dFdx(metal_face)), length(dFdy(metal_face))));
		float humidity = smoothstep(0.37, 0.78, cloud * 0.77 + freckle * 0.23) * salt_exposure;
		float oxide = humidity * (1.0 - contact * 0.60) * age;
		float brushing = antialiased_strand(metal_face.y * 1680.0 + mottling * 19.0, 5.7);
		vec3 tarnish = mix(warm_color, faded_color, 0.26 + 0.18 * weathered);
		ALBEDO = mix(tarnish * (0.94 + freckle * 0.11), faded_color, contact * 0.21)
			* (1.0 - oxide * 0.11 + 0.17 * brushed_atlas * finish_edge);
		METALLIC = clamp(0.70 + contact * 0.15 - oxide * 0.48, 0.0, 1.0);
		ROUGHNESS = clamp(0.44 + oxide * 0.29 - contact * 0.16 + brushing * 0.035 + brushed_atlas * 0.15 * finish_edge, 0.24, 0.84);
		SPECULAR = 0.45;
	} else {
		// Broad patches describe sun/salt; growth and pores use distinct frequencies
		// and break up locally rather than a repeating black striped pattern.
		float grain_warp = noise2(p * vec2(1.51, 8.0) + vec2(seed * 2.9, seed));
		float long_breaks = noise2(p * vec2(3.9, 15.0) + vec2(5.1, seed * 11.0));
		float coarse_phase = across * 69.0 + grain_warp * 8.1 + seed * 11.0;
		float close_phase = across * 362.0 + grain_warp * 18.0 + seed * 6.0;
		float micro_phase = across * 1320.0 + grain_warp * 27.0 + long_breaks * 2.15;
		float long_veins = antialiased_strand(coarse_phase, 4.1) * (0.45 + long_breaks * 0.55);
		float fine_fibre = antialiased_strand(close_phase, 5.5) * long_breaks;
		float pores = antialiased_strand(micro_phase, 6.9) * long_breaks;
		float fibres_p = across * 72.0 + grain_warp * 3.9 + seed * 17.0;
		float strand_noise = noise2(vec2(pos.x * 2.45 + seed * 6.0, fibres_p));
		float strand_visibility = 1.0 - smoothstep(0.23, 1.06, fwidth(fibres_p));
		float stray_strands = smoothstep(0.57, 0.96, strand_noise) * strand_visibility;
		float fade_tone = clamp(0.15 + seed * 0.26 + weathered * age * 0.23 + contact * 0.34, 0.0, 0.90);
		vec3 tone = mix(warm_color, faded_color, fade_tone);
		vec2 knot_space = p * vec2(1.81, 8.6);
		vec2 knot_id = floor(knot_space);
		float k = hash21(knot_id + seed * 24.0);
		vec2 knot_p = (fract(knot_space) - vec2(0.50 + (k - 0.5) * 0.36, 0.51)) * vec2(1.1, 1.65);
		float knot_radius = length(knot_p);
		float knot_local = (1.0 - smoothstep(0.04, 0.225, knot_radius)) * step(0.63, k);
		float knot_ink = knot_local * (0.32 + 0.68 * antialiased_strand(knot_radius * 111.0 + grain_warp, 3.2));
		float fine_atlas = texture(microdetail, vec2(pos.x * 0.47, across * 4.7) + seed).r - 0.5;
		float atlas_weight = 1.0 - smoothstep(0.003, 0.022, max(length(dFdx(p)), length(dFdy(p))));
		float face_gain = 0.93 + 0.10 * mottling + contact * 0.085 - 0.067 * long_veins - 0.052 * fine_fibre - 0.025 * pores - (0.079 + 0.023 * long_breaks) * stray_strands - knot_ink * 0.102 + fine_atlas * atlas_weight * 0.16;
		vec2 cut_at = pos.yz * vec2(1.12, 0.94) + vec2(seed - 0.46, 0.1) * 0.046;
		float end_ring = length(cut_at) * 219.0 + grain_warp * 1.5;
		float cut_gain = 0.84 + mottling * 0.085 + 0.065 * antialiased_strand(end_ring, 2.2) + contact * 0.06;
		float crosscut = smoothstep(0.45, 0.94, timber_face.x);
		float damp = (1.0 - smoothstep(0.09, 0.55, cloud)) * salt_exposure * 0.3;
		ALBEDO = tone * mix(face_gain, cut_gain, crosscut) * (1.0 - damp * 0.095);
		METALLIC = 0.0;
		ROUGHNESS = clamp(0.73 + age * weathered * 0.16 - damp * 0.08 - contact * 0.059
			+ crosscut * 0.065 + fine_fibre * 0.025 + fine_atlas * atlas_weight * 0.11 + knot_local * 0.045, 0.62, 0.95);
		SPECULAR = 0.24;
	}
}
