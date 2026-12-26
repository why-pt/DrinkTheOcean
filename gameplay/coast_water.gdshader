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

// Attenuate a moving wave before it shrinks below one screen pixel. The
// underlying phase remains in island space, not in camera space.
float wave_filter(float phase) {
	return 1.0 - smoothstep(0.33, 1.49, fwidth(phase));
}

// Signed slope of a rounded, slightly asymmetric wave profile. The crest has
// a steeper face than the trough; its color and normal use the same phase.
float wave_slope(float phase, float phase_height, float sharpness) {
	return cos(phase) * (1.0 + sharpness * phase_height);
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
	float near_detail = 1.0 - smoothstep(0.045, 0.25, footprint);
	float mid_detail = 1.0 - smoothstep(0.13, 0.70, footprint);
	// This is an optical wave field on the existing opaque plane, NOT a new
	// sea elevation. Preserve the precise shoreline, fish pigments and boats.
	vec2 swell_dir = vec2(0.515, -0.857);
	vec2 cross_dir = vec2(-0.334, -0.943);
	vec2 chop_dir = vec2(0.955, 0.297);
	// Slow wind packets travel with the swell. Elongated noise across the
	// crests breaks the repeating bands without a screen-sized texture.
	vec2 swell_across = vec2(-swell_dir.y, swell_dir.x);
	vec2 group_uv = vec2(dot(p, swell_dir) * 0.12, dot(p, swell_across) * 0.16);
	float roll = noise2(group_uv - vec2(t * 0.09, t * 0.022));
	float spread = noise2(p * 0.54 - cross_dir * t * 0.19);
	float lace = noise2(p * 2.19 - swell_dir * t * 0.37);
	float flecks = noise2(p * 4.7 - chop_dir * t * 0.54);
	float depth = max(0.0, coast);

	// Offshore swell (10.3 m) and intersecting shorter waves (3.8 m, 1.9 m).
	// k*x - w*t gives actual directional phase travel, not a standing pulse.
	float phase_a = dot(p, swell_dir) * 0.61 - t * 0.92 + roll * 2.75;
	float phase_b = dot(p, cross_dir) * 1.66 - t * 1.63 + spread * 1.08 + roll * 0.45;
	float phase_c = dot(p, chop_dir) * 3.26 - t * 2.05 + roll * 0.94 + lace * 0.48;
	float distance_falloff = 1.0 - smoothstep(45.0, 270.0, distance_to_view);
	float swell_filter = wave_filter(phase_a);
	float cross_filter = wave_filter(phase_b);
	float chop_filter = wave_filter(phase_c);
	float crest_a = sin(phase_a);
	float crest_b = sin(phase_b);
	float crest_c = sin(phase_c);
	vec2 swell_slope = swell_dir * wave_slope(phase_a, crest_a, 0.38) * mix(0.115, 0.196, roll) * swell_filter;
	swell_slope += cross_dir * wave_slope(phase_b, crest_b, 0.27) * cross_filter * mix(0.048, 0.097, spread);
	swell_slope += chop_dir * wave_slope(phase_c, crest_c, 0.18) * chop_filter * mix(0.016, 0.047, lace);

	// Shoaling crests bend along the curved coast. coast = 0 at the *current*
	// tide/drawdown level. The '+ t' term propagates crests toward coast=0 at
	// about 0.45 m/s before warp. Cross-swell fades only in the shallow zone.
	float shoal_phase = depth * 4.34 + t * 1.95 + roll * 1.68 + spread * 0.84;
	float shoal_crest = sin(shoal_phase);
	float shoal_filter = wave_filter(shoal_phase);
	float shallow_packets = smoothstep(0.04, 0.40, depth) * (1.0 - smoothstep(3.1, 6.7, depth));
	float facing = mix(0.56, 1.0, abs(dot(shore_out, swell_dir)));
	vec2 shoreline_slope = shore_out * wave_slope(shoal_phase, shoal_crest, 0.56) * 0.230 * facing * shoal_filter;
	vec2 slope = mix(swell_slope, shoreline_slope + swell_slope * 0.30, shallow_packets);
	slope *= distance_falloff;

	vec2 da = vec2(0.902, 0.432);
	vec2 db = vec2(-0.287, 0.958);
	float pa = dot(p, da) * 10.1 - t * 2.38 + roll * 3.42 + lace * 1.08;
	float pb = dot(p, db) * 17.4 - t * 3.49 + spread * 3.11;
	float wave_aa = wave_filter(pa);
	float fine_aa = wave_filter(pb);
	vec2 capillary = (da * cos(pa) * wave_aa * 0.047 + db * cos(pb) * fine_aa * 0.023)
		* near_detail * mix(0.42, 0.98, spread);
	vec3 n = normalize(vec3(-slope.x - capillary.x, 1.0, -slope.y - capillary.y));
	float shelf = smoothstep(0.0, 2.04, depth);
	vec3 color = mix(wet_sand, lagoon, shelf);
	float far_water = 1.0 - exp(-depth * 0.065);
	color = mix(color, ocean, far_water * smoothstep(0.94, 4.4, depth));
	// The virtual relief is visible even from angles without direct sun glint.
	// Keep crest/trough tint subtle (not painted bands); sky and glint use the
	// same slopes for moving highlights. Filter the color at the same scale.
	float offshore_crest = crest_a * 0.69 * swell_filter + crest_b * 0.23 * cross_filter + crest_c * 0.08 * chop_filter;
	float wave_relief = mix(offshore_crest, shoal_crest * shoal_filter, shallow_packets * 0.81);
	float relief_strength = distance_falloff * smoothstep(0.05, 0.78, depth) * mix(0.55, 1.0, roll);
	color += vec3(0.026, 0.078, 0.087) * mix(0.28, 1.0, water_daylight) * wave_relief * relief_strength;

	// Reuse existing wave packets for fine surface color; no seventh noise
	// octave or screen/depth copy for this full-screen Compatibility material.
	float surface_band = smoothstep(0.36, 1.45, depth) * (1.0 - smoothstep(18.0, 43.0, distance_to_view));
	float texture_mix = near_detail * surface_band * mix(0.46, 1.0, spread);
	float swept = crest_c * chop_filter * 0.44;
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
	float reflection_gain = mix(0.047, 0.64, horizon_face) * mix(0.41, 1.0, shelf);
	color = mix(color, sky_sample, reflection_gain);
	vec3 sun = normalize(harbor_sun_direction);
	vec3 solar_half = view + sun;
	vec3 half_vector = solar_half / max(0.0001, length(solar_half));
	float aligned = max(0.0, dot(n, half_vector));
	float source = pow(aligned, 18.0) * 0.135;
	float spark = pow(aligned, 69.0) * 0.39 * mix(0.42, 0.92, spread);
	float capillary_crest = 0.60 * sin(pa) + 0.40 * sin(pb);
	spark += pow(aligned, 120.0) * smoothstep(0.51, 0.83, capillary_crest)
		* smoothstep(0.40, 0.72, flecks * 0.68 + lace * 0.32) * wave_aa * 0.67;
	float glint = min(0.58, (source + spark) * (0.42 + 0.58 * near_detail) * distance_falloff);
	// A soft, broken sky reflection catches middle-distance crests before aerial haze.
	float sky_facets = smoothstep(0.032, 0.245, max(0.0, -dot(slope, view.xz)));
	sky_facets *= mix(0.47, 1.0, spread) * mid_detail * distance_falloff;
	color = mix(color, mix(sky_sample, sunlight_color, 0.16*solar_glint), sky_facets * (0.08 + horizon_face * 0.25));
	color = mix(color, sunlight_color, glint*solar_glint);

	// True-edge wash + an incoming train of breaking crests. Foam follows the
	// same shoal phase as the normal, not a second independent clock. All masks
	// live seaward of coast=0, so a lower tide cannot paint the old dry shoreline.
	float reach = 0.5 + 0.5 * sin(t * 1.95 + roll * 1.68 + spread * 0.84 - 0.78);
	float irregularity = (lace - 0.5) * 0.065 + (roll - 0.5) * 0.053;
	float front = coast - (0.175 - 0.095 * reach) + irregularity;
	float aa = max(fwidth(front), 0.008);
	float foam_width = mix(0.030, 0.074, lace);
	float pocket = smoothstep(0.16, 0.78, lace * 0.73 + flecks * 0.27);
	float wet_gate = smoothstep(0.0, 0.036, coast);
	float edge_wash = 1.0 - smoothstep(0.34, 0.70, depth);
	float front_band = 1.0 - smoothstep(foam_width * 0.51, foam_width + aa, abs(front));
	float film = near_detail * (1.0 - smoothstep(0.075, 0.235, abs(front))) * pocket * mix(0.30, 0.86, reach);
	float breaking_zone = smoothstep(0.13, 0.38, depth) * (1.0 - smoothstep(1.55, 3.35, depth));
	// White curls crest near the shore; the broader greenish trail dissipates.
	float breaking = smoothstep(0.82, 0.975, shoal_crest) * shoal_filter;
	float ragged_crest = mix(0.10, 0.88, smoothstep(0.35, 0.72, mix(0.5, lace, near_detail) * 0.62 + roll * 0.38));
	float trailing = smoothstep(0.43, 0.93, sin(shoal_phase - 0.43)) * shoal_filter;
	float spume = smoothstep(0.51, 0.80, flecks) * shoal_filter * near_detail;
	float whitewater = breaking_zone * facing * (breaking * ragged_crest * 0.65 + trailing * spume * 0.16);
	float foam = wet_gate * (edge_wash * near_detail * front_band * mix(0.23, 0.74, pocket) * mix(0.58, 1.0, reach) + whitewater * mid_detail);
	color = mix(color, mix(foam_color, lagoon, 0.41), wet_gate * clamp(edge_wash * film * 0.21 + breaking_zone * trailing * 0.12, 0.0, 0.30));
	float view_grazing = pow(1.0 - abs(view.y), 3.0);
	float haze = 1.0 - exp(-max(distance_to_view - 15.0, 0.0) * 0.018);
	color = mix(color, sky_reflection, clamp(view_grazing * (0.066 + 0.91 * haze), 0.0, 0.981));
	// Atmospheric fade follows the observer, never an axis-aligned world boundary.
	float ocean_edge = smoothstep(110.0, 560.0, length(delta.xz));
	color = mix(color, sky_reflection, ocean_edge * 0.99);
	color = mix(color, foam_color, clamp(foam * mix(0.63, 1.0, water_daylight), 0.0, 0.82));
	ALBEDO = max(color, vec3(0.0));
}
