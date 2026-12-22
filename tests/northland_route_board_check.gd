extends SceneTree
const Board=preload("res://gameplay/northland_route_board.gd")
const Lots=preload("res://economy/isle_build_lots.gd")
const Map=preload("res://gameplay/open_map.gd")
var errors:=0
func _initialize()->void:
	call_deferred("run")
func ck(ok:bool, what:String)->void:
	if not ok:
		errors+=1;printerr("FAIL ",what)
func run()->void:
	var nodes:=Node3D.new();root.add_child(nodes)
	var sign:=Board.populate(nodes)
	ck(Board.populate(nodes)==sign and nodes.get_child_count()==1,"only one world board")
	var enamel:=sign.get_node("EnamelRouteMap") as MeshInstance3D
	var surface:=enamel.material_override as StandardMaterial3D
	ck(surface.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and surface.albedo_texture.get_size()==Vector2(1224,844),"opaque printed texture (not overlay text)")
	ck(sign.global_basis.z.dot(Vector3(Board.APPROACH.x-Board.SITE.x,0,Board.APPROACH.y-Board.SITE.y).normalized())>.999,"face toward southern approach")
	ck(Map.foot_y(Board.SITE)>Map.TIDE_FULL+.15 and Map.foot_y(Board.APPROACH)>Map.TIDE_FULL+.15,"board and approach above high tide")
	ck(not Lots.in_reserved_footprint(Board.SITE,1.0),"does not occupy buildable plot")
	var path:=Board.FORK-Board.APPROACH
	var ax:=path.normalized()
	var right:=Vector2(-ax.y,ax.x)
	var min_clearance:=999.0
	for child:MeshInstance3D in sign.get_children():
		var extent:=child.get_aabb()
		for corner in range(8):
			var world_pos:=child.to_global(extent.get_endpoint(corner))
			var point:=Vector2(world_pos.x,world_pos.z)
			min_clearance=minf(min_clearance,absf((point-Board.APPROACH).dot(right)))
	# North continuation is authored at 1.21 m; neither posts nor board
	# project into the 0.605 m nominal half-width (with 2 cm beyond it).
	ck(min_clearance>=.625,"board full bounding envelope stays outside path (%.3f m)" % min_clearance)
	ck((Board.WEST_BRANCH-Board.FORK).dot(right)>4 and (Board.MAIN_BRANCH-Board.FORK).dot(right)<-4,"physical arrows match checked fork")
	ck(Lots.NAMES==["Западная терраса","Зелёная низина","Восточный склон"],"enamel names match live lots")
	nodes.free()
	print("NORTHLAND ROUTE BOARD ", "PASS" if errors==0 else "FAIL")
	quit(errors)
