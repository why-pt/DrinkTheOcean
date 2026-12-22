shader_type spatial;
render_mode cull_back, diffuse_burley;
// Local coordinates keep detail attached to rotated/scaled MultiMesh trees.
// No sampled textures or extra draw surfaces; fade the small leaf shapes
// before they hit the pixel grid in the distance.
varying vec3 model_p;
varying float is_leaf;

float hash21(vec2 point) {
	vec3 v = fract(point.xyx * vec3(.1031,.11369,.13787));
	v += dot(v,v.yzx + 19.19);
	return fract((v.x+v.z)*v.y);
}

float organic(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	float a = mix(hash21(i),hash21(i+vec2(1,0)),f.x);
	float b = mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x);
	return mix(a,b,f.y);
}

void vertex() {
	model_p = VERTEX;
	is_leaf = UV2.x;
}

void fragment() {
	vec3 p = model_p;
	vec3 ink = COLOR.rgb;
	float footprint = max(length(dFdx(model_p)),length(dFdy(model_p)));
	if (footprint > .076) {
		ALBEDO = ink;
		ROUGHNESS = .90;
		SPECULAR = .17;
	} else if (is_leaf > 0.5) {
		float close = 1.0 - smoothstep(.007,.031,footprint);
		float broad = organic(p.xz*7.5 + vec2(p.y*6.2,p.y*5.2));
		float fringe = .50;
		if (close > .01) {
			fringe = organic(p.xz*24.0+vec2(p.y*20.1,-p.y*17.0));
		}
		float speck = smoothstep(.54,.87,fringe) * close;
		float pocket = (1.0-smoothstep(.22,.47,broad));
		ALBEDO = ink * (.88 + broad*.20 - pocket*.08 + (fringe-.50)*.20*close);
		ALBEDO += vec3(.043,.047,.018)*speck;
		EMISSION = ALBEDO * .046;
		ROUGHNESS = .87 + pocket*.058 - speck*.056;
		SPECULAR = .18;
	} else {
		float shaft = organic(vec2(p.x*24.0+p.z*19.0,p.y*3.2+p.z*8.0));
		float fissure = 1.0-smoothstep(.19,.43,shaft);
		float ribbon = sin(p.x*66.+p.z*41.+p.y*4.6+shaft*5.5);
		float detail = 1.0-smoothstep(.006,.029,footprint);
		ALBEDO = ink * (.92 + shaft*.14 - fissure*.16 + ribbon*.075*detail);
		ROUGHNESS = .91 + fissure*.04;
		SPECULAR = .16;
	}
	float detail_fade = 1.0-smoothstep(.047,.075,footprint);
	ALBEDO = mix(ink,ALBEDO,detail_fade);
	EMISSION *= detail_fade;
}
