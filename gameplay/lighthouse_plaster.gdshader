shader_type spatial;

// Use the identical tower_origin for every red/ivory stripe mesh.
uniform vec4 paint_color : source_color = vec4(1.0, 0.941, 0.827, 1.0);
uniform vec3 tower_origin = vec3(0.0);
varying vec3 world_pos;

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
	return 1.0 - smoothstep(0.23, 0.72, footprint * frequency);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 p = world_pos - tower_origin;
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	// Two oblique projections provide continuous texture without an atan/UV seam.
	vec2 a = vec2(dot(p.xz, vec2(0.87, 0.48)), p.y);
	vec2 b = vec2(dot(p.xz, vec2(-0.49, 0.87)), p.y);
	float wash_a = noise2(a * vec2(1.9, 1.5) + vec2(6.7, 1.9));
	float wash_b = noise2(b * vec2(2.4, 2.0) + vec2(14.1, 21.3));
	float broad_wash = 0.54 * wash_a + 0.46 * wash_b;
	float repair = smoothstep(0.51, 0.82, broad_wash + 0.12 * noise2(a * 5.2));

	// Sparse vertical mineral runoff. It follows gravity through red and cream;
	// it never creates stripe outline, crack grid or artificial horizontals.
	float streak_a = noise2(a * vec2(19.0, 1.18) + vec2(17.2, 1.1));
	float streak_b = noise2(b * vec2(22.0, 1.3) + vec2(8.7, 11.6));
	float streak = smoothstep(0.65, 0.87, 0.53 * streak_a + 0.47 * streak_b)
		* (0.27 + 0.73 * broad_wash) * resolved(footprint, 22.0);
	float near_base = (1.0 - smoothstep(0.82, 1.51, p.y + (wash_a - 0.5) * 0.31)) * 0.58;
	float chalk = noise2(a * vec2(10.0, 13.0) + b.x * 0.83) - 0.5;
	float grit = noise2(b * vec2(48.0, 53.0) + a.x * 3.03) - 0.5;
	grit *= resolved(footprint, 53.0);
	chalk *= resolved(footprint, 13.0);

	float weather = (broad_wash - 0.5) * 0.11 + chalk * 0.092 + grit * 0.072
		- streak * 0.077 - near_base * 0.10;
	vec3 tint = paint_color.rgb;
	// Muted granular repairs are still the same base paint hue.
	vec3 worn_tint = mix(tint, vec3(0.78, 0.73, 0.63), 0.10);
	ALBEDO = max(mix(tint, worn_tint, repair * 0.60) * (1.0 + weather), vec3(0.0));
	ROUGHNESS = clamp(0.86 + repair * 0.07 + near_base * 0.045 + chalk * 0.075 - streak * 0.06, 0.69, 0.98);
	SPECULAR = 0.21 + streak * 0.045;

	// Sub-millimetre mineral grain, not geometry displacement or painted seams.
	float height = chalk * 0.0015 + grit * 0.0007;
	vec3 r1 = cross(dFdy(VERTEX), NORMAL);
	vec3 r2 = cross(NORMAL, dFdx(VERTEX));
	float determinant = dot(dFdx(VERTEX), r1);
	if (abs(determinant) > 0.00000001) {
		vec3 gradient = dFdx(height) * r1 + dFdy(height) * r2;
		NORMAL = normalize(abs(determinant) * NORMAL - sign(determinant) * gradient);
	}
}
