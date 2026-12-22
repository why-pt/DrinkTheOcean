shader_type sky;

// Keep the water's independently authored far-edge reflection color in sync.
uniform vec3 horizon_tint : source_color = vec3(0.754, 0.844, 0.900);
uniform vec3 middle_tint : source_color = vec3(0.378, 0.665, 0.807);
uniform vec3 zenith_tint : source_color = vec3(0.227, 0.530, 0.752);
uniform vec3 ground_tint : source_color = vec3(0.487, 0.671, 0.739);
uniform vec3 old_art_top : source_color = vec3(0.275, 0.624, 0.831);
uniform vec3 old_art_horizon : source_color = vec3(0.780, 0.871, 0.922);

uniform vec3 solar_direction = vec3(-0.287,0.866,0.410);
uniform vec3 solar_tint : source_color = vec3(1.0,0.895,0.745);
uniform float solar_disk = 0.0;
uniform float star_visibility = 0.0;
uniform vec3 star_axis = vec3(-0.964,0.258,0.066);
uniform sampler2D star_letters : filter_nearest, repeat_disable;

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

// Directional star field, intentionally sparse near the horizon and around
// the brighter constellation. No extra light, transparent mesh or UI overlay.
float background_stars(vec3 d) {
	vec2 st=vec2(atan(d.z,d.x)*42.0,asin(d.y)*47.0);
	vec2 cell=floor(st);
	float chance=sky_hash(cell+vec2(90.1,-13.6));
	vec2 seed=vec2(sky_hash(cell+vec2(31.3,1.9)),sky_hash(cell-vec2(5.1,65.2)));
	vec2 at=.22+seed*.56;
	float distance_to_center=length(fract(st)-at);
	float core=1.0-smoothstep(.03,.095+fwidth(distance_to_center)*.44,distance_to_center);
	float spark=smoothstep(.90,.99,chance)*core;
	return spark*(.20+.40*seed.x)*smoothstep(.055,.20,d.y);
}

float message_stars(vec3 direction) {
	vec3 axis=normalize(star_axis);
	float facing=dot(direction,axis);
	if (facing<.76) {
		return 0.0;
	}
	vec3 right=normalize(cross(axis,vec3(0,1,0)));
	vec3 up=normalize(cross(right,axis));
	vec2 coord=vec2(dot(direction,right),-dot(direction,up))/facing;
	const vec2 grid=vec2(81.,19.);
	vec2 uv=coord/vec2(1.32,.310)+.5;
	if (uv.x<0.0 || uv.y<0.0 || uv.x>1.0 || uv.y>1.0) {
		return 0.0;
	}
	vec2 at=uv*grid;
	float star=texture(star_letters,(floor(at)+.5)/grid).r;
	float radius=length(fract(at)-.5);
	float dot_size=.143+.070*star;
	float dot_aa=clamp(fwidth(radius)*.34,.016,.105);
	float disc=1.0-smoothstep(dot_size-dot_aa,dot_size+dot_aa,radius);
	float glow=(1.0-smoothstep(dot_size,.42,radius))*.19;
	return (disc+glow*.42)*star;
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
		vec3 sun=normalize(solar_direction);
		float facing=clamp(dot(EYEDIR,sun),-1.0,1.0);
		float ambient_glow=pow(max(0.0,facing),10.0)*solar_disk*smoothstep(-.04,.12,y);
		grade=mix(grade,solar_tint,ambient_glow*.20);
		float alpha=acos(facing);
		float halo=1.0-smoothstep(.020,.120,alpha);
		float body=1.0-smoothstep(.014,.019,alpha);
		grade=mix(grade,solar_tint,halo*solar_disk*.38);
		grade=mix(grade,vec3(1.00,.955,.802),body*solar_disk);
		if (star_visibility > .005 && y > .045) {
			float message=message_stars(EYEDIR)*star_visibility;
			float field=background_stars(EYEDIR)*star_visibility;
			grade=mix(grade,vec3(.62,.75,.93),field*(1.0-message));
			grade=mix(grade,vec3(.90,.966,1.00),clamp(message*1.12,0.0,1.0));
		}
		COLOR = grade;
	}
}
