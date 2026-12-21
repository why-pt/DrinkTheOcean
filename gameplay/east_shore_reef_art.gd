extends Node3D
## Decorative wave-cut strata at the east cove. No wreck, loot, collision or nav.
## After parenting, pass OpenMap.ground_y and OpenMap.coast_distance Callables.

const WARM_STONE := Color("#a39680")
const SHADED_STONE := Color("#757c75")
const SALT_RIDGE := Color("#b5a68e")
const SUBTLE_ALGAE := Color("#6a796d")
const GRASS_DARK := Color("#4c6d55")
const GRASS_TIP := Color("#91955f")

## Optional shared world-space stone material. Enable its vertex tint uniform
## when available to preserve natural pigment/foot tones.
@export var stone_material: Material
var _rock_mesh: MeshInstance3D
var _rock_batch: SurfaceTool
var _grass_batch: SurfaceTool
var _ground: Callable
var _coast: Callable
var _art_nodes: Array[MeshInstance3D] = []
var _placements: Array[Vector2] = []

func build(height_at: Callable, coast_distance: Callable) -> void:
	if not height_at.is_valid() or not coast_distance.is_valid():
		return
	_ground = height_at
	_coast = coast_distance
	for child in _art_nodes:
		remove_child(child)
		child.queue_free()
	_art_nodes.clear()
	_placements.clear()
	_rock_batch = _begin()
	_grass_batch = _begin()

	# One seaward-to-landward sweep on the lee side; the brown path ends ~x=12.5.
	_spine(_along_east_rim(4.66, 1.20), Vector2(0.52, 0.75), 1.50, -0.29, 0)
	_spine(_along_east_rim(5.31, 0.91), Vector2(0.50, 0.52), 0.96, 0.26, 1)
	_spine(_along_east_rim(5.82, 0.69), Vector2(0.43, 0.45), 0.55, -0.21, 2)
	_spine(_along_east_rim(4.12, 1.39), Vector2(0.27, 0.43), 0.42, 0.17, 3)
	_spine(_along_east_rim(6.10, 0.49), Vector2(0.26, 0.39), 0.31, -0.23, 4)
	_spine(_along_east_rim(6.47, 0.79), Vector2(0.31, 0.48), 0.32, 0.11, 5)

	for j in 9:
		var z := 5.19 + j * 0.126
		var distance := -0.025 + 0.17 * sin(j * 2.71)
		_grass(_along_east_rim(z, distance), j)
	_finish(_rock_batch, &"East_Reef_Sculpted", 0.91, false)
	_finish(_grass_batch, &"East_Sea_Grass", 0.73, true)

func _along_east_rim(z: float, distance: float) -> Vector2:
	# Solve against the actual polygon, not an old rounded visualization.
	var a := 13.0
	var b := 23.0
	for i in 16:
		var mid := 0.5 * (a + b)
		if float(_coast.call(Vector2(mid, z))) < distance:
			a = mid
		else:
			b = mid
	return Vector2(0.5 * (a + b), z)

## Near rocks have enough geometry for erosion silhouettes and smooth normals.
## Distinct type profiles are mixed by rock size; there are no repeated ring steps.
func _spine(at: Vector2, width: Vector2, height: float, turn: float, style: int) -> void:
	_placements.append(at)
	var sand := float(_ground.call(at))
	var origin := Vector3(at.x, sand - 0.17, at.y)
	var slices := 48 if style < 2 else 32
	var stacks := 32 if style < 2 else 20
	for row in stacks:
		var low := float(row) / stacks
		var high := float(row + 1) / stacks
		for col in slices:
			var a := turn + TAU * float(col) / slices
			var b := turn + TAU * float(col + 1) / slices
			_rock_vertex(origin, width, height, style, a, low)
			_rock_vertex(origin, width, height, style, b, low)
			_rock_vertex(origin, width, height, style, a, high)
			if row < stacks - 1:
				_rock_vertex(origin, width, height, style, b, low)
				_rock_vertex(origin, width, height, style, b, high)
				_rock_vertex(origin, width, height, style, a, high)
	# Roots are buried, but close the unseen bottom as well.
	var base := origin + Vector3.DOWN * 0.012
	for col in slices:
		var a := turn + TAU * float(col) / slices
		var b := turn + TAU * float(col + 1) / slices
		var pa := origin + _sculpt(width, height, style, a, 0)
		var pb := origin + _sculpt(width, height, style, b, 0)
		for point in [pb, pa, base]:
			_rock_batch.set_normal(Vector3.DOWN)
			_rock_batch.set_uv(Vector2.ZERO)
			_rock_batch.set_color(SUBTLE_ALGAE)
			_rock_batch.add_vertex(point)

