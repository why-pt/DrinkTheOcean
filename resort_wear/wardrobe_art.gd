extends RefCounted
## Decorations follow the native Head/Torso animation nodes of both player GLBs.
const CLOTH:=[Color("#ccc0a3"),Color("#243e5c"),Color("#9c663c")]
const HAT_EFIM_PATH := "res://assets/wardrobe/Cartographer_Hat_Efim.glb"
const HAT_VLAD_PATH := "res://assets/wardrobe/Cartographer_Hat_Vlad.glb"
const TRIM:=[Color("#e4c185"),Color("#e7e4c7"),Color("#ffce78")]

static func _add(parent:Node3D, label:String, shape:Mesh, pos:Vector3, scale_v:Vector3, tint:Color)->MeshInstance3D:
	var mesh:=MeshInstance3D.new();mesh.name=label;mesh.mesh=shape
	var mat:=StandardMaterial3D.new();mat.albedo_color=tint;mat.roughness=.81
	mesh.material_override=mat;mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh);mesh.position=pos;mesh.scale=scale_v
	return mesh

static func _disc(parent:Node3D,label:String,pos:Vector3,rad:float,h:float,xf:float,top:float,tint:Color)->void:
	var c:=CylinderMesh.new();c.height=h;c.top_radius=rad*top;c.bottom_radius=rad;c.radial_segments=24;c.rings=1
	_add(parent,label,c,pos,Vector3(1.,1.,xf),tint)

static func _part(parent:Node3D)->Node3D:
	var prior:=parent.get_node_or_null("WardrobeDecoration")
	if prior:
		parent.remove_child(prior); prior.queue_free()
	var part:=Node3D.new();part.name="WardrobeDecoration";parent.add_child(part);return part

static func _attach_cartographer(crown:Node3D,path:String)->bool:
	if path.is_empty() or not ResourceLoader.exists(path,"PackedScene"):return false
	var packed:=load(path) as PackedScene
	if packed==null:return false
	var instance:=packed.instantiate()
	var hat:=instance as Node3D
	if hat==null:
		if instance!=null:instance.free()
		return false
	var meshes:=hat.find_children("*","MeshInstance3D",true,false)
	if not hat.transform.is_equal_approx(Transform3D.IDENTITY) or meshes.size()!=1 or not hat.find_children("*","CollisionObject3D",true,false).is_empty():
		hat.free();return false
	hat.name="Brim";crown.add_child(hat)
	for sculpt:MeshInstance3D in meshes:
		sculpt.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return true

static func dress(head:Node3D,torso:Node3D,id:int,seat:int=0,prefer_art:bool=true)->void:
	if not is_instance_valid(head) or not is_instance_valid(torso) or id<0 or id>=3:return
	var crown:=_part(head);var chest:=_part(torso)
	if id==0:return
	var accent:Color=TRIM[id];var cloth:Color=CLOTH[id]
	# Authored head meshes differ by ~6.5 cm at the crown. Seat the brim
	# around each head, not above the shorter one's hair.
	var brim_y:=.401 if seat==0 else .355
	var new_hat:=id==2 and prefer_art and _attach_cartographer(crown,HAT_VLAD_PATH if seat==1 else HAT_EFIM_PATH)
	if not new_hat:
		_disc(crown,"Brim",Vector3(0,brim_y,0),.285 if id==1 else .362,.022,.94,1.,accent if id==1 else cloth.darkened(.2))
		_disc(crown,"Crown",Vector3(0,brim_y+(.048 if id==1 else .065),0),.255,.093 if id==1 else .14,.9,1.08 if id==1 else .76,accent if id==1 else cloth)
		_disc(crown,"Ribbon",Vector3(0,brim_y+.018,0),.258,.033,.91,1.,cloth if id==1 else accent)
	for signum in [-1,1]:
		var tag:=BoxMesh.new();tag.size=Vector3(.108,.29,.020)
		var flap:=_add(chest,"Collar%d"%signum,tag,Vector3(.067*signum,.405,-.168),Vector3.ONE,cloth)
		flap.rotation.z=-.42*signum
		flap.rotation.x=-.13
	var clasp:=SphereMesh.new();clasp.radius=.033;clasp.height=.066;clasp.radial_segments=12;clasp.rings=6
	_add(chest,"Clasp",clasp,Vector3(0,.314,-.178),Vector3(1.,1.,.32),accent)

