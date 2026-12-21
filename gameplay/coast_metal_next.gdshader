shader_type spatial;

uniform vec3 paint_color : source_color = vec3(0.188, 0.475, 0.502); // #307980
uniform vec3 faded_color : source_color = vec3(0.43, 0.66, 0.66);
uniform vec3 salt_color : source_color = vec3(0.64, 0.69, 0.61);
uniform float shell_height : hint_range(0.05, 5.0) = 1.05;
uniform sampler2D microdetail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool cap_style = false;
uniform float wear_strength : hint_range(0.0, 1.0) = 0.82;

varying vec3 local_pos;
varying vec3 local_normal;

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	float h = clamp(local_pos.y / max(shell_height, 0.05) + 0.5, 0.0, 1.0);
	float a = atan(local_pos.z, local_pos.x + 0.00001);
	float face = 1.0 - smoothstep(0.26, 0.78, abs(local_normal.y));
	float footprint = max(length(dFdx(local_pos.xz)), length(dFdy(local_pos.xz)));
	float resolved = 1.0 - smoothstep(0.024, 0.087, footprint);

	// Periodic terms keep the cylinder seam invisible. Broad, irregular paint fading
	// is stronger high up; narrow salt marks are concentrated near the feet.
	float fade = (0.25 + 0.24 * sin(a * 3.0 + 1.1) + 0.18 * cos(a * 7.0 - h * 2.0));
	fade = clamp(fade * smoothstep(0.33, 0.96, h) * 0.75, 0.0, 0.50);
	float lower_edge = 0.18 + sin(a * 4.0 + 0.76) * 0.024 + sin(a * 11.0) * 0.012;
	float lower = 1.0 - smoothstep(lower_edge - 0.09, lower_edge + 0.05, h);
	float rim_trace = (1.0 - smoothstep(0.012, 0.047, abs(h - lower_edge * 0.54))) * 0.31;
	float runnel = pow(0.5 + 0.5 * sin(a * 19.0 + sin(a * 6.0) * 1.95), 7.0);
	float salt = clamp((lower * 0.095 + rim_trace * (0.25 + 0.32 * sin(a * 7.0 + 0.9))
		+ runnel * lower * resolved * 0.16) * face * wear_strength, 0.0, 0.33);
	float brush = sin(a * 52.0 + h * 0.91) * sin(h * 29.0) * 0.019 * resolved * face;
	// Paint oxidation has a vertical direction; localized salt follows the hoops.
	float at_angle = a / 6.2831853;
	float brush_texture = texture(microdetail, vec2(at_angle*2.0, local_pos.y * 1.74)).b - 0.50;
	float hoop_shadow = 0.0;
	for (int i = 0; i < 4; i++) {
		float seam_y = i == 0 ? -0.48 : (i == 1 ? -0.23 : (i == 2 ? 0.39 : 0.51));
		float stripe = (1.0 - smoothstep(0.020,0.10,abs(local_pos.y-seam_y))) *
			(0.24 + 0.76*pow(sin(a*11.0+float(i)*1.3)*0.5+0.5,5.0));
		hoop_shadow = max(hoop_shadow,stripe);
	}
	float collar = (1.0-smoothstep(0.01,0.088,abs(length(local_pos.xz)-0.335)));
	float rim_paint = cap_style ? collar * 0.12 : 0.0;
	float brush_fade = face * resolved * (0.5 + 0.5*wear_strength);
	vec3 enamel = mix(paint_color, faded_color, fade * face * wear_strength + rim_paint);
	enamel = mix(enamel, salt_color, clamp(salt + hoop_shadow * face * 0.071, 0.0, 0.41));
	// Broken mineral runoff spans several pixels at eye distance, but leaves the
	// water-level readout alone (it uses a different material).
	float coating = sin(a*2.0-1.6) * 0.26 + cos(a*5.0+h*4.3)*0.18 + sin(a*9.0+h*2.5)*0.08;
	float runout = smoothstep(0.13,0.48,coating);
	float service_side = pow(max(0.0,cos(a-1.57)),12.0);
	float touch = service_side * (1.0-smoothstep(0.19,0.46,abs(h-0.58))) * face * 0.20;
	float dried_scale = hoop_shadow * runout * (0.030+0.083*lower) * face;
	enamel = mix(enamel, salt_color, dried_scale);
	enamel = mix(enamel, faded_color, touch * 0.43);
	enamel *= 1.0 - lower * face * 0.07 + brush * wear_strength + brush_texture * brush_fade * 0.21;
	ALBEDO = enamel;
	// Painted metal, not a mirror: the blue survives simple sky/ambient lighting.
	METALLIC = mix(0.21, 0.09, salt);
	ROUGHNESS = clamp(0.57 + salt * 0.35 + fade * 0.12 - brush + brush_texture * brush_fade * 0.18 + dried_scale*0.40 - touch*0.08, 0.51, 0.80);
	SPECULAR = 0.38;
}
