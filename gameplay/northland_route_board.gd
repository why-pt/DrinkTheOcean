extends RefCounted
## Compact physical directory. No input, waypoint tracking, HUD or save state.
## Front faces the northbound approach. Feet are outside the walking corridor.
const Map = preload("res://gameplay/open_map.gd")
const Enamel = preload("res://gameplay/boardwalk_print/northland_routes_enamel.png")
const SITE := Vector2(-5.68, 33.00)
const APPROACH := Vector2(-7.23, 30.00)
const FORK := Vector2(-7.09, 34.34)
const WEST_BRANCH := Vector2(-13.1, 36.0)
const MAIN_BRANCH := Vector2(-2.44, 40.12)
const VIEW_OVERLOOK := Vector2(-52.05, 55.56)
const VILLAGE := "Посёлок"
const PANORAMA := "Панорама"
const PANEL_SIZE := Vector2(1.62, 1.12)
const CENTER_Y := 1.30
const TITLE := &"NorthlandRouteBoard"

static func yaw() -> float:
	var front := (APPROACH-SITE).normalized()
	return atan2(front.x,front.y)

static func obstacles() -> Array:
	var result := []
	for side: float in [-1,1]:
		var post := SITE + Vector2(side*0.60,-.04).rotated(-yaw())
		result.append({"center":post,"half":Vector2(.046,.052),"yaw":yaw(),"top":1.85})
	result.append({"center":SITE + Vector2(0,.044).rotated(-yaw()),
		"half":Vector2(.848,.052),"yaw":yaw(),"bottom":.69,"top":1.91})
	return result

static func populate(parent:Node3D) -> Node3D:
	var previous:=parent.get_node_or_null(NodePath(String(TITLE))) as Node3D
	if previous:
		return previous
	var sign:=Node3D.new()
	sign.name=TITLE
	sign.position=Vector3(SITE.x,Map.ground_y(SITE),SITE.y)
	sign.rotation.y=yaw()
	parent.add_child(sign)
	var wood:=_material(Color("#79583e"),.89)
	var end_grain:=_material(Color("#ad8252"),.91)
	var metal:=_material(Color("#a28456"),.58,.22)
	var sleeve:=_material(Color("#426169"),.72,.1)
	for side in [-1,1]:
		var x:=0.60*float(side)
		var floor_at:=sign.to_global(Vector3(x,0,0))
		var low:=Map.ground_y(Vector2(floor_at.x,floor_at.z))-sign.global_position.y-.085
		var height:=1.82-low
		_box(sign,Vector3(x,low+height*.5,-.04),Vector3(.080,height,.090),wood)
		_box(sign,Vector3(x,low+.105,-.04),Vector3(.092,.12,.099),sleeve)
		_box(sign,Vector3(x,1.827,-.04),Vector3(.097,.034,.103),end_grain)
	_box(sign,Vector3(0,CENTER_Y,.031),Vector3(PANEL_SIZE.x+.065,PANEL_SIZE.y+.064,.082),wood)
	_box(sign,Vector3(0,CENTER_Y+PANEL_SIZE.y*.5+.023,.040),Vector3(PANEL_SIZE.x+.072,.040,.095),end_grain)
	_box(sign,Vector3(0,CENTER_Y-PANEL_SIZE.y*.5-.021,.042),Vector3(PANEL_SIZE.x+.061,.038,.086),end_grain)
	var paint:=_material(Color.WHITE,.78)
	paint.albedo_texture=Enamel
	paint.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var plate:=MeshInstance3D.new()
	var shape:=QuadMesh.new()
	shape.size=PANEL_SIZE
	plate.name=&"EnamelRouteMap"
	plate.mesh=shape
	plate.material_override=paint
	plate.position=Vector3(0,CENTER_Y,.077)
	plate.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sign.add_child(plate)
	for x in [-.781,.781]:
		for y in [-.516,.516]:
			var bolt:=_box(sign,Vector3(x,CENTER_Y+y,.082),Vector3(.017,.017,.007),metal)
			bolt.rotation.z=PI*.25
	return sign

static func _material(color:Color, rough:float, metal:float=0.0) -> StandardMaterial3D:
	var result:=StandardMaterial3D.new()
	result.albedo_color=color
	result.roughness=rough
	result.metallic=metal
	return result

static func _box(parent:Node3D, at:Vector3, dimensions:Vector3, paint:Material) -> MeshInstance3D:
	var part:=MeshInstance3D.new()
	var mesh:=BoxMesh.new()
	mesh.size=dimensions
	part.mesh=mesh
	part.position=at
	part.material_override=paint
	parent.add_child(part)
	return part
