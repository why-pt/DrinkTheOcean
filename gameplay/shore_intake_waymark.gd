extends Node3D
## Dry-land wayfinding only: there is no hitbox, input handler or fixed scoop point.
const Shore = preload("res://gameplay/shore_intake_geometry.gd")
const Map = preload("res://gameplay/open_map.gd")
const Printed = preload("res://gameplay/boardwalk_print/printed_sign.gd")
const Joinery = preload("res://gameplay/harbor_joinery.gd")

func _ready() -> void:
	name = &"OceanShoreWaymark"
	position = Vector3(Shore.POST_SITE.x, Map.ground_y(Shore.POST_SITE), Shore.POST_SITE.y)
	var timber := _mat("#986847")
	var blue := _mat("#176276")
	var cream := _mat("#fff0c8", 0.12)
	var aqua := _mat("#85e5de", 0.19)
	var navy := _mat("#1d4351")
	var marker := Node3D.new()
	marker.name = &"IntakeEntrance"
	add_child(marker)
	# Out of the collection corridor; angled towards BOTH first-player spawns.
	marker.position = Vector3(-.25,0,-.66)
	marker.rotation.y = .58
	for x: float in [-.66,.14]:
		var foot_at:=Vector3(x,0,0).rotated(Vector3.UP,marker.rotation.y)+marker.position+position
		var floor_y:=Map.ground_y(Vector2(foot_at.x,foot_at.z))-position.y
		var foot:=_box(marker, Vector3(x,(2.13+floor_y)*.5,0), Vector3(.105,2.13-floor_y,.14), timber)
		foot.name=StringName("BoardPost"+("L" if x<0 else "R"))
		_box(marker, Vector3(x,.23,0), Vector3(.11,.12,.146), blue)
	_box(marker, Vector3(0,1.92,.024), Vector3(1.82,.46,.115), timber)
	var board := Printed.new()
	board.name = &"IntakeLettering"
	board.text = "НАБОР ВОДЫ"
	board.modulate = Color("#fff4d2")
	board.painted_face_color = Color("#205b69")
	board.painted_face_size = Vector2(1.76,.405)
	board.position = Vector3(0,1.92,.086)
	marker.add_child(board)
	# A raised enamel drop in a sun-disc also reads from behind and at night.
	var seal := CylinderMesh.new()
	seal.top_radius=.235; seal.bottom_radius=.235; seal.height=.055; seal.radial_segments=40
	var boss := _mesh(marker, seal, Vector3(0,2.285,.026), navy)
	boss.rotation.x = PI * .5
	# Profile built clockwise from nose: two rings and an inset curved belly.
	var drop := PackedVector2Array([Vector2(0,.176),Vector2(.046,.089),Vector2(.103,.016),
		Vector2(.12,-.037),Vector2(.113,-.083),Vector2(.087,-.121),Vector2(.049,-.144),
		Vector2(0,-.153),Vector2(-.049,-.144),Vector2(-.087,-.121),Vector2(-.113,-.083),
		Vector2(-.12,-.037),Vector2(-.103,.016),Vector2(-.046,.089)])
	var enamel := aqua.duplicate() as StandardMaterial3D
	enamel.cull_mode = BaseMaterial3D.CULL_DISABLED
	var poly := SurfaceTool.new()
	poly.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in drop.size():
		var a:=drop[i];var b:=drop[(i+1)%drop.size()]
		for p:Vector3 in [Vector3(0,-.035,.035),Vector3(a.x,a.y,0),Vector3(b.x,b.y,0)]:
			poly.add_vertex(p)
	poly.generate_normals()
	var crest := _mesh(marker,poly.commit(),Vector3(0,2.285,.061),enamel)
	crest.name=&"WaterDrop"
	# Paired cyan/ivory range posts show the width of the descent, like boat-lane
	# markers. They STOP on dry land: at ebb one walks farther beyond them.
	for row in 2:
		var z: float = [-2.29,-3.39][row]
		var h: float = [.50,.75][row]
		for side: int in [-1,1]:
			var at := Vector2(Shore.CENTER_X+side*(Shore.HALF_WIDTH+.32),z)
			var ground := Vector3(at.x,Map.ground_y(at),at.y) - position
			var foot := _box(self, ground + Vector3.UP*h*.5,Vector3(.104,h,.104),blue)
			foot.name=StringName("Range%s%s" % [row,"L" if side<0 else "R"])
			_box(self, ground+Vector3.UP*(h-.15),Vector3(.111,.11,.111),cream)
			_box(self, ground+Vector3.UP*(h-.036),Vector3(.114,.064,.114),aqua)
	# A final pale inlay points beyond the marked dry route. No platform, wall,
	# painted E or stand on the sand; normal terrain and host-side tests decide.
	var z:=-3.12
	var surf := SurfaceTool.new();surf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a:=Vector2(-.245,.114);var b:=Vector2(0,-.168);var c:=Vector2(.245,.114)
	var d:=Vector2(.197,.154);var e:=Vector2(0,-.057);var f:=Vector2(-.197,.154)
	for p:Vector2 in [a,b,e, a,e,f, b,c,d, b,d,e]:
		var at := Vector2(Shore.CENTER_X,z)+p
		surf.set_normal(Vector3.UP)
		surf.add_vertex(Vector3(at.x,Map.ground_y(at)+.018,at.y)-position)
	var arrow := _mesh(self,surf.commit(),Vector3.ZERO,cream)
	arrow.name=&"FinalShoreInlay"
	arrow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _box(host:Node3D, at:Vector3, dims:Vector3, mat:Material) -> MeshInstance3D:
	return _mesh(host, Joinery.make(dims,.009), at, mat)

func _mesh(host:Node3D, shape:Mesh, at:Vector3, mat:Material) -> MeshInstance3D:
	var obj:=MeshInstance3D.new()
	obj.mesh=shape; obj.position=at; obj.material_override=mat
	host.add_child(obj)
	return obj

func _mat(hex:String,glow:float=0.0) -> StandardMaterial3D:
	var mat:=StandardMaterial3D.new();mat.albedo_color=Color(hex);mat.roughness=.81
	if glow>0.0:
		mat.emission_enabled=true;mat.emission=Color(hex);mat.emission_energy_multiplier=glow
	return mat
