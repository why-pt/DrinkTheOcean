shader_type spatial;
render_mode cull_back, unshaded, fog_disabled;

uniform float tide = -0.29;
uniform sampler2D terrain_distance: filter_linear, repeat_disable;
uniform vec2 terrain_min = vec2(-24.0, -14.0);
uniform vec2 terrain_max = vec2(24.0, 22.0);
uniform vec3 wet_sand : source_color = vec3(0.66, 0.81, 0.68);
uniform vec3 lagoon : source_color = vec3(0.13, 0.70, 0.71);
uniform vec3 ocean : source_color = vec3(0.265, 0.475, 0.655);
uniform vec3 sky_reflection : source_color = vec3(0.754, 0.844, 0.900);
uniform vec3 foam_color : source_color = vec3(1.0, 0.965, 0.855);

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

void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// A narrow animated line fades rather than becoming a blurred stripe when undersampled.
float thin_light(float signal, float half_width) {
	float gradient = max(fwidth(signal), 0.0008);
	float coverage = 1.0 - smoothstep(half_width, half_width + gradient, abs(signal));
	return coverage * (1.0 - smoothstep(half_width, half_width * 5.0, gradient));
}

// Matches the authored default game sun at rotation_degrees=(-60,-35,0).
uniform vec3 harbor_sun_direction = vec3(-0.287, 0.866, 0.410);
uniform vec3 high_sky_color : source_color = vec3(0.27, 0.57, 0.78);
uniform vec3 sunlight_color : source_color = vec3(1.0, 0.895, 0.745);
uniform float water_daylight = 1.0;
uniform float solar_glint = 1.0;

// Recover the local outward direction from the existing sampled distance.
// No extra reads; stable fallback for pixels looking along a cliff/silhouette.
vec2 shore_out_gradient(vec2 dx, vec2 dy, float distance_field) {
	float det = dx.x * dy.y - dx.y * dy.x;
	float sx = dFdx(distance_field);
	float sy = dFdy(distance_field);
	float inverse_det = sign(det) / max(abs(det), 0.0000001);
	vec2 grad = vec2(dy.y * sx - dx.y * sy, dx.x * sy - dy.x * sx) * inverse_det;
	return grad * inversesqrt(max(dot(grad, grad), 0.035));
}

void fragment() {
	vec2 p = world_p.xz;
	float t = TIME;
	vec3 delta = CAMERA_POSITION_WORLD - world_p;
	float distance_to_view = length(delta);
	vec3 view = delta / max(0.001, distance_to_view);

	// Open-world field sampling and shore level are deliberately unchanged.
	vec2 within = clamp(p, terrain_min, terrain_max);
	vec2 field_uv = (within - terrain_min) / (terrain_max - terrain_min);
	float shore_sdf = (texture(terrain_distance, field_uv).r - 0.5) * 48.0 + length(p - within);
	float coast = shore_sdf + (tide + 0.045) / 0.31;
	vec2 footprint_x = dFdx(p);
	vec2 footprint_y = dFdy(p);
	float footprint = max(length(footprint_x), length(footprint_y));
	vec2 shore_out = shore_out_gradient(footprint_x, footprint_y, shore_sdf);
	float near_detail = 1.0 - smoothstep(0.040, 0.18, footprint);
	float mid_detail = 1.0 - smoothstep(0.070, 0.40, footprint);
	float roll = noise2(p * 0.41 + vec2(t * 0.105, -t * 0.081));
	float spread = noise2(p * 0.79 + vec2(-t * 0.069, -t * 0.087));
	float lace = noise2(p * 2.64 + vec2(-t * 0.11, t * 0.16));
	float flecks = noise2(p * 5.3 + vec2(-t * 0.14, 0.075 * t));
	float depth = max(0.0, coast);

	// Distinct offshore groundswell, cross-chop and local shoaling: world distances
	// are deliberately different (12 m, 4 m and ~1.5 m) rather than synced ripples.
	vec2 swell_dir = vec2(0.515, -0.857);
	vec2 cross_dir = vec2(-0.334, -0.943);
	vec2 chop_dir = vec2(0.955, 0.297);
	float phase_a = dot(p, swell_dir) * 0.535 + t * 0.67 + roll * 1.65;
	float phase_b = dot(p, cross_dir) * 1.51 + t * 1.18 + spread * 2.45;
	float phase_c = dot(p, chop_dir) * 2.72 - t * 1.31 + roll * 1.79 + lace * 1.41;
	float distance_falloff = 1.0 - smoothstep(25.0, 100.0, distance_to_view);
	float far_keep = mix(0.45, 1.0, mid_detail);
	float cross_filter = 1.0 - smoothstep(0.47, 1.55, fwidth(phase_b));
	float chop_filter = 1.0 - smoothstep(0.35, 1.10, fwidth(phase_c));
	vec2 swell_slope = swell_dir * cos(phase_a) * mix(0.069, 0.125, roll);
	swell_slope += cross_dir * cos(phase_b) * cross_filter * (0.023 + spread * 0.061);
	swell_slope += chop_dir * cos(phase_c) * chop_filter * lace * 0.043;

	// Near shore the crests curve parallel to the shoreline and run inward as
	// the depth-based phase advances; waves themselves never move geometry/fish.
	float shoal_phase = depth * 4.12 + t * 1.86 + spread * 1.92;
	float shoal_filter = 1.0 - smoothstep(0.41, 1.36, fwidth(shoal_phase));
	float shallow_packets = smoothstep(0.20, 0.69, depth) * (1.0 - smoothstep(1.70, 5.2, depth));
	float facing = mix(0.43, 1.0, abs(dot(shore_out, swell_dir)));
	vec2 shoreline_slope = shore_out * cos(shoal_phase) * 0.118 * facing * shoal_filter;
	vec2 slope = mix(swell_slope, shoreline_slope + swell_slope * 0.34, shallow_packets);
	slope *= distance_falloff * far_keep;

	vec2 da = vec2(0.902, 0.432);
	vec2 db = vec2(-0.287, 0.958);
	float pa = dot(p, da) * 7.30 + t * 1.73 + roll * 4.33 + lace * 1.08;
	float pb = dot(p, db) * 11.35 - t * 2.27 + spread * 4.17;
	float wave_aa = 1.0 - smoothstep(0.26, 1.16, max(fwidth(pa), fwidth(pb)));
	vec2 capillary = (da * cos(pa) * 0.057 + db * cos(pb) * 0.030)
		* wave_aa * near_detail * mix(0.31, 0.94, spread);
	vec3 n = normalize(vec3(-slope.x - capillary.x, 1.0, -slope.y - capillary.y));
	float shelf = smoothstep(0.0, 2.04, depth);
	vec3 color = mix(wet_sand, lagoon, shelf);
	float far_water = 1.0 - exp(-depth * 0.065);
	color = mix(color, ocean, far_water * smoothstep(0.94, 4.4, depth));
	float trough = mix(sin(phase_a) * 0.65 + sin(phase_b) * 0.35, sin(shoal_phase), shallow_packets * 0.66) * spread * distance_falloff;
	color += vec3(0.016, 0.043, 0.050) * mix(.26,1.0,water_daylight) * trough * smoothstep(0.13, 1.6, depth);

	// Diffuse texture only: wind-combed patches stretched along a shared current
	// with different lengths in sheltered and exposed areas. No new wave normals,
	// white foam, or highlights; fragments fade before they become sub-pixel.
	vec2 flow = vec2(0.826, 0.564);
	vec2 flow_cross = vec2(-flow.y, flow.x);
	vec2 grain_uv = vec2(dot(p, flow) * 0.72, dot(p, flow_cross) * 2.96);
	grain_uv += vec2(-t * 0.32 + roll * 0.55, t * 0.058 + spread * 0.63);
	float grain = noise2(grain_uv);
	float sample_fade = 1.0 - smoothstep(0.21, 0.62, max(fwidth(grain_uv.x), fwidth(grain_uv.y)));
	float surface_band = smoothstep(0.36, 1.45, depth) * (1.0 - smoothstep(11.0, 29.0, distance_to_view));
	float texture_mix = sample_fade * surface_band * mix(0.46, 1.0, spread);
	float swept = smoothstep(0.36, 0.77, grain) - 0.44;
	float breaks = (lace - 0.5) * (0.32 + 0.34 * flecks);
	color += (vec3(0.027, 0.056, 0.069) * swept + vec3(0.019, 0.037, 0.045) * breaks) * texture_mix * mix(.20,1.0,water_daylight);
	// Dim bottom caustics: maintain silhouettes of fish and ray on the opaque sea.
	vec2 uv = p * 3.18 + vec2(t * 0.122, -t * 0.091);
	vec2 bend = vec2(roll - 0.5, spread - 0.5) * 1.61;
	float ray_a = noise2(uv + bend);
	float ray_b = noise2(vec2(-uv.y, uv.x) * 1.13 + 13.2 - bend.yx);
	float bed_fade = smoothstep(0.07, 0.38, depth) * (1.0 - smoothstep(1.04, 4.03, depth));
	float caustic = thin_light(ray_a - ray_b, 0.013) * bed_fade * near_detail;
	color = mix(color, mix(lagoon, vec3(0.81, 0.90, 0.75), water_daylight), caustic * mix(0.048, 0.126, flecks));

	// Reflection looks along -view reflected about the small wave facets. It matches
	// sky grade, not scene color. Low-angle facets reflect more than steep views.
	vec3 reflected_ray = reflect(-view, n);
	float reflection_y = max(0.0, reflected_ray.y);
	vec3 sky_sample = mix(sky_reflection, high_sky_color, smoothstep(0.0, 0.68, reflection_y));
	float horizon_face = pow(1.0 - clamp(dot(view, n), 0.0, 1.0), 4.0);
	float reflection_gain = mix(0.035, 0.44, horizon_face) * mix(0.45, 1.0, shelf);
	color = mix(color, sky_sample, reflection_gain);
	vec3 sun = normalize(harbor_sun_direction);
	vec3 half_vector = normalize(view + sun);
	float aligned = max(0.0, dot(n, half_vector));
	float source = pow(aligned, 16.0) * 0.079;
	float spark = pow(aligned, 79.0) * 0.24 * mix(0.42, 0.92, spread);
	float capillary_crest = 0.60 * sin(pa) + 0.40 * sin(pb);
	spark += pow(aligned, 120.0) * smoothstep(0.51, 0.83, capillary_crest)
		* smoothstep(0.40, 0.72, flecks * 0.68 + lace * 0.32) * wave_aa * 0.67;
	float glint = min(0.64, (source + spark) * (0.25 + 0.75 * near_detail) * distance_falloff);
	// A soft, broken sky reflection catches middle-distance crests before aerial haze.
	float sky_facets = smoothstep(0.02, 0.24, max(0.0, -dot(slope, view.xz)));
	sky_facets *= mix(0.4, 1.0, spread) * mid_detail * distance_falloff;
	color = mix(color, mix(sky_sample, sunlight_color, 0.21*solar_glint), sky_facets * horizon_face * 0.126);
	color = mix(color, sunlight_color, glint*solar_glint);

	// Wash fronts oscillate around the true tidal line. A visible incoming crest
	// moves coastward; the returning film stays thin and broken. No far-field foam.
	float pulse_a = 0.5 + 0.5 * sin(t * 1.39 + roll * 3.15 + spread * 1.57);
	float pulse_b = 0.5 + 0.5 * sin(t * 1.39 + roll * 3.15 + spread * 1.57 - 1.55);
	float irregularity = (lace - 0.5) * 0.079 + (roll - 0.5) * 0.086;
	float front = coast - (0.184 - 0.145 * pulse_a) + irregularity;
	float retreat = coast - (0.278 + 0.119 * pulse_b) + irregularity * 1.36;
	float aa = max(fwidth(front), 0.008);
	float foam_width = mix(0.028, 0.082, lace);
	float pocket = smoothstep(0.27, 0.71, lace * 0.67 + flecks * 0.33);
	float front_band = 1.0 - smoothstep(foam_width * 0.51, foam_width + aa, abs(front));
	float outer_flecks = smoothstep(0.42, 0.82, flecks)
		* (1.0 - smoothstep(0.011, 0.037 + aa, abs(retreat)));
	float film = near_detail * (1.0 - smoothstep(0.075, 0.220, abs(front)))
		* pocket * mix(0.34, 1.0, pulse_a);
	color = mix(color, mix(foam_color, vec3(0.77, 0.87, 0.81), water_daylight), film * 0.15);
	float foam = near_detail * (front_band * mix(0.20, 0.86, pocket) * mix(0.61, 1.0, pulse_a)
		+ outer_flecks * mix(0.14, 0.40, pulse_b));
	float view_grazing = pow(1.0 - abs(view.y), 3.0);
	float haze = 1.0 - exp(-max(distance_to_view - 7.0, 0.0) * 0.050);
	color = mix(color, sky_reflection, clamp(view_grazing * (0.058 + 0.94 * haze), 0.0, 0.988));
	// Atmospheric fade follows the observer, never an axis-aligned world boundary.
	float ocean_edge = smoothstep(110.0, 560.0, length(delta.xz));
	color = mix(color, sky_reflection, ocean_edge * 0.99);
	color = mix(color, foam_color, clamp(foam, 0.0, 0.91));
	ALBEDO = color;
}
