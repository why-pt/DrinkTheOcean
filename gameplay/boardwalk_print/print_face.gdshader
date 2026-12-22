shader_type spatial;
uniform sampler2D ink_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Stroke coverage is linear data. Treating it as sRGB thins the edges/mipmaps.
uniform sampler2D coverage_map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 sheet_size = vec2(1.0, 0.25);
uniform bool both_faces = false;
uniform bool letter_mask = false;
uniform vec4 ink_tint : source_color = vec4(1.0,0.94,0.83,1.0);
uniform vec4 backing : source_color = vec4(0.13,0.31,0.33,1.0);
varying vec2 sheet_uv;
varying float facing;
void vertex() {
 sheet_uv = VERTEX.xy / sheet_size * vec2(1.0, -1.0) + vec2(0.5);
 facing = NORMAL.z;
}
void fragment() {
 vec2 uv = sheet_uv;
 if (facing < 0.0) uv.x = 1.0 - uv.x;
 vec3 ink;
 if (letter_mask) {
  ink = mix(backing.rgb, ink_tint.rgb, texture(coverage_map, uv).r);
 } else {
  ink = texture(ink_map, uv).rgb;
 }
 vec3 edge = vec3(0.035,0.12,0.12);
 ALBEDO = ((facing > 0.9) || (both_faces && facing < -0.9)) ? ink : edge;
 EMISSION = 0.16 * ALBEDO;
 ROUGHNESS = 0.91;
}
