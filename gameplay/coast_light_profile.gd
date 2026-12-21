extends RefCounted

const SKY_FINISH = preload("res://gameplay/coast_sky_finish.gdshader")

## Trade-only lighting. Keep authored GLB materials and use cool fill so shaded
## toy silhouettes read without flattening their sun-facing facets.
static func configure(environment: Environment) -> void:
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#d1e6f5")
	environment.ambient_light_energy = 0.41
	environment.ambient_light_sky_contribution = 0.0
	var sky := environment.sky
	if sky == null:
		return
	var material := ShaderMaterial.new()
	material.shader = SKY_FINISH
	sky.sky_material = material

## Only apply this to the trade view or reset light colour on classic entry.
static func configure_sun(sun: DirectionalLight3D) -> void:
	sun.rotation_degrees = Vector3(-54.0, -37.0, 0.0)
	sun.light_energy = 0.61
	sun.light_color = Color("#ffeccf")

	# This island fits within 16 m. Concentrate the shadow map around the
	# play area instead of allocating it to the distant, unlit scenery.
	sun.directional_shadow_max_distance = 42.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_opacity = 0.84
