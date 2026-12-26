extends RefCounted
## One render mesh, native skin and authored finger shapes. The arm is solved
## from the camera shoulder to the authored wrist, never the other way around.
## No input, world authority, colliders, audio, or save/network data.
const PATHS := [
 ["res://assets/marina19/efim/MarinaHands_L.glb","res://assets/marina19/efim/MarinaHands_R.glb"],
 ["res://assets/marina19/vlad/MarinaHands_L.glb","res://assets/marina19/vlad/MarinaHands_R.glb"]]
var skin_mesh:MeshInstance3D
var skeleton:Skeleton3D
var poses:Array=[]
var global_poses:Array=[]
var palm_keys:Array[Transform3D]=[]
var shoulder_keys:Array[Transform3D]=[]
var elbow_keys:Array[Transform3D]=[]
var shoulder:int
var elbow:int
var wrist:int
var slot:int
var side:int
var _active_mix:=Vector3(-1,-1,-1)
var _palm:=Transform3D.IDENTITY
var _elbow:=Transform3D.IDENTITY
var _shoulder:=Transform3D.IDENTITY
var _wardrobe:StandardMaterial3D

func attach(target:MeshInstance3D,outfit:int,index:int)->bool:
 var path:String=PATHS[outfit][index]
 if not ResourceLoader.exists(path,"PackedScene"):return false
 var scene:=load(path) as PackedScene
 if not scene:return false
 var src:=scene.instantiate() as Node3D
 if not src:return false
 var meshes:=src.find_children("*","MeshInstance3D",true,false)
 var rigs:=src.find_children("*","Skeleton3D",true,false)
 var clips:=src.find_children("*","AnimationPlayer",true,false)
 if meshes.size()!=1 or rigs.size()!=1 or clips.size()!=1:
  src.free();return false
 var m:=meshes[0] as MeshInstance3D
 var sk:=rigs[0] as Skeleton3D
 var ap:=clips[0] as AnimationPlayer
 var suffix:="L" if index==0 else "R"
 var up:=sk.find_bone("upperarm."+suffix);var fore:=sk.find_bone("forearm."+suffix);var palm:=sk.find_bone("palm."+suffix)
 if min(up,fore,palm)<0 or not ap.has_animation("Animation") or m.get_blend_shape_count()!=10 or sk.get_bone_count()!=23:
  src.free();return false
 # Sample exactly 11 non-adjacent authored poses. Do not ever play the
 # timeline between unrelated items. Cache the animated local transforms.
 target.add_child(src);src.hide()
 var snapshots:Array=[];var world_snapshots:Array=[]
 var pb:Array[Transform3D]=[];var eb:Array[Transform3D]=[];var sb:Array[Transform3D]=[]
 for k in 11:
  ap.play("Animation");ap.seek(k*20./24.,true);ap.advance(0.);sk.force_update_all_bone_transforms()
  var bones:Array[Transform3D]=[]
  var abs_bones:Array[Transform3D]=[]
  for b in sk.get_bone_count():
   bones.append(sk.get_bone_pose(b));abs_bones.append(sk.get_bone_global_pose(b))
  world_snapshots.append(abs_bones)
  snapshots.append(bones)
  pb.append(sk.get_bone_global_pose(palm));eb.append(sk.get_bone_global_pose(fore));sb.append(sk.get_bone_global_pose(up))
 ap.stop()
 var geometry:=m.mesh;var native_skin:=m.skin
 if is_instance_valid(skeleton):
  target.skeleton=NodePath("")
  skeleton.get_parent().remove_child(skeleton);skeleton.free()
 # The camera controller keeps the original named, single drawable for each
 # hand. Reparent just the sampled skeleton; no duplicate meshes/timers remain.
 if sk.is_ancestor_of(m):
  m.get_parent().remove_child(m);m.free()
 sk.get_parent().remove_child(sk);target.remove_child(src);src.free()
 skin_mesh=target;target.mesh=geometry;target.skin=native_skin;target.add_child(sk)
 sk.name="MarinaSkeleton";target.skeleton=target.get_path_to(sk)
 sk.transform=Transform3D.IDENTITY
 skeleton=sk;poses=snapshots;global_poses=world_snapshots;palm_keys=pb;elbow_keys=eb;shoulder_keys=sb
 shoulder=up;elbow=fore;wrist=palm;slot=outfit;side=index;_wardrobe=null;_active_mix=Vector3(-1,-1,-1)
 # Original atlas and PBR channels persist; tint only the cloth for non-default uniforms.
 target.set_surface_override_material(1,null);target.custom_aabb=AABB(Vector3(-2,-2,-2),Vector3(4,4,4))
 return true

