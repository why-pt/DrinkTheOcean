shader_type spatial;
render_mode cull_disabled, specular_disabled, shadows_disabled;

void vertex() {
	vec2 xz = MODEL_MATRIX[3].xz;
	float reach = 1.0 - smoothstep(5.0, 9.0, distance(xz, MAIN_CAM_INV_VIEW_MATRIX[3].xz));
	VERTEX.y *= reach;
	VERTEX.xz *= smoothstep(0.0, 0.23, reach);
	float wave = sin(dot(xz, vec2(0.84, 0.63)) + TIME * 1.70);
	VERTEX.xz += vec2(wave, wave * 0.39) * (UV.x * UV.x * 0.011 * reach);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.98;
}
