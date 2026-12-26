shader_type spatial;
render_mode cull_disabled;
uniform float beat = 0.0;
uniform float sway = 0.35;
void vertex() {
	float t = clamp(UV.y, 0.0, 1.0);
	VERTEX.x += sway * t * t * (sin(beat * 2.8 + t * 5.0) + 0.30 * sin(beat * 1.7 + t * 8.0));
	VERTEX.z += sway * 0.68 * t * t * cos(beat * 2.3 + t * 4.7);
}
void fragment() {
	ALBEDO = COLOR.rgb; ROUGHNESS = 0.57; METALLIC = 0.02;
}

