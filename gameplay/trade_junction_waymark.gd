extends Node3D
const Base=preload("res://gameplay/trade_base_layout.gd")
const Map=preload("res://gameplay/open_map.gd")
const Printed=preload("res://gameplay/boardwalk_print/printed_sign.gd")

func _ready() -> void:
	name=&"TradeJunctionSign"
	position=Vector3(Base.AT_SPLIT.x,Map.ground_y(Base.AT_SPLIT),Base.AT_SPLIT.y)
	rotation.y=PI
	_box(Vector3(0,.84,0),Vector3(.080,1.68,.092),Color("#835538"))
	# From the harbor approach (looking +Z), screen-right is negative X.
	# Keep signs physical and direct people to destinations, not stale spots.
	_board("3. КАССА "+_arrow(Base.REGISTER),1.46,Color("#376966"))
	_board("МАСТЕРСКАЯ "+_arrow(Base.WORKSHOP),1.15,Color("#9a6940"))
	_board("2. БАК "+_arrow(Base.TANK),.84,Color("#376b7f"))

func _arrow(target:Vector2) -> String:
	var direction:=target-Base.AT_SPLIT
	var angle:=atan2(-direction.x,direction.y)
	return ["↑","↗","→","↘","↓","↙","←","↖"][posmod(roundi(rad_to_deg(angle)/45.0),8)]

func _board(words:String,y:float,paint:Color)->void:
	_box(Vector3(0,y,.024),Vector3(1.18,.25,.064),Color("#9b7550"))
	var ink:=Printed.new()
	ink.text=words
	ink.modulate=Color("#fff1cc")
	ink.painted_face_color=paint
	ink.painted_face_size=Vector2(1.11,.20)
	ink.position=Vector3(0,y,.060)
	add_child(ink)

func _box(at: Vector3,dims: Vector3,c: Color) -> void:
	var shape:=BoxMesh.new()
	shape.size=dims
	var paint:=StandardMaterial3D.new()
	paint.albedo_color=c
	paint.roughness=.83
	var mesh:=MeshInstance3D.new()
	mesh.position=at
	mesh.material_override=paint
	mesh.mesh=shape
	add_child(mesh)
