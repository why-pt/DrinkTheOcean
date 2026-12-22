extends Node3D
## Grounded wooden frame plates, with no collision or gameplay state.
const Postcard = preload("res://economy/isle_photo_postcard.gd")
const Map = preload("res://gameplay/open_map.gd")
const Printed = preload("res://gameplay/boardwalk_print/printed_sign.gd")
const WOOD := Color("#9b724d")
const MARINE := Color("#306a6e")
const MINT := Color("#6f9c73")
const Glint = preload("res://gameplay/postcard_glint.gdshader")
const GLINT_MS := 430
const CAMERA_BRASS := Color("#a5814b")
const CAMERA_CASE := Color("#3d4241")
const CAMERA_GLASS := Color("#25363d")
var _plates: Array[Label3D] = []
var _rings: Array[MeshInstance3D] = []
var _last_mask := -1
var _glints: Array[MeshInstance3D] = []
var _glint_started: Array[int] = [-1,-1]

func _ready() -> void:
	name = &"FarBayPostcardMarkers"
	for site in Postcard.SITE_COUNT:
		var stand: Vector2 = Postcard.STANDS[site]
		var aim := (Vector2(Postcard.SUBJECTS[site])-stand).normalized()
		var marker := stand + aim.orthogonal()*1.34 - aim*0.40
		var base := _board(marker,-aim)
		_print(base, "%d · ФОТОПОЧТА" % (site+1), 0.94, 1.23, MARINE)
		_plates.append(_print(base, "СЪЁМКА", 0.94, 1.00, Color("#6e5442")))
		_rings.append(_ring(stand))
		_glints.append(_mounted_camera(marker, aim))
	# Existing east survey sign remains separate; this sign simply advertises the detour.
	var fork := _board(Vector2(36.76,44.78),Vector2(-0.74,0.38).normalized())
	_print(fork,"ОТКРЫТКА",0.94,1.20,MARINE)
	_print(fork,"К ПРИЧАЛУ →",0.94,0.97,Color("#6e5442"))
	apply_state(false, 0)

func apply_state(enabled: bool, mask: int) -> void:
	visible = enabled
	if not enabled:
		_last_mask = -1
		for i in _glints.size():
			_glint_started[i] = -1
			_glints[i].hide()
		set_process(false)
		return
	if mask == _last_mask:
		return
	var new_frames := mask & ~_last_mask if _last_mask >= 0 else 0
	_last_mask = mask
	for site in _plates.size():
		var taken := Postcard.has_shot(mask, site)
		_plates[site].text = "КАДР ПРИНЯТ" if taken else "СЪЁМКА"
		_plates[site].modulate = Color("#dff7bf") if taken else Color("#fff0cb")
		_plates[site].call(&"sync")
		(_rings[site].material_override as StandardMaterial3D).albedo_color = MINT if taken else Color("#d3b185")
		if (new_frames & (1 << site)) != 0:
			_glint_started[site] = Time.get_ticks_msec()
			var burst := _glints[site]
			(burst.material_override as ShaderMaterial).set_shader_parameter("strength", 0.95)
			burst.show()
			set_process(true)

func _process(_delta: float) -> void:
	var still_playing := false
	var now := Time.get_ticks_msec()
	for site in _glints.size():
		var elapsed := now - _glint_started[site]
		if _glint_started[site] < 0 or elapsed >= GLINT_MS:
			_glints[site].hide()
			_glint_started[site] = -1
			continue
		var envelope := float(elapsed) / GLINT_MS
		var flash := _glints[site].material_override as ShaderMaterial
		flash.set_shader_parameter("strength", pow(1.0-envelope, 1.65))
		flash.set_shader_parameter("spread", lerpf(0.43, 0.95, envelope))
		still_playing = true
	if not still_playing:
		set_process(false)