func _sculpt(width: Vector2, height: float, style: int, angle: float, level: float) -> Vector3:
	var t := clampf(level, 0.0, 1.0)
	var azimuth := style * 0.43
	var c := cos(angle)
	var z := sin(angle)
	var lower_body := 0.53 + 0.43 * sin(PI * (t * 0.73 + 0.105))
	# Preserve dense rings and continuous normals, but keep the prominent summit
	# broader before a short chipped brow. The second rock is a lower, rounder block.
	var roof_power := 5.42 if style == 0 else (7.0 if style == 1 else 4.10)
	var taper := pow(maxf(0.0, 1.0 - pow(t, roof_power)), 0.39 + 0.047 * (style % 3))
	var shoulder := exp(-pow((t - (0.65 + 0.12 * sin(angle + azimuth))) * 3.65, 2.0))
	var angular_lobes := 0.14 * sin(angle * 2.0 + azimuth + t * 1.25) + 0.092 * cos(angle * 3.0 - t * 3.6)
	var rim := lower_body * taper * (1.0 + angular_lobes + shoulder * cos(angle - 2.47 + azimuth) * 0.21)
	# West-facing oblique runoff split; its underside opens into a broader
	# asymmetric wave-cut bench, not a fully wrapped artificial groove.
	var drain_dir := 2.69 + azimuth * 0.68 + t * (0.60 if style == 0 else -0.83)
	var pocket_direction := pow(maxf(0.0, cos(angle - drain_dir)), 12.0)
	var scoop := pocket_direction * exp(-pow((t - 0.44 - 0.06 * z) * 2.9, 2.0)) * (0.22 if style == 0 else 0.17)
	var seam1 := (t - (0.48 + 0.15 * sin(angle + azimuth))) * 20.0
	var seam2 := (t - (0.72 + 0.12 * cos(angle * 1.0 - azimuth))) * 27.0
	var seam_mask := 0.27 + 0.73 * pow(maxf(0.0, sin(angle + 0.53 + azimuth)), 2.0)
	var scars := (exp(-seam1 * seam1) * 0.062 + exp(-seam2 * seam2) * 0.035) * seam_mask
	var cut := _west_cut(angle, t, style)
	var brow := smoothstep(0.64, 0.81, t) * (1.0 - smoothstep(0.94, 1.0, t))
	var broken_face := pow(maxf(0.0, cos(angle - 2.76 - azimuth)), 7.0)
	var chip := brow * broken_face * (0.10 if style < 2 else 0.045)
	var broken_rim_heading := 4.48 if style == 0 else 1.53 + azimuth
	var broken_rim := pow(maxf(0.0, cos(angle - broken_rim_heading + t * 0.15)), 8.0)
	var rockfall := exp(-pow((t - (0.86 if style == 0 else 0.76)) * 8.0, 2.0))
	chip += broken_rim * rockfall * (0.23 if style == 0 else (0.14 if style == 1 else 0.043))
	rim *= 1.0 - scoop - scars - cut - chip
	var variation := 1.0 if style == 0 else -1.0
	var lean_x := width.x * (-0.35 + 0.16 * cos(azimuth)) * t * t * variation
	var lean_z := width.y * (0.18 + 0.11 * sin(azimuth)) * t * t
	var plateau := 1.0 - pow(1.0 - t, 1.47 if style == 0 else 1.66)
	var y := height * (plateau * 0.88 + t * 0.078)
	var bedding := 0.101 * c + 0.075 * z * variation
	var shelf := -0.092 * pow(maxf(0.0, cos(angle - 0.77 + azimuth)), 2.0) * smoothstep(0.43, 0.88, t)
	# Lower shoulder runs obliquely into the sea; tiny opposite lift keeps the cap
	# silhouette irregular but never adds a new object or platform.
	var slab_tilt := cut * (0.11 * sin(angle - 0.37) - 0.05)
	y += height * taper * (bedding + shelf + slab_tilt + 0.029 * sin(angle * 2.0 + azimuth))
	var contour := 0.78 if style < 2 else 0.88
	var nx := signf(c) * pow(absf(c), contour)
	var nz := signf(z) * pow(absf(z), contour)
	return Vector3(width.x * nx * rim + lean_x, y, width.y * nz * rim + lean_z)

func _west_cut(angle: float, level: float, style: int) -> float:
	var heading := 3.18 + 0.17 * float(style % 3) - level * 0.36
	var facing := pow(maxf(0.0, cos(angle - heading)), 4.5)
	var depth_at := (0.34 + 0.10 * sin(angle + style))
	var profile := exp(-pow((level - depth_at) * 6.40, 2.0))
	var heel := smoothstep(0.11, 0.30, level)
	var power := 0.22 if style == 0 else (0.16 if style == 1 else 0.072)
	return facing * profile * heel * power