func costume(id:int)->void:
 if not is_instance_valid(skin_mesh):return
 if id<=0:
  skin_mesh.set_surface_override_material(1,null);return
 if not _wardrobe:
  var source:=skin_mesh.mesh.surface_get_material(1) as StandardMaterial3D
  if not source:return
  _wardrobe=source.duplicate() as StandardMaterial3D
 _wardrobe.albedo_color=Color("#92b8dd") if id==1 else Color("#dcaa85")
 skin_mesh.set_surface_override_material(1,_wardrobe)

func sample(a:int,b:int,t:float,fixed_handle:=false)->void:
 t=clampf(t,0.,1.);var key:=Vector3(float(a+20 if fixed_handle else a),float(b),t)
 if key==_active_mix:return
 _active_mix=key
 var bones_a:Array=poses[a];var bones_b:Array=poses[b]
 for i in skeleton.get_bone_count():
  # Upper arm, elbow and wrist are composed analytically below. Fingers keep
  # exact local FK interpolation plus each original sculpted corrective shape.
  if i==shoulder or i==elbow or i==wrist:continue
  var x:Transform3D=bones_a[i];var y:Transform3D=bones_b[i]
  if fixed_handle and t>0. and t<1.:
   # The rectangular handle cannot roll inside the hand as a bail does.
   # Preserve the authored digital contact path in common handle space.
   var j:int=skeleton.get_bone_parent(i)
   var gp:Transform3D=global_poses[a][j].interpolate_with(global_poses[b][j],t)
   var child:Transform3D=global_poses[a][i].interpolate_with(global_poses[b][i],t)
   skeleton.set_bone_pose(i,gp.affine_inverse()*child)
  else:skeleton.set_bone_pose(i,x.interpolate_with(y,t))
 for i in 10:skin_mesh.set_blend_shape_value(i,(1.-t if a==i+1 else 0.)+(t if b==i+1 else 0.))
 _palm=palm_keys[a].interpolate_with(palm_keys[b],t)
 _elbow=elbow_keys[a].interpolate_with(elbow_keys[b],t)
 _shoulder=shoulder_keys[a].interpolate_with(shoulder_keys[b],t)

func palm_transform()->Transform3D:return _palm

func _aim(base:Basis,old_dir:Vector3,new_dir:Vector3)->Basis:
 return Basis(Quaternion(old_dir.normalized(),new_dir.normalized()))*base

func solve(target_shoulder:Vector3,pole:Vector3)->void:
 var wrist_pos:=_palm.origin
 var v:=wrist_pos-target_shoulder;var d:=maxf(.001,v.length());var axis:=v/d
 # Use the authored segment lengths. If the legacy presentation asks for more
 # reach than the skeleton allows, distribute only that excess over both arms'
 # segments; the hand itself and its contact patch are never scaled.
 var la:=_shoulder.origin.distance_to(_elbow.origin);var lb:=_elbow.origin.distance_to(wrist_pos)
 var scale_len:=maxf(1.,(d+.0001)/maxf(la+lb,.001));la*=scale_len;lb*=scale_len
 var axis_len:=clampf((la*la-lb*lb+d*d)/(2.*d),-la,la)
 var perpendicular:=pole-axis*pole.dot(axis)
 if perpendicular.length_squared()<.0001:perpendicular=axis.cross(Vector3.UP)
 if perpendicular.length_squared()<.0001:perpendicular=Vector3.RIGHT
 var elbow_pos:=target_shoulder+axis*axis_len+perpendicular.normalized()*sqrt(maxf(0.,la*la-axis_len*axis_len))
 var u:=Transform3D(_aim(_shoulder.basis,_elbow.origin-_shoulder.origin,elbow_pos-target_shoulder),target_shoulder)
 var e:=Transform3D(_aim(_elbow.basis,wrist_pos-_elbow.origin,wrist_pos-elbow_pos),elbow_pos)
 skeleton.set_bone_pose(shoulder,u)
 skeleton.set_bone_pose(elbow,u.affine_inverse()*e)
 skeleton.set_bone_pose(wrist,e.affine_inverse()*_palm)

func detach()->void:
 if is_instance_valid(skin_mesh):
  skin_mesh.skeleton=NodePath("");skin_mesh.skin=null
  skin_mesh.set_surface_override_material(1,null)
 if is_instance_valid(skeleton):
  skeleton.get_parent().remove_child(skeleton);skeleton.free()
 skeleton=null;skin_mesh=null
