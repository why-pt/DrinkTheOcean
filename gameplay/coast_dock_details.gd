extends Node3D
## Lightweight wear laid directly over selected TradeIsland pier planks.
## Default layout matches the 22-plank pier in efim_look_work.

@export var plank_origin := Vector3(3.92, 0.103, -3.08)
@export var plank_count := 22
@export var spacing := 0.168
@export var plank_height := 0.095

func _ready() -> void:
	var batch := SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	batch.set_smooth_group(-1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6473
	for i in plank_count:
		var variance := sin(float(i) * 5.29)
		var center := plank_origin + Vector3(variance * 0.014, plank_height * 0.5 + 0.0007, -float(i) * spacing)
		var angle := variance * 0.018
		for side: int in [-1, 1]:
			if (i + side + 5) % 4 == 0:
				# Tapered grain split from an edge, different lengths on each plank.
				var z := rng.randf_range(-0.027, 0.032)
				var edge := Vector2(side * 0.502, z)
				var bend := Vector2(side * rng.randf_range(0.437, 0.472), z + 0.009)
				var tail := Vector2(side * rng.randf_range(0.365, 0.429), z + 0.006)
				_wear(batch, center, angle, [edge, bend, tail], 0.012, Color("#6a4b39"))
			if i % 3 == (side + 4) % 3:
				# Sun-bleached scuffs, broken just before nail rows and board gaps.
				var x := side * rng.randf_range(0.16, 0.28)
				var z := rng.randf_range(-0.046, 0.044)
				_wear(batch, center, angle, [Vector2(x - 0.041, z), Vector2(x, z + 0.008),
					Vector2(x + 0.085, z + 0.004)], 0.008, Color("#d0ae7c"))
	batch.generate_normals()
	var surface := StandardMaterial3D.new()
	surface.vertex_color_use_as_albedo = true
	surface.vertex_color_is_srgb = true
	surface.roughness = 0.88
	surface.cull_mode = BaseMaterial3D.CULL_DISABLED
	var details := MeshInstance3D.new()
	details.mesh = batch.commit()
	details.material_override = surface
	details.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(details)

func _wear(tool: SurfaceTool, center: Vector3, yaw: float, points: Array[Vector2], width: float, tint: Color) -> void:
	var half := width * 0.5
	var normal := (points[2] - points[0]).normalized().orthogonal()
	var low := points[1] - normal * half
	var high := points[1] + normal * half
	for p: Vector2 in [points[0], low, high, points[2], high, low]:
		tool.set_color(tint)
		tool.add_vertex(center + Vector3(p.x, 0, p.y).rotated(Vector3.UP, yaw))
