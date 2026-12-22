shader_type spatial;
render_mode cull_disabled;
uniform float phase = 0.0;
uniform vec3 deep : source_color = vec3(.12,.48,.56);
uniform vec3 aqua : source_color = vec3(.32,.73,.71);
uniform vec3 coast : source_color = vec3(.61,.88,.79);
uniform vec3 sunlit : source_color = vec3(.91,.97,.86);
varying vec2 world_xz;
void vertex() {
	world_xz = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	VERTEX.y += .035*sin(world_xz.x*.86+phase*.85)+.02*sin(world_xz.y*1.6-phase*.63);
}
void fragment() {
	vec2 p=world_xz;
	float r=length(p/vec2(4.65,3.55));
	float a=atan(p.y/3.55,p.x/4.65);
	float coast_r=1.+.055*sin(3.*a+.3)+.038*sin(5.*a-.9)+.023*sin(8.*a);
	float shelf=1.-smoothstep(.85,1.56,r/coast_r);
	vec3 water=mix(deep,aqua,clamp(.27+.5*shelf+.17*sin(p.x*.22+p.y*.31),0.,1.));
	water=mix(water,coast,shelf*.7);
	float ring=abs(r/coast_r-(1.001+.012*sin(7.*a+phase*.61)+.008*sin(12.*a-.5*phase)));
	float foam=(1.-smoothstep(.003,.018,ring))*(.48+.38*sin(a*8.+phase*.5));
	float rip=sin(p.x*3.1+p.y*.92+phase*1.17+.55*sin(p.y*2.+phase*.31));
	float streak=smoothstep(.973,1.,rip)*smoothstep(.45,.82,sin(p.x*.91-p.y*1.51+phase*.19))*.25;
	ALBEDO=mix(water,sunlit,clamp(foam+streak,0.,.9)); ROUGHNESS=.61; SPECULAR=.34;
}
