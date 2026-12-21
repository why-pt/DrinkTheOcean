shader_type spatial;
render_mode cull_disabled, specular_disabled;

void vertex() {
	vec2 xz = MODEL_MATRIX[3].xz;
	float phase = dot(xz, vec2(0.93, 0.65));
	float broad = sin(phase + TIME * 1.85);
	float flutter = sin(phase * 2.7 + TIME * 3.1);
	// Thin out geometry before tile culling: distant grass is carried by the terrain material.
	float reach = 1.0 - smoothstep(21.0, 30.0, distance(xz, MAIN_CAM_INV_VIEW_MATRIX[3].xz));
	VERTEX.y *= reach;
	VERTEX.xz *= smoothstep(0.0, 0.18, reach);
	float tip_weight = UV.x * UV.x * reach;
	VERTEX.xz += vec2(broad * 0.041 + flutter * 0.011, broad * 0.020 - flutter * 0.012) * tip_weight;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.97;
}
