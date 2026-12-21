shader_type spatial;
// Opaque optical glass representation, so the existing lens never causes sort flicker.
render_mode diffuse_burley, specular_schlick_ggx;
varying vec3 local_p;
varying vec3 local_n;
void vertex() {
	local_p = VERTEX;
	local_n = NORMAL;
}
void fragment() {
	float around = atan(local_p.z, local_p.x + 0.00001);
	float height = local_p.y;
	float window = 1.0 - smoothstep(0.20, 0.91, abs(local_n.y));
	float channels = abs(height) * 112.0 + 1.2 * sin(abs(height)*23.8);
	float opt = 1.0 - smoothstep(0.17,1.22,fwidth(channels));
	float polished = pow(0.5+0.5*sin(channels),4.4) * opt * window;
	float inner = (1.0-smoothstep(0.045,0.173,abs(height))) * window;
	float front = clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.0,1.0);
	float glass_edge = pow(1.0-front,3.8) * window;
	float warm_column = (0.50 + 0.50 * cos(around + 0.9)) * inner;
	float rim_dust = smoothstep(0.145,0.185,abs(height)) * window;
	vec3 tinted = mix(vec3(0.38,0.24,0.13),vec3(0.88,0.65,0.33),inner);
	tinted = mix(tinted,vec3(0.56,0.78,0.84),glass_edge*0.39);
	tinted = mix(tinted,vec3(0.98,0.84,0.58),polished*0.28);
	ALBEDO = tinted * (1.0 - rim_dust*0.14);
	EMISSION = vec3(1.0,0.70,0.36) * (warm_column*0.13+polished*0.023);
	ROUGHNESS = clamp(0.34 + rim_dust*0.16 - polished*0.052 + glass_edge*0.07, 0.24, 0.56);
	METALLIC = 0.09;
	SPECULAR = 0.59;
}
