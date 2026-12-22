extends Node3D
## Real ocean target and optional authoritative, preformatted measurement.
## No collision, input, economy or progress state is changed by the sign.

const Glyphs = preload("res://gameplay/boardwalk_print/glyphs.png")
const GlyphMetrics = preload("res://gameplay/boardwalk_print/glyph_metrics.gd")
const Enamel = preload("res://gameplay/ocean_goal_face.gdshader")
const TITLE := "ЦЕЛЬ: ПРОДАТЬ ОКЕАН"
const Base := preload("res://gameplay/trade_base_layout.gd")
const Map := preload("res://gameplay/open_map.gd")
const Printed := preload("res://gameplay/boardwalk_print/printed_sign.gd")
const TARGET := "≈1 335 000 000 км³"
const FACE := Vector3(1.17, 0.471, 0.022)
const MASK_WIDTH := 768
const FACE_MASK_HEIGHT := 310
const LIVE_MASK_HEIGHT := 78
static var _glyph_atlas: Image
static var _fixed_ink: ImageTexture
var _live_ink: ImageTexture
var _measurement_text := ""

func _ready() -> void:
	var at := Base.START_BOARD
	position = Vector3(at.x, Map.ground_y(at), at.y)
	var navy := _material("#224452")
	var cream := _material("#f1dfb6")
	var brown := _material("#865539")
	for x: float in [-0.45, 0.45]:
		# Both uprights now attach to the back of the thick cream frame, not
		# above the printed face. Keep the same world location and footprint.
		_box(Vector3(x, 0.76, -0.068), Vector3(0.068, 1.52, 0.075), brown)
		_box(Vector3(x, 0.028, -0.068), Vector3(0.18, 0.056, 0.15), navy)
	_box(Vector3(0, 0.875, 0), Vector3(1.23, 0.53, 0.071), cream)
	# Readable from either initial player position. Nothing here is an intake
	# button: the marked wet shore remains the only place to collect water.
	var top := _box(Vector3(0, 1.345, 0), Vector3(1.23, .36, .071), navy)
	top.name = "WorkIslandDirectionsFrame"
	var route := Printed.new()
	route.name = "WorkIslandDirections"
	route.text = "1. ВОДА ←\n2. В БАК • 3. НА КАССУ"
	route.painted_face_color = Color("#225d62")
	route.painted_face_size = Vector2(1.17,.303)
	route.modulate = Color("#fff1cc")
	route.position = Vector3(0,1.345,.043)
	add_child(route)

	if not _fixed_ink:
		var fixed := Image.create_empty(MASK_WIDTH, FACE_MASK_HEIGHT, false, Image.FORMAT_RGBA8)
		fixed.fill(Color.BLACK)
		_print_row(fixed, TITLE, Vector2i(418, 62), 545, 83)
		_print_row(fixed, TARGET, Vector2i(384, 171), 678, 123)
		fixed.convert(Image.FORMAT_R8)
		fixed.generate_mipmaps()
		_fixed_ink = ImageTexture.create_from_image(fixed)
	_refresh_measurement()
	var paint := ShaderMaterial.new()
	paint.shader = Enamel
	paint.set_shader_parameter("sheet_size", Vector2(FACE.x, FACE.y))
	paint.set_shader_parameter("fixed_ink", _fixed_ink)
	paint.set_shader_parameter("live_ink", _live_ink)
	_box(Vector3(0, 0.875, 0.037), FACE, paint).name = "OceanPrintedFace"

func update_measurement_label(text: String) -> void:
	if _measurement_text == text:
		return
	_measurement_text = text
	if is_node_ready():
		_refresh_measurement()

func _refresh_measurement() -> void:
	var mask := Image.create_empty(MASK_WIDTH, LIVE_MASK_HEIGHT, false, Image.FORMAT_RGBA8)
	mask.fill(Color.BLACK)
	if not _measurement_text.is_empty():
		_print_row(mask, _measurement_text, Vector2i(MASK_WIDTH / 2, LIVE_MASK_HEIGHT / 2), 685, 73)
	mask.convert(Image.FORMAT_R8)
	mask.generate_mipmaps()
	if _live_ink:
		_live_ink.update(mask)
	else:
		_live_ink = ImageTexture.create_from_image(mask)

static func _print_row(target: Image, words: String, anchor: Vector2i, max_width: int, max_height: int) -> void:
	if not _glyph_atlas:
		_glyph_atlas = Glyphs.get_image()
		if _glyph_atlas.is_compressed():
			_glyph_atlas.decompress()
		_glyph_atlas.convert(Image.FORMAT_RGBA8)
	var advance := 0
	for letter in words:
		var glyph: Array = GlyphMetrics.DATA.get(letter, GlyphMetrics.DATA["?"])
		advance += int(glyph[3])
	var line := Image.create_empty(maxi(advance + 14, 14), 58, false, Image.FORMAT_RGBA8)
	line.fill(Color.BLACK)
	var pen := 7
	for letter in words:
		var glyph: Array = GlyphMetrics.DATA.get(letter, GlyphMetrics.DATA["?"])
		line.blend_rect(_glyph_atlas, Rect2i(int(glyph[0]), int(glyph[1]) + 3, int(glyph[2]), 58),
			Vector2i(pen + int(glyph[4]), 0))
		pen += int(glyph[3])
	var factor := minf(float(max_width) / line.get_width(), float(max_height) / line.get_height())
	line.resize(maxi(1, roundi(line.get_width() * factor)), maxi(1, roundi(line.get_height() * factor)),
		Image.INTERPOLATE_LANCZOS)
	var top_left := anchor - Vector2i(line.get_width() * 0.5, line.get_height() * 0.5)
	target.blit_rect(line, Rect2i(Vector2i.ZERO, line.get_size()), top_left)

func _box(at: Vector3, sides: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = sides
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func _material(hex_color: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(hex_color)
	mat.roughness = 0.82
	return mat
