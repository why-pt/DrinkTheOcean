shader_type sky;

// Keep the water's independently authored far-edge reflection color in sync.
uniform vec3 horizon_tint : source_color = vec3(0.754, 0.844, 0.900);
uniform vec3 middle_tint : source_color = vec3(0.378, 0.665, 0.807);
uniform vec3 zenith_tint : source_color = vec3(0.227, 0.530, 0.752);
uniform vec3 ground_tint : source_color = vec3(0.487, 0.671, 0.739);
uniform vec3 old_art_top : source_color = vec3(0.275, 0.624, 0.831);
uniform vec3 old_art_horizon : source_color = vec3(0.780, 0.871, 0.922);

float sky_hash(vec2 p) {
	vec3 d = fract(vec3(p.xyx) * 0.1031);
	d += dot(d, d.yzx + 33.33);
	return fract((d.x+d.y)*d.z);
}

float sky_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(sky_hash(cell),sky_hash(cell+vec2(1.0,0.0)),f.x),
		mix(sky_hash(cell+vec2(0.0,1.0)),sky_hash(cell+vec2(1.0,1.0)),f.x),f.y);
}

void sky() {
	float y = EYEDIR.y;
	if (AT_CUBEMAP_PASS) {
		// Near the previous light probe grade. Main pass below is background only.
		vec3 upper = mix(old_art_horizon, old_art_top, pow(max(0.0,y),0.44));
		COLOR = mix(upper, ground_tint, pow(max(0.0,-y),0.44));
	} else {
		float up = max(0.0,y);
		vec3 grade = mix(horizon_tint,middle_tint,smoothstep(0.010,0.40,up));
		grade = mix(grade,zenith_tint,smoothstep(0.24,0.94,up));
		grade = mix(grade,ground_tint,smoothstep(0.023,0.74,max(0.0,-y)));
		// Very low contrast wind-borne haze; completely absent at the sea join.
		float haze_strip = smoothstep(0.013,0.090,up)*(1.0-smoothstep(0.17,0.31,up));
		float veil = sky_noise(EYEDIR.xz*4.4+vec2(up*17.0,1.4));
		grade += vec3(0.010,0.014,0.015)*haze_strip*veil;
		if (LIGHT0_ENABLED) {
			float solar = dot(EYEDIR,LIGHT0_DIRECTION);
			// A soft area of warmth, not a second sun or source of scene lighting.
			grade = mix(grade, vec3(0.93,0.88,0.74),
				smoothstep(0.83,0.999,solar)*smoothstep(0.025,0.24,up)*0.12);
		}
		COLOR = grade;
	}
}