func _mounted_camera(at: Vector2, aim: Vector2) -> MeshInstance3D:
	# Fixed camera bolted above the wooden plate. Its presence does not put
	# anything into the crew's hands or alter the standing area/collision.
	var camera := Node3D.new()
	camera.name = "FixedPostcardCamera"
	camera.position = Vector3(at.x, Map.ground_y(at)+1.50, at.y)
	camera.rotation.y = atan2(aim.x, aim.y)
	add_child(camera)
	_box(camera, Vector3(0,-0.151,0), Vector3(0.13,0.18,0.11), CAMERA_BRASS)
	_box(camera, Vector3(0,0,0), Vector3(0.32,0.22,0.18), CAMERA_CASE)
	_box(camera, Vector3(0,0.10,0), Vector3(0.34,0.028,0.196), CAMERA_BRASS)
	_box(camera, Vector3(-0.078,0.027,0.102), Vector3(0.052,0.047,0.025), CAMERA_GLASS)
	_box(camera, Vector3(0.083,0.126,0.04), Vector3(0.05,0.026,0.05), CAMERA_BRASS)
	_box(camera, Vector3(0.089,0.034,-0.096), Vector3(0.065,0.042,0.012), MINT)
	_lens(camera, Vector3(0,-0.01,0.12), 0.092, 0.063, CAMERA_BRASS)
	_lens(camera, Vector3(0,-0.01,0.157), 0.074, 0.041, CAMERA_CASE)
	_lens(camera, Vector3(0,-0.01,0.181), 0.053, 0.018, CAMERA_GLASS)
	var shape := QuadMesh.new()
	shape.size = Vector2(0.96,0.96)
	var burst := MeshInstance3D.new()
	burst.name = "ConfirmedShutterGlint"
	burst.mesh = shape
	burst.position = Vector3(0.08,0.17,0.11)
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tint := ShaderMaterial.new()
	tint.shader = Glint
	burst.material_override = tint
	burst.visible = false
	camera.add_child(burst)
	return burst

func _lens(parent: Node3D, at: Vector3, radius: float, length: float, color: Color) -> void:
	var geometry := CylinderMesh.new()
	geometry.top_radius = radius
	geometry.bottom_radius = radius
	geometry.height = length
	geometry.radial_segments = 12
	var mesh := MeshInstance3D.new()
	mesh.mesh = geometry
	mesh.position = at
	mesh.rotation.x = PI * 0.5
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	finish.roughness = 0.65
	mesh.material_override = finish
	parent.add_child(mesh)

func _board(at: Vector2, toward: Vector2) -> Node3D:
	var board := Node3D.new()
	board.position = Vector3(at.x, Map.ground_y(at), at.y)
	board.rotation.y = atan2(toward.x, toward.y)
	add_child(board)
	for x: float in [-0.40,0.40]:
		_box(board,Vector3(x,0.66,0),Vector3(0.081,1.38,0.09))
	_box(board,Vector3(0,1.11,0.03),Vector3(1.04,0.48,0.11))
	return board

func _box(parent: Node3D, at: Vector3, size: Vector3, color := WOOD) -> void:
	var box := BoxMesh.new()
	box.size = size
	var item := MeshInstance3D.new()
	item.mesh = box
	item.position = at
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	finish.roughness = 0.90
	item.material_override = finish
	parent.add_child(item)

func _print(parent: Node3D, title: String, width: float, y: float, paint: Color) -> Label3D:
	var plate := Printed.new()
	plate.text = title
	plate.position = Vector3(0,y,0.100)
	plate.painted_face_size = Vector2(width,0.182)
	plate.painted_face_color = paint
	plate.font_size = 27
	plate.pixel_size = 0.0044
	plate.modulate = Color("#fff0cb")
	parent.add_child(plate)
	return plate

func _ring(stand: Vector2) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for quad in 28:
		# Broken chalk, not a bright navigation disc.
		if quad % 7 == 0:
			continue
		var a := Vector2.from_angle(quad*TAU/28.0)
		var b := Vector2.from_angle((quad+1)*TAU/28.0)
		for p: Vector2 in [a*0.86,b*0.86,b*0.92,a*0.86,b*0.92,a*0.92]:
			var at := stand+p
			surface.add_vertex(Vector3(at.x, Map.ground_y(at)+0.029, at.y))
	surface.generate_normals()
	var item := MeshInstance3D.new()
	item.mesh = surface.commit()
	var finish := StandardMaterial3D.new()
	finish.albedo_color = Color("#d3b185")
	finish.roughness = 0.94
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	item.material_override = finish
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(item)
	return item
