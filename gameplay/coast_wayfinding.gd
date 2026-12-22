extends Node3D
## Beach wayfinding. All marks sit on the sand or outside the main walking lanes.

var _shell := _material("#ead6ad")
var _rose := _material("#ce9e81")

const Base = preload("res://gameplay/trade_base_layout.gd")
const Map = preload("res://gameplay/open_map.gd")

func _ready() -> void:
	name = "WorkingIslandWayfinding"
	# Three visible work lanes painted on compacted dry sand. Unlike HUD
	# prompts they do not activate anything and stop before the movable surf.
	_stencil_route(Base.START_TO_SHORE, Color("#317c84"), 1.28)
	_stencil_route(Base.WATER_TO_TANK.slice(1), Color("#397f87"), 1.8)
	_stencil_route(Base.WATER_TO_MARKET, Color("#c6804c"), 2.0)
	_stencil_route(Base.TANK_TO_WORKSHOP, Color("#b58b3e"), 2.15)
	# The east shore remains a public arrival path: no fake queue or storage.
	_shells(Vector3(3.71, Map.ground_y(Vector2(3.71,2.72)), 2.72))

func _stencil_route(points: Array[Vector2], color: Color, spacing: float) -> void:
	var geometry:=SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var distance:=spacing*.56
	var added:=0
	for i in range(points.size()-1):
		var from:=points[i]
		var to:=points[i+1]
		var length:=from.distance_to(to)
		if length<.30:
			continue
		var forward:=(to-from)/length
		var side:=forward.orthogonal()
		while distance<length-.20:
			var at:=from+forward*distance
			# Avoid a painted symbol half underwater, even at the highest tide.
			if at.y>-3.24 and Map.ground_y(at)>-.06:
				_add_arrow(geometry,at,forward,side,color)
				added+=1
			distance+=spacing
		distance=maxf(.45,distance-length)
	if added==0:
		return
	geometry.generate_normals()
	var finish:=StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo=true
	finish.vertex_color_is_srgb=true
	finish.roughness=.98
	finish.cull_mode=BaseMaterial3D.CULL_DISABLED
	var mark:=MeshInstance3D.new()
	mark.name="DryRouteStencil"
	mark.mesh=geometry.commit()
	mark.material_override=finish
	mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mark)

func _add_arrow(out:SurfaceTool,at:Vector2,f:Vector2,s:Vector2,c:Color)->void:
	# One weathered, metre-scale chevron; triangles follow sampled terrain
	# rather than an artificial platform. No glowing navigation beacon.
	var tip:=at+f*.23
	var notch:=at+f*.045
	var back_l:=at-f*.20+s*.24
	var back_r:=at-f*.20-s*.24
	for v:Vector2 in [tip,back_l,notch,tip,notch,back_r]:
		out.set_color(c)
		out.add_vertex(Vector3(v.x,Map.ground_y(v)+.028,v.y))

func _shells(at: Vector3) -> void:
	var shell := SphereMesh.new()
	shell.radial_segments = 7
	shell.rings = 4
	for i in 3:
		var offset := Vector3(i * 0.10, 0.027, sin(float(i) * 2.6) * 0.10)
		var node := _display(shell, at + offset, _shell if i != 1 else _rose)
		node.scale = Vector3(0.062 + i * 0.011, 0.052, 0.091)
		node.rotation.y = i * 0.8

func _display(mesh: Mesh, at: Vector3, surface: Material) -> MeshInstance3D:
	var display := MeshInstance3D.new()
	display.mesh = mesh
	display.material_override = surface
	display.position = at
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(display)
	return display

func _material(hex_color: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(hex_color)
	mat.roughness = 0.93
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat
