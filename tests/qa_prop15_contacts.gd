extends SceneTree
# Construction QA in vessel-local metres. Inspect actual rendered triangles,
# excluding the translucent fill and gauge hardware itself. No collisions or
# world/economy changes are needed.
const Vessel=preload("res://gameplay/trade_vessel.gd")
var bad:=0
func ck(t:bool,title:String)->void:
	if not t:bad+=1;printerr("FAIL: "+title)
func _initialize()->void: call_deferred("_run")
func cast_to_body(v:Node3D, model:Node3D, omit:Node3D, origin:Vector3, direction:Vector3, cap:=.35)->float:
	var best:=INF
	for n in model.find_children("*","MeshInstance3D",true,false):
		if omit and (omit==n or omit.is_ancestor_of(n)):continue
		if not n.is_visible_in_tree() or not n.mesh: continue
		var xf:Transform3D=v.global_transform.affine_inverse()*n.global_transform
		var inv:=xf.affine_inverse()
		var a:=inv*origin;var b:=inv*(origin+direction*cap)
		if not n.mesh.get_aabb().grow(.00002).intersects_segment(a,b):continue
		var faces:PackedVector3Array=n.mesh.get_faces()
		for i in range(0,faces.size(),3):
			var hit=Geometry3D.segment_intersects_triangle(a,b,faces[i],faces[i+1],faces[i+2])
			if hit!=null:best=minf(best,origin.distance_to(xf*Vector3(hit)))
	return best
func _run()->void:
	var cam:=Camera3D.new();root.add_child(cam);var v=Vessel.new();cam.add_child(v)
	for tier in range(4,10):
		v.set_tool_contents(tier,0)
		var m:Node3D=v._advanced_tools[tier];var g:Node3D=m.get_node("MountedSightGlass")
		# Each gauge is a stand-off instrument bolted at both ends, not a strip
		# floating off the vessel. Back of its two lugs must reach the vessel.
		var max_abs:=0.
		for i in 2:
			var lug:MeshInstance3D=g.get_child(i);var bb:=lug.mesh.get_aabb()
			var mid:=bb.get_center()
			var face:Vector3=v.to_local(lug.to_global(Vector3(mid.x,mid.y,bb.end.z)))
			var back:Vector3=v.to_local(lug.to_global(Vector3(mid.x,mid.y,bb.position.z)))
			var depth:=cast_to_body(v,m,g,face+Vector3.BACK*.015,Vector3.FORWARD)
			var gap:=depth-.015-face.distance_to(back)
			max_abs=maxf(gap,max_abs)
			ck(gap<=.0025,"sight glass lug clearance t%d end%d: %.4f m"%[tier,i,gap])
		print("TIER ",tier," maximum positive air gap at mounting lugs: ",max_abs)
	v.set_tool_contents(3,0,2);var hose:Node3D=v._kit_models[2]
	var under:=Vector3(.061,-.003-.0122,-.039)
	var gap:=cast_to_body(v,hose,null,under,Vector3.DOWN)
	print("Pump finger aperture below handle: ",gap)
	ck(gap>=.027 and gap<=.045,"physical aperture below pump")
	v.set_tool_contents(4,0);var boot:Node3D=v._advanced_tools[4]
	var opening:=cast_to_body(v,boot,null,Vector3(-.027,.082,0),Vector3.DOWN)
	print("Boot open shaft depth: ",opening)
	ck(opening>.070,"boot shaft is hollow")
	cam.free();print("PROP CONTACT QA failures: ",bad);quit(bad)
