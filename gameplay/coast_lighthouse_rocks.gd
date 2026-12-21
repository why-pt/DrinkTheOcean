extends Node3D
## Cosmetic replacement for the lighthouse's circular pedestal.
## Add under the island at the SAME p as the tower, and skip only the pedestal cylinder.
## Original envelope: bottom y=-0.17, maximum radius 2.2 m, cap y=0.83.
## No jump path, fixtures, colliders, or implication of an accessible tower.

const StoneGrain = preload("res://gameplay/coast_surface_stone.gdshader")
const RUST := Color("#856c60")
const SHALE := Color("#675859")
const SANDSTONE := Color("#a5886f")
const BED := Color("#b09a81")
const SEGMENTS := 17

var style_seed := 563

func _ready() -> void:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = style_seed
	var angles := PackedFloat32Array()
	var edges := PackedFloat32Array()
	var offsets := PackedFloat32Array()
	for i in SEGMENTS:
		angles.append(TAU * float(i) / float(SEGMENTS) + rng.randf_range(-0.070, 0.070))
		edges.append(rng.randf_range(0.90, 1.0))
		offsets.append(rng.randf_range(-0.076, 0.076))
	var heights := [-0.17, 0.02, 0.27, 0.30, 0.51, 0.55, 0.72, 0.83]
	var radii := [2.19, 2.09, 1.76, 1.725, 1.49, 1.445, 1.25, 1.12]
	var pigments := [SHALE, RUST, SHALE.darkened(0.065), SANDSTONE, BED, RUST.lightened(0.10), SANDSTONE]
	for layer in range(heights.size() - 1):
		for i in SEGMENTS:
			var j := (i + 1) % SEGMENTS
			var a := _edge(i, layer, heights, radii, angles, edges, offsets)
			var b := _edge(j, layer, heights, radii, angles, edges, offsets)
			var c := _edge(j, layer + 1, heights, radii, angles, edges, offsets)
			var d := _edge(i, layer + 1, heights, radii, angles, edges, offsets)
			var color: Color = pigments[layer]
			color = color.lerp(RUST, 0.12 + 0.07 * sin(float(i) * 2.37))
			var tint := 0.06 * sin(float(i) * 3.19 + float(layer) * 0.95)
			color = color.lightened(maxf(0.0, tint)).darkened(maxf(0.0, -tint))
			_tri(builder, a, b, d, color)
			_tri(builder, b, c, d, color.darkened(0.045 if i % 2 == 0 else 0.012))
	for i in SEGMENTS:
		var j := (i + 1) % SEGMENTS
		var last := heights.size() - 1
		var outside_a := _edge(i, last, heights, radii, angles, edges, offsets)
		var outside_b := _edge(j, last, heights, radii, angles, edges, offsets)
		var inner_a := Vector3(cos(angles[i]), 0, sin(angles[i])) * 0.713 + Vector3.UP * 0.83
		var inner_b := Vector3(cos(angles[j]), 0, sin(angles[j])) * 0.713 + Vector3.UP * 0.83
		_tri(builder, outside_a, outside_b, inner_b, BED.darkened(0.055 + float(i % 4) * 0.022))
		_tri(builder, outside_a, inner_b, inner_a, SANDSTONE.lightened(0.045))
		_tri(builder, inner_a, inner_b, Vector3.UP * 0.83, SANDSTONE)
	for i in 7:
		var theta := TAU * float(i) / 7.0 + rng.randf_range(-0.20, 0.20)
		var radius := rng.randf_range(1.43, 1.72)
		var center := Vector3(cos(theta) * radius, -0.035, sin(theta) * radius)
		var extents := Vector3(rng.randf_range(0.23, 0.34), rng.randf_range(0.26, 0.42), rng.randf_range(0.24, 0.38))
		_shard(builder, center, extents, theta + 0.19, RUST.lerp(SHALE, rng.randf_range(0.05, 0.56)))
	builder.generate_normals()
	var finish := ShaderMaterial.new()
	finish.shader = StoneGrain
	finish.set_shader_parameter("vertex_tint", true)
	var rock := MeshInstance3D.new()
	rock.mesh = builder.commit()
	rock.material_override = finish
	add_child(rock)

func _edge(i: int, layer: int, heights: Array, radii: Array, angles: PackedFloat32Array, edges: PackedFloat32Array, offsets: PackedFloat32Array) -> Vector3:
	var t := float(layer) / float(heights.size() - 1)
	var angle := angles[i] + 0.045 * sin(t * PI) * sin(float(i) * 3.3)
	var radius: float = radii[layer] * edges[i] * (1.0 + 0.033 * sin(t * PI) * sin(float(i) * 4.7))
	var height: float = heights[layer]
	height += offsets[i] * sin(t * PI)
	return Vector3(cos(angle) * radius + 0.065 * t, height, sin(angle) * radius - 0.045 * t)

func _shard(builder: SurfaceTool, center: Vector3, extent: Vector3, rotation: float, color: Color) -> void:
	var sides := 5
	var leaning := Vector3(cos(rotation), 0.10, sin(rotation)) * 0.12
	var peak := center + leaning + Vector3.UP * extent.y
	for i in sides:
		var a := rotation + TAU * float(i) / float(sides)
		var b := rotation + TAU * float((i + 1) % sides) / float(sides)
		var a_foot := center + Vector3(cos(a) * extent.x, -0.13, sin(a) * extent.z)
		var b_foot := center + Vector3(cos(b) * extent.x, -0.13, sin(b) * extent.z)
		var a_belt := center + (a_foot - center) * 0.82 + leaning * 0.3 + Vector3.UP * (0.12 + extent.y * 0.30)
		var b_belt := center + (b_foot - center) * 0.82 + leaning * 0.3 + Vector3.UP * (0.12 + extent.y * 0.30)
		_tri(builder, a_foot, b_foot, a_belt, color.darkened(0.11))
		_tri(builder, b_foot, b_belt, a_belt, color)
		_tri(builder, a_belt, b_belt, peak, color.lightened(0.08 + 0.07 * sin(a)))

func _tri(builder: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	builder.set_color(color)
	builder.add_vertex(a)
	builder.add_vertex(b)
	builder.add_vertex(c)
