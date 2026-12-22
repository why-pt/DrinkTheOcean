shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform float style = 0.0;
uniform float transparency : hint_range(0.1, 1.0) = 0.70;
uniform vec3 cloud_light : source_color = vec3(0.98, 0.96, 0.91);
uniform vec3 cloud_base : source_color = vec3(0.69, 0.785, 0.86);
uniform vec3 cloud_haze : source_color = vec3(0.77, 0.85, 0.90);

float cloud_hash(vec2 p) {
	vec3 d = fract(vec3(p.xyx)*0.1031);
	d += dot(d,d.yzx+33.33);
	return fract((d.x+d.y)*d.z);
}

float cloud_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(cloud_hash(cell),cloud_hash(cell+vec2(1.0,0.0)),f.x),
		mix(cloud_hash(cell+vec2(0.0,1.0)),cloud_hash(cell+vec2(1.0,1.0)),f.x),f.y);
}

float oval(vec2 p, vec2 c, vec2 r) {
	return 1.0-smoothstep(0.51,1.03,length((p-c)/r));
}

void fragment() {
	// These upright cards dress the horizon from below, not the sea from above.
	float above_card = CAMERA_POSITION_WORLD.y - NODE_POSITION_WORLD.y;
	float horizon_alpha = 1.0 - smoothstep(2.0, 12.0, above_card);
	if (horizon_alpha <= 0.0) {
		discard;
	}
	vec2 uv = UV;
	float off = cloud_hash(vec2(style+21.4,6.1));
	float off2 = cloud_hash(vec2(style+7.6,4.1));
	vec2 seed = vec2(3.1,-7.2)*style;
	float turbulence = cloud_noise(uv*vec2(8.7,6.2)+seed);
	float tissue = cloud_noise(uv*vec2(18.9,10.5)-seed);
	vec2 p = uv+vec2(turbulence-0.5,tissue-0.5)*vec2(0.055,0.067);
	float base = oval(p,vec2(0.51,0.64),vec2(0.45,0.19+off*0.043));
	float cap_left = oval(p,vec2(0.25+off*0.15,0.53-off*0.13),vec2(0.21,0.19+off2*0.050));
	float cap_main = oval(p,vec2(0.52+off2*0.15,0.49-off2*0.11),vec2(0.24+off*0.025,0.24));
	float tail = oval(p,vec2(0.74+off*0.08,0.62),vec2(0.17,0.12));
	float cover = 1.0-(1.0-base)*(1.0-cap_left)*(1.0-cap_main)*(1.0-tail);
	float bounds = smoothstep(0.0,0.075,min(min(uv.x,1.0-uv.x),min(uv.y,1.0-uv.y)));
	float light = 1.0-smoothstep(0.31,0.82,p.y+(turbulence-0.5)*0.14);
	vec3 shade = mix(cloud_base,cloud_light,light);
	shade = mix(shade,cloud_haze,0.15+0.20*(1.0-cover));
	ALBEDO = shade;
	ALPHA = horizon_alpha*cover*bounds*transparency*(0.78+0.22*tissue);
}
