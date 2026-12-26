shader_type spatial;
render_mode cull_disabled, blend_mix;
varying vec2 liquid_coord;
void vertex() {
	liquid_coord=VERTEX.xz;
}
void fragment() {
	float t=TIME*1.35;
	vec2 p=liquid_coord;
	float edge=smoothstep(.70,1.0,length(p));
	vec2 ripple=vec2(cos(8.0*p.x+4.0*p.y+t),sin(6.0*p.y-2.0*p.x-t*0.8))*.022*(1.0-edge);
	NORMAL=normalize(NORMAL + (VIEW_MATRIX*vec4(mat3(MODEL_MATRIX)*vec3(ripple.x,0.0,ripple.y),0.0)).xyz);
	ALBEDO=mix(vec3(.13,.43,.43),vec3(.29,.64,.59),edge*.6);
	ROUGHNESS=.21;
	SPECULAR=.68;
	ALPHA=.77+edge*.07;
}
