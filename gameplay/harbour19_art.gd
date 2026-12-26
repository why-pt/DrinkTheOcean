extends RefCounted
## Pure optional visuals. Never toggles an area, spawns an actor or writes to Session.
const DIR := "res://assets/harbour19/"
static func model(file:String, meshes:Array, sockets:Dictionary = {}) -> Node3D:
	if OS.get_environment("DTO_DISABLE_HARBOUR19") == "1": return null
	var path := DIR + file
	if not ResourceLoader.exists(path, "PackedScene"): return null
	var pack := ResourceLoader.load(path, "PackedScene") as PackedScene
	if pack == null: return null
	var root := pack.instantiate() as Node3D
	if root == null: return null
	for key in meshes:
		var part := root.find_child(key,true,false) as MeshInstance3D
		if not part or not part.mesh or part.mesh.get_surface_count()==0:
			root.free()
			return null
	for key in sockets:
		var part := root.find_child(key,true,false) as Node3D
		if not part or not part.position.is_finite() or part.position.distance_to(sockets[key])>.001:
			root.free()
			return null
	if not root.find_children("*","CollisionObject3D",true,false).is_empty() or not root.find_children("*","CollisionShape3D",true,false).is_empty():
		root.free()
		return null
	return root

static func face(parent:Node3D, at:Vector3, size:Vector2, texture:Texture2D) -> StandardMaterial3D:
	var mesh := QuadMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	var finish := StandardMaterial3D.new()
	finish.albedo_texture = texture
	finish.roughness = .73
	node.material_override = finish
	parent.add_child(node)
	return finish
