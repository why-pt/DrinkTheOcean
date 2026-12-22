extends SceneTree
# Geometry from real island and unmodified buyer GLBs, not a mock silhouette.
const Base = preload("res://gameplay/trade_base_layout.gd")
const Buyers = preload("res://gameplay/trade_tourist.gd")
const Walk = preload("res://gameplay/buyer_walk_route.gd")
const Map = preload("res://gameplay/open_map.gd")
const Village = preload("res://gameplay/isle_housing_layout.gd")
var bad := 0
var checks := 0

func _initialize() -> void: call_deferred("_run")
func ck(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		printerr("FAIL: ",msg)

func _run() -> void:
	var main := (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var island = main.trade_island
	var sign := island.find_child("StarterUplandFork",true,false) as Node3D
	var signs := sign.find_children("*","MeshInstance3D",true,false)
	var touched := 0
	var styles := 0
	for style in Buyers.STYLE_COUNT:
		# No arrivals/pop-in: reconstruct the normal head in place exactly as
		# a late join does, at the same scale, yaw and foot height.
		island.last_served = -1
		island.update_state(10000,10000,2000,12000,style,false,0,1)
		var buyer: Node3D = island.waiting[style]
		var count := 0
		for render: MeshInstance3D in buyer.find_children("*","MeshInstance3D",true,false):
			if not render.mesh: continue
			for part: MeshInstance3D in signs:
				var bound := part.mesh.get_aabb()
				var rel := part.global_transform.affine_inverse() * render.global_transform
				if not bound.intersects(rel * render.mesh.get_aabb()): continue
				for s in render.mesh.get_surface_count():
					var vs: PackedVector3Array = render.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
					for v in vs:
						if bound.has_point(rel*v): count += 1
		touched += count
		if count > 0: styles += 1
		ck(count==0, "buyer mesh inside fork timber or ink: %s (%d vertices)" % [Buyers.DISPLAY_NAMES[style],count])
	var site := Vector2(sign.global_position.x,sign.global_position.z)
	var nearest := INF
	var routes := [Walk.entrance(0),Walk.entrance(1),Walk.harbor_entrance(),Walk.departure(),Village.FROM_SOUTH,PackedVector2Array([Base.APPROACH,Base.QUEUE_HEAD])]
	for route in routes:
		for j in range(1,route.size()):
			var c := Geometry2D.get_closest_point_to_segment(site,route[j-1],route[j])
			nearest = minf(nearest,c.distance_to(site))
	ck(nearest > 1.0, "overhang within marked walking lane: %.3f m" % nearest)
	ck(Map.walkable(site,Map.TIDE_FULL),"new sign has dry ground even at high tide")
	# The painted faces are single-sided. A visitor coming along the approach
	# must see their front, with enough projected height for each whole line.
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov=75.
	cam.current=true
	var approach:=Vector2(2.12,3.54)
	cam.position=Vector3(approach.x,Map.foot_y(approach)+1.62,approach.y)
	for size_test: Vector2i in [Vector2i(960,640),Vector2i(1920,1200)]:
		root.size=size_test
		await process_frame
		for label: Label3D in sign.find_children("*","Label3D",true,false):
			var ink := label.get_node("PrintedEnamel") as MeshInstance3D
			var rect := ink.mesh.get_aabb()
			var center := ink.to_global(rect.get_center())
			cam.look_at(center)
			ck(ink.global_transform.basis.z.dot(cam.position-center)>0,"front ink faces approaching player")
			var top:=cam.unproject_position(ink.to_global(Vector3(0,rect.end.y,rect.end.z)))
			var bottom:=cam.unproject_position(ink.to_global(Vector3(0,rect.position.y,rect.end.z)))
			ck(top.distance_to(bottom)>=14.0,"painted row too small at %s: %.1f px" % [size_test,top.distance_to(bottom)])
	print("FORK_SIGN_VS_QUEUE mesh_vertices_inside=",touched," affected_styles=",styles," nearest_walk_center_m=",nearest," checks=",checks," errors=",bad)
	quit(0 if bad==0 else 1)
