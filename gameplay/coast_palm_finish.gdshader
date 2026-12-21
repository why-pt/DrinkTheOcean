shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D microdetail : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world_p;
varying float bark_selector;
varying float leaf_selector;

float hash21(vec2 p) {
	p = fract(p * vec2(.1031,.1037));
	p += dot(p,p.yx+19.19);
	return fract(p.x*p.y);
}

float organic(vec2 p) {
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i), hash21(i+vec2(1,0)), f.x),
		mix(hash21(i+vec2(0,1)), hash21(i+vec2(1,1)), f.x), f.y);
}

void vertex() {
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	bark_selector = UV2.x;
	leaf_selector = UV2.y;
}

void fragment() {
	vec3 base = COLOR.rgb;
	if (bark_selector > 0.5) {
		// Decomposed dry fibres span three scales, rather than black geometric rings.
		vec2 chart = vec2(UV.x, UV.y);
		float soft = organic(world_p.xz*4.5+vec2(0.0,world_p.y*3.1));
		float repeat_cell = sin((chart.y*13.0 + soft*0.72) * 6.2831853);
		float ring_weight = 1.0-smoothstep(0.20,1.40,fwidth(repeat_cell));
		float ribbon = pow(0.5+0.5*repeat_cell,5.0)*ring_weight;
		float grain = texture(microdetail,vec2(chart.y*0.74,chart.x*2.0)).r - 0.5;
		float grain_fade = 1.0-smoothstep(0.003,0.025,max(length(dFdx(world_p)),length(dFdy(world_p))));
		ALBEDO = base * (0.90 + 0.17 * soft - ribbon*0.12 + grain*grain_fade*0.18);
		ROUGHNESS = clamp(0.85 + (soft-.5)*.11 + ribbon*.072, .67,.97);
		SPECULAR = 0.19;
	} else if (leaf_selector > 0.5) {
		float blade = clamp(UV.y, 0.0, 1.0);
		float side = abs(UV.x - 0.5);
		float chart = blade * 10.2 - side * 4.0 + 0.11 * sin(blade * 16.0);
		float hp = max(fwidth(chart), 0.016);
		float fibre = (1.0 - smoothstep(0.043, 0.043 + hp, abs(fract(chart + 0.5) - 0.5)))
			* (1.0 - smoothstep(0.16, 0.48, hp));
		float rib = 1.0 - smoothstep(0.021, 0.047 + fwidth(side), side);
		float tissue = organic(world_p.xz * 6.1 + world_p.y * 3.9);
		vec3 green = base * vec3(0.84, 1.14, 0.86);
		green = mix(green, vec3(0.48, 0.57, 0.19), smoothstep(0.78, 1.0, blade) * 0.19);
		green += vec3(0.089, 0.129, 0.051) * rib * 0.38 + vec3(0.04, 0.057, 0.021) * fibre * 0.43;
		// Native microdetail for the leaflet chart; existing bark branch and UV density remain unchanged.
		vec2 chart_uv = vec2(UV.x*0.153 + blade*blade*0.047, blade*0.211 + UV.x*blade*0.031);
		chart_uv += world_p.xz*0.025 + world_p.y*vec2(0.093,0.059);
		float relief = texture(microdetail,chart_uv).g - 0.5;
		relief *= 1.0 - smoothstep(0.015,0.062,max(fwidth(blade),fwidth(UV.x)));

		ALBEDO = green * (0.95 + 0.106 * tissue + relief * 0.063);
		ROUGHNESS = 0.70 + tissue * 0.13 - rib * 0.039 + relief * 0.060;
		SPECULAR = 0.23 + tissue * 0.022;
	} else {
		// Coconut/rib meshes keep the previous material; bark code above is untouched.
		float m=organic(world_p.xz*7.0+world_p.y*4.5);
		ALBEDO = base * (0.94 + m*0.11);
		ROUGHNESS = 0.73 + m*0.14;
		SPECULAR = 0.24;
	}
}
