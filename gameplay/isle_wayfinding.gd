extends RefCounted
## Low-key directional signs at trail decisions, distinct from endpoint names.
## Builder is cosmetic: no collision, player state, interaction or input.

const Housing = preload("res://gameplay/isle_housing_layout.gd")
const GROUP_NAME := &"IsleForkSigns"
const SITES := [
	# Northeast shoulder: leave the market queue and the approaches clear.
	{"id": &"StarterUplandFork", "at": Vector2(3.65,6.20), "approach": Vector2(2.12,3.54), "pivot": Vector2(2.35,4.20),
		"ways": [["На холм", Vector2(1.92,5.85), Color("#315e57")],
			["Восточная бухта", Vector2(4.55,4.81), Color("#315963")]]},
	{"id": &"NorthlandWestFork", "at": Vector2(-8.18,33.10), "approach": Vector2(-7.23,30.0), "pivot": Vector2(-7.12,34.10),
		"ways": [["Ветровой кряж", Vector2(-13.1,36.0), Color("#694b48")],
			["Зелёная низина", Vector2(-2.44,40.12), Color("#375d4a")],
			["Посёлок", Housing.JUNCTION, Color("#73594b")]]},
	{"id": &"VillageTurn", "at": Housing.SIGN, "approach": Vector2(-3.52,38.70), "pivot": Housing.JUNCTION,
		"ways": [["Посёлок", Housing.STREET[1], Color("#73594b")]]},
	{"id": &"NorthlandCoveFork", "at": Vector2(-1.20,46.94), "approach": Vector2(-1.65,43.35), "pivot": Vector2(-0.15,48.92),
		"ways": [["Дальняя бухта", Vector2(7.5,47.6), Color("#345b65")],
			["Северный мыс", Vector2(-0.15,56.0), Color("#645738")]]}
]

static func populate(parent: Node3D, terrain_height: Callable) -> Node3D:
	if not is_instance_valid(parent) or not terrain_height.is_valid():
		return null
	var existing := parent.get_node_or_null(NodePath(String(GROUP_NAME))) as Node3D
	if existing != null:
		return existing
	var group := Node3D.new()
	group.name = GROUP_NAME
	parent.add_child(group)
	var timber := _paint(Color("#614737"), 0.94)
	var rim := _paint(Color("#a37b53"), 0.88)
	var zinc := _paint(Color("#b39a69"), 0.52, 0.24)
	for site in SITES:
		var at: Vector2 = site["at"]
		var value: Variant = terrain_height.call(at)
		if not (value is float or value is int) or not is_finite(float(value)) or float(value) < -0.10:
			continue
		var approach: Vector2 = site["approach"]
		var pivot: Vector2 = site["pivot"]
		var forward := (pivot - approach).normalized()
		var normal := (approach - at).normalized()
		var post := Node3D.new()
		post.name = site["id"]
		post.position = Vector3(at.x, float(value), at.y)
		post.rotation.y = atan2(normal.x, normal.y)
		group.add_child(post)
		_box(post, Vector3(0,0.82,0), Vector3(0.092,1.76,0.10), timber)
		_box(post, Vector3(0,1.698,0), Vector3(0.117,0.048,0.114), rim)
		_box(post, Vector3(0,0.025,0), Vector3(0.155,0.105,0.154), timber)
		var routes: Array = site["ways"]
		for row in routes.size():
			var way: Array = routes[row]
			var label := "%s  %s" % [_arrow(pivot, way[1], forward), way[0]]
			_board(post, 1.54 - 0.28 * float(row), label, _paint(way[2], 0.84), rim, zinc)
	return group

static func _arrow(origin: Vector2, target: Vector2, forward: Vector2) -> String:
	var direction := target - origin
	var right := Vector2(-forward.y, forward.x)
	var turn := atan2(direction.dot(right), direction.dot(forward))
	var index := posmod(roundi(rad_to_deg(turn) / 45.0), 8)
	return ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"][index]

static func _board(post: Node3D, y: float, words: String, paint: StandardMaterial3D, rim: Material, zinc: Material) -> void:
	_box(post, Vector3(0,y,0.063), Vector3(1.33,0.225,0.042), rim)
	for side: int in [-1,1]:
		_box(post, Vector3(float(side)*0.615,y,0.098), Vector3(0.016,0.018,0.008), zinc)
	var nameplate := preload("res://gameplay/boardwalk_print/printed_sign.gd").new()
	nameplate.text = words
	nameplate.position = Vector3(0,y,0.0935)
	nameplate.painted_face_size = Vector2(1.266, 0.174)
	nameplate.painted_face_color = paint.albedo_color
	nameplate.pixel_size = 0.00242
	nameplate.font_size = 32
	nameplate.outline_size = 2
	nameplate.modulate = Color("#fff1cc")
	nameplate.outline_modulate = Color("#213534dc")
	nameplate.no_depth_test = false
	nameplate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	post.add_child(nameplate)

static func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.material_override = material
	part.position = at
	parent.add_child(part)

static func _paint(color: Color, roughness: float, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material
