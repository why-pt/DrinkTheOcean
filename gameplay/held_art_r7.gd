extends RefCounted
## Pure presentation. A validated GLTF or the unchanged procedural .18 fallback.
## All positions are in metres in the vessel root, +Y up, -Z forward.
const ROOT := "res://assets/bereg_r7/Meshes/"
const TIERS := ["coconut","bucket","canister","fieldtank","boot","samovar","cask","bus","twin","tanker"]
const KITS := ["","dipper","pump","bladder"]
const ROLES := {"left":"gripl","right":"gripr","outlet":"pourlip","waterlo":"waterlow","waterhi":"waterhigh","zero":"levelzero","full":"levelfull","bail":"pourbailhinge","cap":"pourcaphinge","needle":"routeneedle","north":"northring","lid":"tidelid","intake":"hoseintake","port":"pumpwetport","volume":"fillbladder"}
static var _warnings := {}
static func _miss(id:String)->Dictionary:
	if not _warnings.has(id):
		_warnings[id]=true
		push_warning("Held art unavailable: %s. Using procedural model."%id)
	return {}
static func _markers(n:Node3D,out:Dictionary)->void:
	var title:=str(n.name).to_lower().replace("_","").replace(".","").replace(" ","")
	if not n is MeshInstance3D:
		for role:String in ROLES:
			if title.begins_with(ROLES[role]):out[role]=n
	for c in n.get_children():
		if c is Node3D:_markers(c,out)
static func at(n:Node3D,origin:Node3D)->Transform3D:
	# Works for both live and off-tree staging (no global transforms off tree).
	var xf:=Transform3D.IDENTITY
	while n and n!=origin:
		xf=n.transform*xf
		n=n.get_parent() as Node3D
	return xf
static func attach(owner_node:Node3D,id:String,lod:bool)->Dictionary:
	if not bool(ProjectSettings.get_setting("art/bereg_r7_enabled",true)):return {}
	var p:=ROOT+id+("_lod1" if lod else "")+".gltf"
	if not ResourceLoader.exists(p,"PackedScene"):return _miss(id)
	var scene:=ResourceLoader.load(p,"PackedScene") as PackedScene
	if not scene:return _miss(id)
	var instance:=scene.instantiate() as Node3D
	if not instance:return _miss(id)
	var parts:Dictionary={}
	_markers(instance,parts)
	var needed:Array=["left"]
	if id=="compass":needed.append_array(["lid","needle","north"])
	else:
		needed.append("right")
		if id not in ["bucket","coconut"]:needed.append_array(["full","zero"])
		if id in ["bucket","dipper","coconut","boot"]:needed.append("waterhi")
		if id=="bucket":needed.append_array(["bail","outlet","waterlo"])
		if id=="canister":needed.append_array(["cap","outlet"])
		if id=="pump":needed.append_array(["port","intake"])
		if id=="bladder":needed.append("volume")
	for k in needed:
		if not parts.has(k):
			instance.free()
			return _miss(id+"/"+str(k))
	instance.name="BeregR7"
	instance.set_meta("item",id);instance.set_meta("lod1",lod)
	owner_node.add_child(instance)
	return parts
static func point(parts:Dictionary,role:String,owner_node:Node3D,otherwise:Vector3)->Vector3:
	var n:Node3D=parts.get(role)
	return at(n,owner_node).origin if is_instance_valid(n) else otherwise
static func promote(n:Node3D,owner_node:Node3D)->void:
	var xf:=at(n,owner_node)
	# Imported PackedScene owners are editor bookkeeping. Clear those pointing
	# outside the detached branch so Godot will not retain a stale owner.
	for child in n.find_children("*","",true,false):
		if child.owner and not n.is_ancestor_of(child.owner) and child.owner!=n:child.owner=null
	n.owner=null
	n.get_parent().remove_child(n)
	owner_node.add_child(n)
	n.transform=xf

