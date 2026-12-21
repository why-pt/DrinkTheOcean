shader_type spatial;
// Only the cylindrical side finish differs from the Surface Fidelity baseline.


uniform float tide = -0.46;
uniform vec3 sun_cured : source_color = vec3(0.52, 0.34, 0.23);
uniform vec3 waterlogged : source_color = vec3(0.34, 0.27, 0.20);
uniform vec3 tide_tint : source_color = vec3(0.40, 0.36, 0.24);

varying vec3 local_pos;
varying float world_y;
varying float post_variation;
varying float cap_normal;

float cell(vec2 key) {
	vec3 a = fract(vec3(key.xyx) * 0.1031);
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

void vertex() {
	local_pos = VERTEX;
	cap_normal = abs(NORMAL.y);
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	post_variation = cell(floor(MODEL_MATRIX[3].xz * 17.0));
}

void fragment() {
	float dy = world_y - tide;
	float wet = 1.0 - smoothstep(-0.02, 0.12, dy);
	// A soft stain sits just above the water; no hard outline or shoreline foam.
	float band = smoothstep(-0.05, 0.015, dy) * (1.0 - smoothstep(0.075, 0.21, dy));

	float radial = atan(local_pos.z, local_pos.x + 0.00001);
	float seed = post_variation * 6.2831853;
	float rough_wood = sin(radial * 5.0 + seed + sin(local_pos.y * 8.0) * 0.47);
	float wind_face = 0.5 + 0.5 * cos(radial - 1.26 + 0.36 * sin(seed));
	// Angular harmonics all use integer frequencies, so the cylindrical wrap has no seam.
	float checks = sin(radial * 12.0 + seed * 1.61 + sin(local_pos.y * 10.1 + seed) * 0.70);
	float checks_vis = 1.0 - smoothstep(0.55, 2.8,
		max(length(dFdx(local_pos.xz)), length(dFdy(local_pos.xz))) * 172.0);
	float veins_gate = smoothstep(-0.49, 0.48, rough_wood + 0.37 * sin(local_pos.y * 12.2 + seed * 1.15));
	float split = pow(0.5 + 0.5 * checks, 7.0) * veins_gate * checks_vis;
	float fiber_phase = radial * 49.0 + seed * 2.7 + sin(local_pos.y * 8.8 + seed) * 1.24;
	float angular_footprint = max(length(dFdx(local_pos.xz)), length(dFdy(local_pos.xz))) * 520.0;
	float anti_alias = 1.0 - smoothstep(0.26, 1.68, angular_footprint);
	float fine_grain = pow(sin(fiber_phase) * 0.5 + 0.5, 6.0) * anti_alias;
	float stain = clamp(band * (0.25 + 0.09 * sin(radial * 13.0 + post_variation * 5.0)), 0.0, 0.40);
	vec3 base = mix(sun_cured, waterlogged, wet);
	vec3 pigment = mix(base, tide_tint, stain);

	// Weathering follows height and side exposure, not dark periodic striping.
	float salt_height = dy - (rough_wood * 0.048 + sin(radial * 3.0 - seed) * 0.034);
	float tide_halo = smoothstep(0.08, 0.24, salt_height) * (1.0 - smoothstep(0.38, 0.62, salt_height));
	float salt = tide_halo * mix(0.34, 0.95, wind_face) * mix(0.66, 1.0, 0.5 + 0.5 * rough_wood);
	float dry_sun = smoothstep(0.32, 0.69, local_pos.y) * wind_face;
	float lamina = sin(local_pos.y * 11.6 + rough_wood * 1.09 + seed * 0.63) * 0.027;
	vec3 side_pigment = mix(pigment, vec3(0.68, 0.54, 0.37), salt * 0.34);
	side_pigment = mix(side_pigment, vec3(0.73, 0.54, 0.34), dry_sun * (0.10 + 0.10 * (1.0 - wet)));
	float side_gain = 0.92 + 0.092 * post_variation + lamina - split * (0.17 + wet * 0.025) - fine_grain * 0.060;
	float cap = smoothstep(0.52, 0.92, cap_normal);
	vec2 growth_center = vec2(0.014,-0.009) + vec2(post_variation-0.5,-post_variation+0.5)*0.041;
	vec2 cut_at = (local_pos.xz - growth_center) * vec2(0.94,1.10);
	float rings = length(cut_at) * 321.0 + 1.6 * sin(cut_at.x*32.0 + cut_at.y*19.0);
	float ring_vis = 1.0 - smoothstep(0.40,1.53,fwidth(rings));
	float ring_line = pow(sin(rings)*0.5+0.5, 5.0) * ring_vis;
	float broad_ring = (sin(rings * 0.49 - 0.36)*0.5 + 0.5) * 0.055;
	float end_gain = 1.15 + 0.073*post_variation - 0.147*ring_line - broad_ring;
	ALBEDO = mix(side_pigment * side_gain, pigment * end_gain, cap);
	float existing_roughness = mix(0.91, 0.57, wet);
	float existing_specular = mix(0.22, 0.32, wet);
	float side_roughness = clamp(existing_roughness + salt * 0.043 + split * 0.043 - (1.0 - wet) * dry_sun * 0.055, 0.53, 0.96);
	ROUGHNESS = mix(side_roughness, existing_roughness, cap);
	SPECULAR = existing_specular;
}
