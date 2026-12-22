extends Label3D
## Logical Label3D remains the accessible text/state contract. Only the opaque,
## texture-printed enamel mesh draws. No depth-disabled glyphs or transparent decals.
const Metrics = preload("glyph_metrics.gd")
const Atlas = preload("glyphs.png")
const PrintShader = preload("print_face.gdshader")
const Canvas = preload("cashier_canvas.png")
static var _atlas: Image
## Physical sign-face override; fixed at construction, not used for live displays.
var painted_face_size := Vector2.ZERO
## Baked RGB artwork for fixed, individually styled boards. The text is still
## kept for scripts and accessibility, but no second face is rendered.
var painted_face_art: Texture2D
var painted_face_depth := 0.014
var painted_face_color := Color.TRANSPARENT
var _face: MeshInstance3D
var _box: BoxMesh
var _mat: ShaderMaterial
var _last := "\u0001"
var _last_px := -1.0
var _last_color := Color.TRANSPARENT
var _clock := 0.0

func _ready() -> void:
 layers = 0
 cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 sync()
 if painted_face_art:
  set_process(false)

func _process(delta: float) -> void:
 _clock += delta
 if _clock >= 0.12:
  _clock = 0.0
  sync()

func sync() -> void:
 if _mat and _last_color != modulate:
  _apply_ink()
 if text == _last and is_equal_approx(pixel_size, _last_px):
  return
 _last = text
 _last_px = pixel_size
 if text.is_empty():
  if _face: _face.hide()
  return
 if not _face:
  _face = MeshInstance3D.new()
  _face.name = "PrintedEnamel"
  _box = BoxMesh.new()
  _face.mesh = _box
  _mat = ShaderMaterial.new()
  _mat.shader = PrintShader
  _mat.set_shader_parameter("letter_mask",painted_face_art == null)
  _apply_ink()
  _face.material_override = _mat
  _face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  add_child(_face)
 _face.visible = true
 _face.visibility_range_end = visibility_range_end
 _face.visibility_range_end_margin = visibility_range_end_margin
 if painted_face_art and painted_face_size.x > 0.0 and painted_face_size.y > 0.0:
  _box.size = Vector3(painted_face_size.x,painted_face_size.y,painted_face_depth)
  _face.position.z = 0.0005 - painted_face_depth * 0.5
  _mat.set_shader_parameter("sheet_size",painted_face_size)
  _mat.set_shader_parameter("ink_map",painted_face_art)
  return
 if not _atlas:
  _atlas = Atlas.get_image()
  if _atlas.is_compressed(): _atlas.decompress()
  _atlas.convert(Image.FORMAT_RGBA8)
 var lines := text.split("\n")
 var widest := 1
 var physical_width := 0.0
 for line in lines:
  var total := 0
  for c in line:
   var g: Array = Metrics.DATA.get(c, Metrics.DATA["?"])
   total += int(g[3])
  widest = maxi(widest,total)
  physical_width = maxf(physical_width, ThemeDB.fallback_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x * pixel_size)
 var w := mini(2048, widest + 14)
 var h := mini(320, lines.size()*58)
 if painted_face_size.x > 0.0 and painted_face_size.y > 0.0:
  w = mini(2048, maxi(w, roundi(float(h) * painted_face_size.aspect())))
 var img := Image.create_empty(w,h,false,Image.FORMAT_RGBA8)
 img.fill(Color.BLACK)
 for i in mini(lines.size(),5):
  var row: String = lines[i]
  var used := 0
  for c in row:
   used += int(Metrics.DATA.get(c,Metrics.DATA["?"])[3])
  var pen := (w - used) >> 1
  for c in row:
   var g: Array = Metrics.DATA.get(c,Metrics.DATA["?"])
   var gw := int(g[2])
   img.blend_rect(_atlas,Rect2i(int(g[0]),int(g[1])+3,gw,58),Vector2i(pen+int(g[4]),58*i))
   pen += int(g[3])
 # Store stroke coverage; the material preserves live quote, warning and rank colors.
 if img.get_width() > 512:
  img.resize(512,maxi(8,roundi(float(h)*512.0/w)),Image.INTERPOLATE_LANCZOS)
 # Linear R8 keeps sub-pixel coverage and uses 1/4 of the old RGBA storage.
 img.convert(Image.FORMAT_R8)
 img.generate_mipmaps()
 var board_size := Vector2(maxf(.012,physical_width), maxf(.012,font_size * pixel_size * lines.size() * .99))
 if painted_face_size.x > 0.0 and painted_face_size.y > 0.0:
  board_size = painted_face_size
 _box.size = Vector3(board_size.x,board_size.y,.014)
 _face.position.z = -.0065
 _mat.set_shader_parameter("sheet_size",board_size)
 _mat.set_shader_parameter("coverage_map",ImageTexture.create_from_image(img))

func _apply_ink() -> void:
 _last_color = modulate
 _mat.set_shader_parameter("ink_tint",modulate)
 var tone := Color("#f5dfb2") if modulate.get_luminance() < 0.30 else Color("#214e55")
 if painted_face_color.a > 0.0:
  tone = painted_face_color
 _mat.set_shader_parameter("backing",tone)

static func cashier(parent: Node3D, at: Vector3) -> void:
 var banner := MeshInstance3D.new()
 banner.name = "PrintedCashierBanner"
 var wood := StandardMaterial3D.new()
 wood.albedo_color = Color("#936748")
 var board_size := Vector2(1.95,.49)
 var board := BoxMesh.new()
 board.size = Vector3(board_size.x,board_size.y,.04)
 banner.mesh = board
 var paint := ShaderMaterial.new()
 paint.shader = PrintShader
 paint.set_shader_parameter("sheet_size",board_size)
 paint.set_shader_parameter("ink_map",Canvas)
 paint.set_shader_parameter("both_faces",true)
 banner.material_override = paint
 banner.position = at+Vector3(0,2.67,.41)
 parent.add_child(banner)
 for side in [-1,1]:
  var mast := MeshInstance3D.new()
  var post := CylinderMesh.new()
  post.top_radius=.027
  post.bottom_radius=.034
  post.height=1.19
  post.radial_segments=10
  mast.mesh=post
  mast.material_override=wood
  mast.position=at+Vector3(.65*side,2.305,.36)
  parent.add_child(mast)