func _rock_vertex(origin: Vector3, width: Vector2, height: float, style: int, angle: float, level: float) -> void:
	var shape := _sculpt(width, height, style, angle, level)
	var normal := Vector3.UP
	if level < 0.999:
		var side := _sculpt(width, height, style, angle + 0.012, level) - _sculpt(width, height, style, angle - 0.012, level)
		var rise := _sculpt(width, height, style, angle, minf(1.0, level + 0.005)) - _sculpt(width, height, style, angle, maxf(0.0, level - 0.005))
		normal = rise.cross(side).normalized()
	var worldlike := origin + shape
	# Stable broad colour planes accent the new cut. Existing shared stone
	# finish supplies the fine grains; repeating vertex bands would fight it.
	var mottling := sin(shape.x * 5.7 + shape.z * 3.9 + shape.y * 2.6 + style) * 0.25
	mottling += cos(shape.x * 7.1 - shape.z * 4.8 + shape.y * 3.4) * 0.095
	var light := clampf(0.61 + mottling * 0.32 + normal.y * 0.19, 0.32, 0.86)
	var tone := SHADED_STONE.lerp(WARM_STONE, light)
	var high_face := clampf(normal.y, 0.0, 1.0)
	var dry_plane := smoothstep(0.36, 0.77, level) * (0.085 + 0.16 * high_face)
	tone = tone.lerp(SALT_RIDGE, dry_plane)
	var exposure := _west_cut(angle, level, style)
	var undercut := exposure * (0.74 - high_face * 0.43)
	tone = tone.lerp(SUBTLE_ALGAE, clampf(undercut * 0.39, 0.0, 0.13))
	var damp := (1.0 - smoothstep(0.04, 0.35, level)) * (0.24 + 0.16 * sin(angle + style))
	tone = tone.lerp(SUBTLE_ALGAE, damp)
	_rock_batch.set_normal(normal)
	_rock_batch.set_color(tone)
	_rock_batch.set_uv(Vector2(angle / TAU, level))
	_rock_batch.add_vertex(worldlike)

func set_stone_material(value: Material) -> void:
	stone_material = value
	if is_instance_valid(_rock_mesh):
		_rock_mesh.material_override = value

func _grass(at: Vector2, seed: int) -> void:
	var base := Vector3(at.x, float(_ground.call(at)) - 0.012, at.y)
	for stem in 5:
		var angle := seed * 1.43 + stem * 2.37
		var along := Vector3(cos(angle), 0, sin(angle))
		var across := Vector3(-sin(angle), 0, cos(angle))
		var h := 0.13 + (0.5 + 0.5 * sin(seed * 1.87 + stem * 2.42)) * 0.115
		var length := h * (0.43 + (stem % 3) * 0.25)
		var lower := base + along * (0.012 * stem)
		var previous_l := lower - across * 0.008
		var previous_r := lower + across * 0.008
		for i in range(1, 5):
			var t := float(i) / 4.0
			var point := lower + along * (length * t * t) + Vector3.UP * h * (1.38 * t - 0.38 * t * t)
			var width := 0.011 * (1.0 - t) * (1.1 + 0.25 * sin(t * PI))
			var l := point - across * width
			var r := point + across * width + Vector3.UP * width * 0.25
			_quad(_grass_batch, previous_l, previous_r, r, l, GRASS_DARK.lerp(GRASS_TIP, t - 0.2), GRASS_DARK.lerp(GRASS_TIP, t))
			previous_l = l
			previous_r = r

func _begin() -> SurfaceTool:
	var batch := SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	return batch

func _quad(batch: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, low: Color, high: Color) -> void:
	_triangle(batch, a, b, d, low, low, high)
	_triangle(batch, b, c, d, low, high, high)

func _triangle(batch: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tone_a: Color, tone_b: Color, tone_c: Color) -> void:
	batch.set_color(tone_a)
	batch.add_vertex(a)
	batch.set_color(tone_b)
	batch.add_vertex(b)
	batch.set_color(tone_c)
	batch.add_vertex(c)

func _finish(batch: SurfaceTool, title: StringName, roughness: float, doubled: bool) -> void:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = roughness
	material.cull_mode = BaseMaterial3D.CULL_DISABLED if doubled else BaseMaterial3D.CULL_BACK
	batch.set_material(material)
	if title == &"East_Sea_Grass":
		batch.generate_normals()
	else:
		batch.index()
	var item := MeshInstance3D.new()
	item.name = title
	item.mesh = batch.commit()
	if title == &"East_Reef_Sculpted":
		_rock_mesh = item
		item.material_override = stone_material
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(item)
	_art_nodes.append(item)
