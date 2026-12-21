extends Node3D
## Tailored fabric canopy; one mesh per stand, no interaction or colliders.
const MICRODETAIL = preload("res://gameplay/surface_microdetail.png")
const CLOTH := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D microdetail : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world_p;
void vertex() { world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float n(vec2 p) {
	p = fract(p * vec2(0.1031,0.1099));
	p += dot(p,p.yx+19.19);
	return fract(p.x*p.y);
}
float cloth_cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(n(i),n(i+vec2(1,0)),f.x),mix(n(i+vec2(0,1)),n(i+vec2(1,1)),f.x),f.y);
}
void fragment() {
	vec2 world_cloth = world_p.xz * vec2(1.9, 2.55);
	float thread = texture(microdetail, world_cloth).g - 0.52;
	float bleaching = cloth_cloud(world_cloth * 2.3 + world_p.y * 1.1);
	float wash = smoothstep(0.45,0.87,bleaching);
	vec2 fiber = UV * vec2(132.0,95.0);
	float detail_fade = 1.0 - smoothstep(0.18,0.8,max(fwidth(fiber.x),fwidth(fiber.y)));
	float weave = (cos(fiber.x * 6.2832) * sin(fiber.y * 6.2832) * 0.018
		+ cos(fiber.y * 6.2832) * 0.014) * detail_fade;
	float seam = (1.0-smoothstep(0.010,0.038,abs(UV.x-0.965)))
		+ (1.0-smoothstep(0.008,0.028,abs(UV.x-0.022))) * 0.49;
	float shade = 0.93 + 0.062 * sin(UV.y * 4.3) - seam * 0.060 + (bleaching - 0.5) * 0.093;
	float hem = smoothstep(0.82,0.925,UV.y) * (1.0 - smoothstep(0.961,0.996,UV.y));
	float stitch = (1.0-smoothstep(0.11,0.20,abs(fract(UV.x*18.0)-0.5))) * hem
		* (1.0-smoothstep(0.18,0.66,fwidth(UV.x*18.0)));
	ALBEDO = mix(COLOR.rgb, vec3(0.91,0.86,0.74), wash * 0.076) * (shade+weave+thread*0.15) + COLOR.rgb * stitch * 0.065;
	ROUGHNESS = clamp(0.86 + weave*0.55 + thread*0.16 + wash*0.05, 0.74, 0.98);
	SPECULAR = 0.16;
}
"""
const STRIP_WIDTH := 0.209
const STRIPS := 8
const RUNS := 15
const WIDTH_STEPS := 5

func build(trim: Color, stripes: bool) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for i in STRIPS:
		var color := trim if not stripes or i % 2 == 0 else Color("#edd0a0")
		color = color.lightened(0.017 * sin(float(i) * 2.45))
		for side in [-1.0, 1.0]:
			for row in RUNS:
				for col in WIDTH_STEPS:
					var a := Vector2(float(col) / WIDTH_STEPS, float(row) / RUNS)
					var b := Vector2(float(col+1) / WIDTH_STEPS, float(row+1) / RUNS)
					_quad(tool, i, float(side), a, b, color, false)
			for row in 4:
				for col in WIDTH_STEPS:
					_quad(tool, i, float(side), Vector2(float(col)/WIDTH_STEPS,float(row)/4.0),
						Vector2(float(col+1)/WIDTH_STEPS,float(row+1)/4.0), color, true)
	tool.index()
	tool.generate_normals()
	var fabric_shader := Shader.new()
	fabric_shader.code = CLOTH
	var fabric := ShaderMaterial.new()
	fabric.shader = fabric_shader
	fabric.set_shader_parameter("microdetail", MICRODETAIL)
	var hanging := MeshInstance3D.new()
	hanging.mesh = tool.commit()
	hanging.material_override = fabric
	add_child(hanging)

func _quad(tool: SurfaceTool, strip: int, side: float, a: Vector2, d: Vector2, color: Color, valance: bool) -> void:
	var b := Vector2(d.x, a.y)
	var c := Vector2(a.x, d.y)
	# Opposite winding for the mirrored slopes so visible normals point outward.
	var points := PackedVector2Array([a,b,d,a,d,c]) if side > 0 else PackedVector2Array([a,d,b,a,c,d])
	for uv in points:
		var x := (float(strip) + uv.x - float(STRIPS) * 0.5) * STRIP_WIDTH
		var seam_sag := 0.018 * sin(uv.x * PI)
		var z := side * (0.597 if valance else uv.y * 0.597)
		var y := 1.982 - 0.19 * absf(z) / 0.597 - seam_sag * smoothstep(0.0, 0.54, absf(z))
		if valance:
			var dip := 0.064 + 0.047 * pow(sin(uv.x * PI), 0.65)
			y -= dip * uv.y
			z += side * 0.023 * uv.y
		var shade := color.darkened((0.07 * uv.y) if valance else (0.034 * uv.y))
		tool.set_color(shade)
		tool.set_uv(Vector2(uv.x, uv.y if valance else uv.y * 0.8))
		tool.add_vertex(Vector3(x, y, z))
