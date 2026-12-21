shader_type spatial;

uniform float wet : hint_range(0.0, 1.0) = 0.0;
uniform float water_surface_y = -0.245;
// Shared linear data atlas: G includes stochastic mineral-scale accents.
// The same imported mip chain serves dry/wet sand; no negative LOD bias.
uniform sampler2D microdetail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_coverage : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float grass_enabled : hint_range(0.0, 1.0) = 0.0;
uniform vec2 grass_min = vec2(-76.0, -20.0);
uniform vec2 grass_max = vec2(76.0, 138.0);
// Island-local art masks, not physical terrain or interaction rules.
uniform vec2 harbor_center = vec2(0.0, -0.80);
uniform vec2 harbor_half_extent = vec2(5.1, 2.45);
uniform vec3 dry_color : source_color = vec3(0.78, 0.62, 0.44);
uniform vec3 wet_color : source_color = vec3(0.61, 0.45, 0.30);
varying vec3 world_pos;

float cell(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * 0.1031);
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float smooth_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 s = f * f * (3.0 - 2.0 * f);
	return mix(mix(cell(i), cell(i + vec2(1.0, 0.0)), s.x),
		mix(cell(i + vec2(0.0, 1.0)), cell(i + vec2(1.0)), s.x), s.y);
}

float resolve_detail(float footprint, float frequency) {
	return 1.0 - smoothstep(0.24, 0.78, footprint * frequency);
}

// G's shared cloth basis has lattice terms at 216/256 cycles per tile
// with three harmonics. Four opposite quarter-cycle taps cancel the visible
// weave, including its carrier, while keeping the baked stochastic grains.
float mineral_atlas(vec2 uv) {
	const vec2 lattice_quarter = vec2(1.0 / 864.0, -1.0 / 1024.0);
	float a = texture(microdetail, uv - lattice_quarter * 1.5).g;
	float b = texture(microdetail, uv - lattice_quarter * 0.5).g;
	float c = texture(microdetail, uv + lattice_quarter * 0.5).g;
	float d = texture(microdetail, uv + lattice_quarter * 1.5).g;
	return (a + b + c + d) * 0.25 - 0.574;
}

// Older, more settled sand under the vegetation; the walkable paths stay warm.
float root_patch(vec2 p, vec2 center, vec2 scale) {
	float outline = (smooth_noise(p * 4.65) - 0.5) * 0.20;
	return 1.0 - smoothstep(0.18, 1.0, length((p - center) / scale) + outline);
}

// Several broken, tapered strands per small tuft. Direction is coherent over
// a few decimetres and then drifts: no uninterrupted brush lines on hillsides.
float straw_stroke(vec2 at, vec2 root, vec2 direction, float reach, float w, float antialias) {
	vec2 rel = at - root;
	float slide = dot(rel, direction) / reach;
	float span = abs(dot(rel, vec2(-direction.y, direction.x)) + 0.045 * slide * slide);
	float taper = mix(1.0, 0.26, clamp(slide, 0.0, 1.0));
	float cut = smoothstep(-antialias, antialias, slide * reach)
		* (1.0 - smoothstep(reach - antialias, reach + antialias, slide * reach));
	return (1.0 - smoothstep(max(0.0, w * taper - antialias), w * taper + antialias, span)) * cut;
}

vec2 grass_fibres(vec2 p, float footprint) {
	const float density = 16.0;
	// Unrelated offsets in X/Z break a regular lattice; the bend is much
	// shorter than a meadow patch and is flattened before it aliases.
	vec2 warp = vec2(smooth_noise(p * 7.3 + vec2(17.2, 8.7)),
		smooth_noise(p * 8.5 + vec2(-11.4, 5.3))) - 0.5;
	vec2 glyph = p * density + warp * 1.64;
	vec2 id = floor(glyph);
	vec2 at = fract(glyph) - 0.5;
	float choice = cell(id + vec2(8.13, 19.91));
	float shape = cell(id + vec2(36.8, -9.14));
	vec2 root = vec2(choice - 0.5, shape - 0.5) * 0.33;
	float heading = 0.25 + 2.45 * smooth_noise(p * 4.2 + vec2(9.3, -5.7)) + (choice - 0.5) * 2.05;
	vec2 lean = vec2(cos(heading), sin(heading));
	vec2 curl = vec2(cos(heading - 0.87), sin(heading - 0.87));
	vec2 fan = vec2(cos(heading + 0.70), sin(heading + 0.70));
	float aa = clamp(footprint * density * 0.52, 0.018, 0.115);
	float a = straw_stroke(at, root, lean, 0.15 + 0.16 * shape, 0.044, aa);
	float b = straw_stroke(at, root - lean * 0.015, curl, 0.14 + 0.13 * choice, 0.049, aa);
	float c = straw_stroke(at, root + lean * 0.033, fan, 0.11 + 0.16 * choice, 0.036, aa);
	float leaf = max(a, max(b * 0.80, c * 0.78));
	float shade = 1.0 - smoothstep(0.055, 0.20 + aa, length((at - root) * vec2(0.81, 1.08)));
	float fade = resolve_detail(footprint, density * 1.89);
	float local_fill = smoothstep(0.25, 0.60, smooth_noise(p * 7.2 + vec2(3.2, 9.7)));
	// Never paint a circular dark root shadow under empty cells.
	return vec2(leaf * smoothstep(0.06, 0.35, shape) * (0.50 + local_fill * 0.50),
		shade * leaf * 0.68) * fade;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz + world_pos.y * vec2(0.23, -0.17);
	float dist = length(VERTEX);
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float height_above_water = world_pos.y - water_surface_y;
	float edge_variation = (smooth_noise(p * 5.1) - 0.5) * 0.045;
	float dampness = wet * (1.0 - smoothstep(0.035, 0.24, height_above_water + edge_variation));

	vec2 wind = mat2(vec2(0.86, 0.51), vec2(-0.51, 0.86)) * p;
	float broad = smooth_noise(p * 1.65) - 0.5;
	float patch = smooth_noise(p * 3.2 + vec2(8.7, -13.6));
	float dry_weight = 1.0 - dampness;
	float upland = smoothstep(0.20, 1.16, world_pos.y) * dry_weight;
	float shelf = smooth_noise(p * 0.57 + vec2(10.3, 5.2));
	vec2 harbor_uv = (p - harbor_center) / max(harbor_half_extent, vec2(0.1));
	float harbor = (1.0 - smoothstep(0.30, 1.0,
		length(harbor_uv) + (shelf - 0.5) * 0.22)) * dry_weight * (1.0 - upland);
	vec3 ground_normal = normalize(cross(dFdx(world_pos), dFdy(world_pos)) + vec3(0.0, 0.0000001, 0.0));
	float erosion = smoothstep(0.015, 0.16, 1.0 - abs(ground_normal.y)) * upland;
	float grass_patches = smoothstep(0.56, 0.83, shelf + (patch - 0.5) * 0.28)
		* upland * (1.0 - 0.74 * erosion);
	// Short windblown patches replace globally periodic rows. The direction
	// blends across two wind angles and bends inside each finite patch.
	float flow_region = smooth_noise(p * 0.87 + vec2(3.1, -8.0));
	float cross_warp = smooth_noise(wind * vec2(2.40, 1.17) + vec2(-5.3, 17.1)) - 0.5;
	vec2 side_wind = mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94)) * wind;
	vec2 drift_a_uv = vec2(wind.x * 2.63, wind.y * 8.1 + cross_warp * 1.59 + broad * 0.81);
	vec2 drift_b_uv = vec2(side_wind.x * 1.68 + 11.6, side_wind.y * 6.1 - cross_warp * 1.31);
	float drift_a = smooth_noise(drift_a_uv);
	float drift_b = smooth_noise(drift_b_uv);
	float drift_body = mix(drift_a, drift_b, smoothstep(0.38, 0.63, flow_region));
	float definition = smoothstep(0.27, 0.73, drift_body) - 0.5;
	float soft_edge = (drift_body - 0.5) * 0.39;
	float roots = max(root_patch(p, vec2(-4.64, 2.45), vec2(0.90, 0.91)),
		root_patch(p, vec2(4.85, 2.49), vec2(0.94, 1.06)));
	roots = max(roots, root_patch(p, vec2(-4.69, -0.75), vec2(0.70, 0.98)));
	roots = max(roots, root_patch(p, vec2(5.03, -1.32), vec2(0.66, 0.78)));
	roots *= 1.0 - dampness;
	float pocket = smoothstep(0.31, 0.67, patch * 0.43 + flow_region * 0.57);
	float ripple_mask = pocket * mix(1.0, 0.28, dampness)
		* (1.0 - roots * 0.22) * (1.0 - 0.76 * harbor) * (1.0 - upland);
	float drift_gradient = max(length(dFdx(drift_a_uv)), length(dFdy(drift_a_uv)));
	float meso_fade = (1.0 - smoothstep(0.21, 0.64, drift_gradient)) * (1.0 - smoothstep(6.7, 18.0, dist));
	float ripples = (definition * 0.92 + soft_edge) * ripple_mask * meso_fade;
	// Larger settling patches hold dimensional read past the micrograin range.
	float settle = (smooth_noise(p * 2.14 + vec2(-7.3, 4.8)) - 0.5) * dry_weight
		* (1.0 - harbor * 0.62) * (1.0 - upland * 0.58);

	// World-metre scale and mipmapped anisotropic filtering for both steep
	// and grazing views, without painting a cloth pattern onto the ground.
	float coarse_fade = resolve_detail(footprint, 28.0) * (1.0 - smoothstep(4.0, 15.0, dist));
	float fine_fade = 1.0 - smoothstep(1.7, 7.3, dist);
	vec2 grain_uv = mat2(vec2(0.86, 0.51), vec2(-0.51, 0.86)) * p * 0.155 + vec2(0.31, 0.67);
	float grit = mineral_atlas(grain_uv);
	float coarse_substrate = smooth_noise(wind * vec2(27.0, 34.0)) - 0.5;
	float coarse = (coarse_substrate * 0.78 + grit * 0.63) * coarse_fade;
	float fine = grit * 1.91 * fine_fade;

	vec2 fleck_pos = p * 19.0;
	vec2 fleck_cell = floor(fleck_pos);
	float fleck_roll = cell(fleck_cell + vec2(37.1, 21.3));
	vec2 fleck_at = vec2(0.27 + fleck_roll * 0.41, 0.31 + fract(fleck_roll * 17.0) * 0.37);
	float edge = min(0.16, footprint * 19.0 * 0.63);
	float fleck = 1.0 - smoothstep(max(0.0, 0.055 - edge), 0.107 + edge,
		length((fract(fleck_pos) - fleck_at) * vec2(1.0, 1.32)));
	fleck *= step(0.87, fleck_roll) * coarse_fade;
	float fleck_tint = mix(-0.16, 0.13, step(0.958, fleck_roll));

	// Compacted sand is still sandy; fine detail loses contrast without
	// inserting repetitive tracks or marks. Soil fibers are dry hill-only.
	float compact = (smooth_noise(p * vec2(6.7, 10.1) + vec2(3.0, 31.0)) - 0.5)
		* harbor * resolve_detail(footprint, 11.0);
	float soil = (smooth_noise(p * vec2(33.0, 19.0) + vec2(8.1, -3.0)) - 0.5)
		* upland * resolve_detail(footprint, 35.0);
	float grain_amp = 1.0 - 0.35 * harbor;
	float dry_detail = broad * 0.114 + settle * 0.088 + ripples * 0.080 + coarse * 0.108 * grain_amp
		+ fine * 0.102 * grain_amp + fleck * fleck_tint * (1.0 - 0.38 * harbor)
		+ compact * 0.065 + soil * (0.079 + erosion * 0.037);
	float wet_detail = broad * 0.116 + ripples * 0.032 + coarse * 0.076 + fine * 0.060 + fleck * fleck_tint * 0.64;
	vec3 sand_tone = mix(dry_color, wet_color, dampness);
	sand_tone = mix(sand_tone, sand_tone * vec3(0.92, 0.88, 0.81), harbor * 0.42);
	vec3 upland_soil = mix(vec3(0.61, 0.51, 0.35), vec3(0.59, 0.53, 0.39), erosion);
	sand_tone = mix(sand_tone, upland_soil, upland * (0.34 + shelf * 0.18));
	// Olive litter is sparse, restrained and never colors actual ripple crests.
	sand_tone = mix(sand_tone, vec3(0.45, 0.48, 0.32), grass_patches * 0.24);
	sand_tone = mix(sand_tone, sand_tone * vec3(0.90, 0.93, 0.91), roots * (0.46 + 0.42 * patch));
	// Broad, continuous district soils. Painted weights near the wetlands use
	// the same terrain height as the shore; the starter beach is unchanged.
	vec2 island_at = world_pos.xz;
	float north = smoothstep(25.0, 37.0, island_at.y);
	if (north > 0.0) {
		float local = smooth_noise(island_at * 0.112 + vec2(6.31, 12.52));
		float dry_ground = smoothstep(0.06, 0.76, world_pos.y) * north * dry_weight;
		float basin = 1.0 - smoothstep(0.24, 1.03,
			length((island_at - vec2(-0.5, 58.0)) / vec2(32.0, 27.0)) + (local - 0.5) * 0.35);
		float ridge = 1.0 - smoothstep(0.13, 1.03,
			length((island_at - vec2(-38.0, 52.0)) / vec2(29.0, 27.0)) + (local - 0.5) * 0.27);
		float heath = smoothstep(72.0, 96.0, island_at.y)
			* (1.0 - smoothstep(0.10, 0.85, abs(island_at.x + 8.0) / 55.0));
		float sea_meadow = 1.0 - smoothstep(0.19, 1.05,
			length((island_at - vec2(39.0, 51.0)) / vec2(24.0, 21.0)) + (local - 0.5) * 0.34);
		vec3 matted_grass = mix(vec3(0.43, 0.49, 0.285), vec3(0.62, 0.59, 0.385), local);
		vec3 ground_slate = mix(vec3(0.48, 0.47, 0.405), vec3(0.58, 0.54, 0.45), local);
		vec3 cape_heath = mix(vec3(0.53, 0.46, 0.33), vec3(0.62, 0.54, 0.38), local);
		vec3 sea_oats = mix(vec3(0.63, 0.53, 0.345), vec3(0.75, 0.62, 0.43), local);
		sand_tone = mix(sand_tone, matted_grass, basin * dry_ground * (0.65 + 0.13 * shelf));
		sand_tone = mix(sand_tone, ground_slate, ridge * dry_ground * (0.45 + 0.36 * erosion));
		sand_tone = mix(sand_tone, cape_heath, heath * dry_ground * 0.67);
		sand_tone = mix(sand_tone, sea_oats, sea_meadow * dry_ground * 0.58);
		// Low, discontinuous mats of ground cover connect the denser woods
		// and leave broad areas of clean sand. No hue change on wet beaches.
		float grove_floor = smooth_noise(island_at * 0.19 + vec2(-4.6, 9.9));
		float floor_blend = smoothstep(0.39, 0.71, grove_floor * 0.82 + local * 0.18)
			* dry_ground * (1.0 - 0.60 * erosion);
		vec3 cover = mix(vec3(0.56, 0.53, 0.34), vec3(0.38, 0.46, 0.29),
			clamp(basin * 0.74 + local * 0.26, 0.0, 1.0));
		sand_tone = mix(sand_tone, cover, floor_blend * 0.48);

	}
	// Authoritative art coverage is sampled in the exact X/Z used for the 3D blade scatter.
	// Keep the atlas edge, starter beach and spray-zone free of green artifacts.
	vec2 cover_uv = (island_at - grass_min) / max(grass_max - grass_min, vec2(0.01));
	float in_bounds = step(0.0, cover_uv.x) * step(cover_uv.x, 1.0)
		* step(0.0, cover_uv.y) * step(cover_uv.y, 1.0);
	float painted_grass = 0.0;
	if (grass_enabled > 0.001) {
		painted_grass = texture(grass_coverage, cover_uv).r * in_bounds * grass_enabled;
	}
	float grass_weight = smoothstep(0.035, 0.73, painted_grass)
		* smoothstep(0.06, 0.22, height_above_water) * dry_weight;
	float finish_detail = mix(dry_detail, wet_detail, dampness);
	float finish_roughness = clamp(mix(0.92, 0.53, dampness) + broad * 0.071 + ripples * 0.031
		+ coarse * 0.029 + fine * 0.023 + upland * 0.025 - harbor * 0.025, 0.36, 0.99);
	if (grass_weight > 0.001) {
		float humid = smooth_noise(island_at * 0.056 + vec2(-4.3, 5.9));
		float crests = smooth_noise(island_at * 0.88 + vec2(12.7, -7.3));
		float mat_body = smooth_noise(island_at * 3.9 + vec2(5.1, 21.3));
		float litter_area = smoothstep(0.42, 0.77, (1.0 - humid) * 0.34 + crests * 0.66);
		float dry_tip = smoothstep(0.34, 0.74, mat_body + (1.0 - humid) * 0.21);
		// Full-coverage meadows stay readable at a distance, but no colour is
		// painted beyond the same authored shoreline, paths, or activity mask.
		float coverage_strength = grass_weight * (0.88 + 0.12 * smoothstep(0.23, 0.66, mat_body));
		vec3 deep = mix(vec3(0.273, 0.347, 0.184), vec3(0.356, 0.414, 0.226), crests);
		vec3 straw = mix(vec3(0.435, 0.446, 0.263), vec3(0.539, 0.526, 0.315), dry_tip);
		vec3 felt = mix(deep, straw, litter_area * 0.64);
		float pockets = smooth_noise(island_at * 8.5 + vec2(-1.3, 5.5));
		float tufts = (mat_body - 0.5) * 0.15 * resolve_detail(footprint, 5.0)
			+ (pockets - 0.5) * 0.091 * resolve_detail(footprint, 11.0);
		float grain = grit * 0.46 * resolve_detail(footprint, 26.0);
		felt *= 1.0 + tufts + grain;
		// Subpixel treatment: fade out the projected blades independently of the broad colour and texture.
		if (footprint < 0.027) {
			vec2 fibres = grass_fibres(island_at, footprint);
			vec3 blade_tint = mix(vec3(0.441, 0.494, 0.263), vec3(0.63, 0.615, 0.387), litter_area * 0.72);
			felt *= 1.0 - fibres.y * 0.08;
			felt = mix(felt, blade_tint, fibres.x * (0.55 + dry_tip * 0.13));
		}
		sand_tone = mix(sand_tone, felt, coverage_strength);
		finish_detail *= mix(1.0, 0.24, coverage_strength);
		finish_roughness = mix(finish_roughness, clamp(0.86 + litter_area * 0.087 + tufts, 0.79, 0.98), coverage_strength);
	}
	ALBEDO = sand_tone * (1.0 + finish_detail);
	ROUGHNESS = finish_roughness;
	SPECULAR = mix(mix(0.19, 0.33, dampness), 0.16, grass_weight);
}
