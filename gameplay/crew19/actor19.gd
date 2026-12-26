extends Node3D
## Visible character layer. A single skinned model is drawn; old nodes in the host
## are hidden collision/trajectory proxies, not visible limbs. No Session writes.
const NAMES=[["Efim","EfimL1"],["Vlad","VladL1"]]
const Wardrobe=preload("res://resort_wear/wardrobe_art.gd")
var seat:=0
var lod:=0
var skin:Node3D
var sk:Skeleton3D
var player:AnimationPlayer
var bones:Dictionary={}
var clock:=0.
var state:="idle"
var sampled:=""
var _last_clip: StringName=&""
var _grip_basis:Array[Basis]=[Basis.IDENTITY,Basis.IDENTITY]
var _grip_in_hand:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var _flex:Array[Dictionary]=[{},{}]
var _fingers:Array[Dictionary]=[{},{}]
var _sole_to_ankle:=[0.1,0.1]
var _foot_basis:=[Basis.IDENTITY,Basis.IDENTITY]
var _rest_head:=Transform3D.IDENTITY
var _rest_chest:=Transform3D.IDENTITY
var _head_mount:=Node3D.new()
var _chest_mount:=Node3D.new()
const LAPEL19=[
[[Vector3(-0.023,1.293,-0.11039),Vector3(-0.007,1.297,-0.11077),Vector3(-0.036,1.31183,-0.10764),Vector3(-0.017,1.31583,-0.10871),Vector3(-0.049,1.33067,-0.10368),Vector3(-0.027,1.33467,-0.10508),Vector3(-0.062,1.3495,-0.09809),Vector3(-0.037,1.3535,-0.10069),Vector3(-0.07488,1.36833,-0.12381),Vector3(-0.04712,1.37233,-0.09424),Vector3(-0.08451,1.38717,-0.11244),Vector3(-0.06049,1.39117,-0.11202),Vector3(-0.09349,1.406,-0.10054),Vector3(-0.07451,1.41,-0.09989)],[Vector3(0.007,1.297,-0.11065),Vector3(0.023,1.293,-0.1105),Vector3(0.017,1.31583,-0.1087),Vector3(0.036,1.31183,-0.10758),Vector3(0.027,1.33467,-0.10505),Vector3(0.049,1.33067,-0.10368),Vector3(0.037,1.3535,-0.10064),Vector3(0.062,1.3495,-0.09809),Vector3(0.04712,1.37233,-0.09424),Vector3(0.07488,1.36833,-0.11932),Vector3(0.06049,1.39117,-0.10769),Vector3(0.08451,1.38717,-0.1082),Vector3(0.07451,1.41,-0.09583),Vector3(0.09349,1.406,-0.09517)]],
[[Vector3(-0.023,1.253,-0.14075),Vector3(-0.007,1.257,-0.14188),Vector3(-0.036,1.27367,-0.13968),Vector3(-0.017,1.27767,-0.14131),Vector3(-0.049,1.29433,-0.13564),Vector3(-0.027,1.29833,-0.13712),Vector3(-0.062,1.315,-0.12739),Vector3(-0.037,1.319,-0.12965),Vector3(-0.07488,1.33567,-0.11627),Vector3(-0.04712,1.33967,-0.11898),Vector3(-0.08451,1.35633,-0.10139),Vector3(-0.06049,1.36033,-0.1039),Vector3(-0.09349,1.377,-0.09365),Vector3(-0.07451,1.381,-0.09134)],[Vector3(0.007,1.257,-0.14213),Vector3(0.023,1.253,-0.14158),Vector3(0.017,1.27767,-0.14127),Vector3(0.036,1.27367,-0.13994),Vector3(0.027,1.29833,-0.1365),Vector3(0.049,1.29433,-0.13469),Vector3(0.037,1.319,-0.12905),Vector3(0.062,1.315,-0.12704),Vector3(0.04712,1.33967,-0.11791),Vector3(0.07488,1.33567,-0.11584),Vector3(0.06049,1.36033,-0.10286),Vector3(0.08451,1.35633,-0.10148),Vector3(0.07451,1.381,-0.08064),Vector3(0.09349,1.377,-0.07988)]]
]
const CLASP19=[Vector3(0.0,1.282,-0.11209),Vector3(0.0,1.243,-0.14209)]

var costume:=-1
var _cap_material:ShaderMaterial
var _cap_surface:=-1
var _actor_mesh:MeshInstance3D
var helm:=PackedVector3Array()
var contact_error:=PackedFloat32Array([0.,0.])
var contact_weight:=PackedFloat32Array([0.,0.])
var _dip:=0.
var _time_since_lod:=0.
var _range_cache:=0.

func setup(id:int)->void:
	seat=id
	_head_mount.name="HeadWardrobeMount";_chest_mount.name="ChestWardrobeMount"
	add_child(_head_mount);add_child(_chest_mount);_load_lod(0)

func _bone(key:String)->int:
	return int(bones[key.to_lower()])

func _at(key:String)->Transform3D:
	return global_transform.affine_inverse()*sk.global_transform*sk.get_bone_global_pose(_bone(key))

func _load_lod(which:int)->void:
	if is_instance_valid(skin):skin.free()
	lod=which; _last_clip=&"";bones.clear()
	var pack:=load("res://gameplay/crew19/models/"+str(NAMES[seat][lod])+".gltf") as PackedScene
	skin=pack.instantiate();skin.name="SkinnedModel";add_child(skin)
	sk=skin.find_children("*","Skeleton3D",true,false)[0];player=skin.find_children("*","AnimationPlayer",true,false)[0]
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for i in sk.get_bone_count():bones[str(sk.get_bone_name(i)).to_lower()]=i
	_sample("Preview_Bucket_Carry" if seat==0 else "Vlad_Low_Carry",0.)
	var right:=_at("Hand.R");var left:=_at("Hand.L")
	# Measured from the four fingers on the actual R7 ash dowel, in the
	# imported asset's native Y-up / -Z forward orientation (not Blender Z-up).
	var right_point:=Vector3(.35988766,.84342724,-.04102201) if seat==0 else _at("BailSocket.R").origin
	var offset:=right_point-right.origin
	_grip_basis=[left.basis.orthonormalized(),right.basis.orthonormalized()]
	_grip_in_hand=[left.basis.inverse()*Vector3(-offset.x,offset.y,offset.z),right.basis.inverse()*offset]
	_rest_head=_at("Head");_rest_chest=_at("Chest")
	for side in 2:
		var f:=_at("Foot"+(".R" if side else ".L"));_sole_to_ankle[side]=f.origin.y-.005;_foot_basis[side]=f.basis.orthonormalized()
	for side in 2:
		_flex[side].clear();_fingers[side].clear()
		for k:String in bones:
			if k.ends_with(".l" if side==0 else ".r") and (k.begins_with("index.") or k.begins_with("middle.") or k.begins_with("ring.") or k.begins_with("pinky.") or k.begins_with("thumb.")):
				_fingers[side][k]=sk.get_bone_pose_rotation(bones[k]);_flex[side][k]=_fingers[side][k]
	# Preserve an actual closed authored grip for each hand (separate arms,
	# never mirror a local bone-space quaternion on a mirrored skeleton).
	_sample("Preview_Hand_Flex" if seat==0 else "Vlad_Grip_Test",.5)
	for k:String in _flex[0]:_flex[0][k]=sk.get_bone_pose_rotation(bones[k])
	_sample("Preview_Relaxed_Idle" if seat==0 else "Vlad_Dockside_Idle",0.)
	_actor_mesh=skin.find_children("*","MeshInstance3D",true,false)[0]
	_cap_surface=-1
	for ix in _actor_mesh.mesh.get_surface_count():
		var m:=_actor_mesh.mesh.surface_get_material(ix)
		if m and "OptionalNavyCap" in m.resource_name:_cap_surface=ix
	var old:=costume;costume=-1;dress(maxi(0,old))

func _sample(clip:String,phase:float)->void:
	if player.has_animation(clip):
		if _last_clip!=StringName(clip):
			sk.reset_bone_poses();player.play(clip);_last_clip=clip
		# Every animated property must be sampled afresh, since IK overrides it.
		player.seek(clampf(phase,0.,.999999)*player.get_animation(clip).length,true);player.advance(0.)
		sampled=clip
	sk.force_update_all_bone_transforms()

func dress(id:int)->void:
	if id<0 or id>2 or id==costume:return
	costume=id
	Wardrobe.dress(_head_mount,_chest_mount,id,seat)
	if id!=0:
		var deco:=_chest_mount.get_node("WardrobeDecoration")
		for i in 2:
			var n:=deco.get_node("Collar%d"%(1 if i else -1)) as MeshInstance3D
			var strip:=SurfaceTool.new();strip.begin(Mesh.PRIMITIVE_TRIANGLES)
			var points:Array=LAPEL19[seat][i]
			for j in 6:
				for vertex:int in [2*j,2*j+2,2*j+1,2*j+2,2*j+3,2*j+1]:
					strip.set_normal(Vector3.FORWARD);strip.add_vertex(points[vertex])
			n.mesh=strip.commit();n.transform=Transform3D.IDENTITY
			var label_mat:=n.material_override as StandardMaterial3D;label_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		var clasp:=deco.get_node("Clasp") as MeshInstance3D;clasp.position=CLASP19[seat];clasp.scale=Vector3(.44,.44,.17)
	if _cap_surface>=0:
		if not _cap_material:
			_cap_material=ShaderMaterial.new();var sh:=Shader.new();sh.code="shader_type spatial; void fragment(){discard;}";_cap_material.shader=sh
		_actor_mesh.set_surface_override_material(_cap_surface,null if id==0 else _cap_material)

func _mounts()->void:
	# Keep fittings on animated bones but retain avatar-space axes; old skin's
	# pivot and hat dimensions differ greatly from the real head.
	var head_delta:=_at("Head")*_rest_head.affine_inverse()
	var chest_delta:=_at("Chest")*_rest_chest.affine_inverse()
	var sy:=.59 if seat==0 else .60
	var brim_y:=1.710 if seat==0 else 1.700
	var head_origin:=Vector3(0,brim_y-sy*(.401 if seat==0 else .355),.005 if seat==0 else -.008)
	_head_mount.transform=head_delta*Transform3D(Basis.from_scale(Vector3(.515 if seat==0 else .57,sy,.55 if seat==0 else .65)),head_origin)
	_chest_mount.transform=chest_delta

func tick(dt:float)->void:
	clock+=dt;_time_since_lod+=dt
	if _time_since_lod<.35:return
	_time_since_lod=0.
	var cam:=get_viewport().get_camera_3d()
	if cam==null:return
	_range_cache=global_position.distance_to(cam.global_position)
	if lod==0 and _range_cache>21.:_load_lod(1)
	elif lod==1 and _range_cache<15.:_load_lod(0)

func _aim(k:String,child:String,to_model:Vector3)->void:
	var a:=_at(k);var b:=_at(child)
	var v:=b.origin-a.origin;var w:=to_model-a.origin
	if v.length_squared()<.000001 or w.length_squared()<.000001:return
	var turn:=Basis(Quaternion(v.normalized(),w.normalized()))
	_set_basis(k,turn*a.basis)

func _set_basis(key:String,target:Basis)->void:
	var idx:=_bone(key);var par:=sk.get_bone_parent(idx)
	var rootbasis:Basis=global_transform.affine_inverse().basis*sk.global_basis
	var parentbasis:Basis=rootbasis*sk.get_bone_global_pose(par).basis
	sk.set_bone_pose_rotation(idx,(parentbasis.inverse()*target).orthonormalized().get_rotation_quaternion())

func _curl(i:int,amount:float)->void:
	for k:String in _flex[i]:
		var idx:int=bones[k];var old:=sk.get_bone_pose_rotation(idx)
		sk.set_bone_pose_rotation(idx,old.slerp(_flex[i][k],clampf(amount,0,1)))

func _hand(i:int,handle:Vector3,orient:Basis,weight:float)->void:
	if weight<.0001:return
	var s:=".R" if i==1 else ".L"
	var a:=_at("UpperArm"+s).origin;var b:=_at("Forearm"+s).origin;var h:=_at("Hand"+s)
	var target_basis:=h.basis.orthonormalized().slerp(orient.orthonormalized(),weight)
	var dest:=h.origin.lerp(handle-target_basis*_grip_in_hand[i],weight)
	var u:=a.distance_to(b);var v:=b.distance_to(h.origin);var d:=(dest-a).normalized()
	var l:=clampf(dest.distance_to(a),absf(u-v)+.002,u+v-.001)
	var along:=(l*l+u*u-v*v)/(2.*l)
	var pole:=Vector3(.85 if i==1 else -.85,-.37,.68)
	var lateral:=(pole-d*d.dot(pole)).normalized()
	var elbow:=a+d*along+lateral*sqrt(maxf(0.,u*u-along*along))
	_aim("UpperArm"+s,"Forearm"+s,elbow)
	_aim("Forearm"+s,"Hand"+s,a+d*l)
	_set_basis("Hand"+s,target_basis)
	var actual:=_at("Hand"+s)*_grip_in_hand[i]
	contact_error[i]=actual.distance_to(handle);contact_weight[i]=weight

func _plant_leg(i:int,sole:Vector3)->void:
	var s:=".R" if i else ".L";var a:=_at("Thigh"+s).origin;var b:=_at("Shin"+s).origin;var f:=_at("Foot"+s).origin
	var t:=Vector3(f.x,sole.y+float(_sole_to_ankle[i]),sole.z+.017)
	var u:=a.distance_to(b);var v:=b.distance_to(f);var d:=(t-a).normalized()
	var l:=clampf(a.distance_to(t),absf(u-v)+.002,u+v-.001);var h:=(l*l+u*u-v*v)/(2.*l)
	var pole:=Vector3(.09 if i else -.09,0.,-1.);var p:=(pole-d*d.dot(pole)).normalized()
	_aim("Thigh"+s,"Shin"+s,a+d*h+p*sqrt(maxf(0.,u*u-h*h)));_aim("Shin"+s,"Foot"+s,a+d*l);_set_basis("Foot"+s,_foot_basis[i])

func _near_delta(i:int,grip:Vector3,orient:Basis)->Vector3:
	var s:=".R" if i else ".L";var a:=_at("UpperArm"+s).origin;var b:=_at("Forearm"+s).origin;var w:=_at("Hand"+s).origin
	var v:=grip-orient*_grip_in_hand[i]-a;return v.limit_length(a.distance_to(b)+b.distance_to(w)-.003)-v

func _socket(c,n:String,fallback:Vector3)->Vector3:
	if c.has_method("art_socket"):return c.art_socket(n,fallback)
	if n=="right" and c._key==1:return c._hinge.transform*c._hinge_rest.affine_inverse()*Vector3(.001,.153,.034) if c._hinge.visible else Vector3(.001,.153,.034)
	if n=="right" and c._key==2:return Vector3(-.029,.092,0.)
	if n=="left" and c._key in [1,2]:return Vector3(-.036,-.062,.046) if c._key==1 else Vector3(-.056,-.1525,.0365)
	return fallback

func present(a)->void:
	if not is_instance_valid(player):return
	contact_error.fill(0.);contact_weight.fill(0.)
	var c=a._carry;var has:=is_instance_valid(c);var hanging:bool=has and c.hangs_by_handle()
	var active:int=a._action;var gait:float=a._weight;var jump:float=a._jump
	var strength:float=a._gesture();var progress:float=clampf(a._action_age/a._action_span(),0.,1.) if active else 0.
	var helm_active:=helm.size()==2
	var timed:=clock
	state="jump" if jump>.4 else ("run" if a._speed_weight>.55 else ("walk" if gait>.18 else "idle"))
	var clip:="Preview_Relaxed_Idle" if seat==0 else "Vlad_Dockside_Idle"
	var phase:=fmod(timed/(4.0 if seat==0 else 6.04),1.)
	if gait>.15 or jump>.1:
		clip="Preview_Walk_Cycle" if seat==0 else ("Vlad_Carry_Walk" if hanging else "Vlad_Walk_In_Place");phase=a._phase
	elif hanging:
		clip="Preview_Bucket_Carry" if seat==0 else "Vlad_Low_Carry";phase=fmod(timed/2.5,1.);state="carry"
	if active:
		state=["idle","scoop","pour","counter","valve","terminal","shop"][active]
		if active==2 and has and c._key==1 and seat==1:
			clip="Vlad_Bucket_Pour_Transition";phase=progress
	if helm_active:
		state="helm";clip="Preview_Relaxed_Idle" if seat==0 else "Vlad_Helm_Hold";phase=0.
	# Imported clips omit invariant tracks. Clear earlier procedural changes
	# before each seek rather than accumulating twist when a clip omits a bone.
	sk.reset_bone_poses();_sample(clip,phase)
	# Bend knees and counterpose the torso, not the character's gameplay root.
	var down:float=.09*a._landing+.09*jump+(strength*.14 if active==1 else 0.)
	skin.position.y=-down
	if down>.001:
		for side in [".L",".R"]:
			var th:=_at("Thigh"+side);var sh:=_at("Shin"+side)
			_set_basis("Thigh"+side,Basis(Vector3.RIGHT,down*-3.2)*th.basis)
			_set_basis("Shin"+side,Basis(Vector3.RIGHT,down*5.2)*sh.basis)
	if jump<.001 and (down>.001 or gait>.15):
		for i in 2:
			var point:Vector3=a._feet[i].to_global(Vector3(0,-.10,0))
			_plant_leg(i,to_local(point))
	var lean:=.16*strength if active==1 else (.13*strength if active==2 else 0.)
	if helm_active:lean=.28
	if lean>0.:
		var st:=_at("Spine");_set_basis("Spine",Basis(Vector3.RIGHT,-lean)*st.basis)
	if has:
		# Skin fingers are the only visible hands. Proxy fitted palms remain
		# in the old coordinate solver for interact-distance compatibility.
		for palm in c._palms:palm.layers=0;palm.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.visible=not helm_active
	if helm_active:
		for i in 2:
			var whe:=to_local(helm[i]);_curl(i,.66);_hand(i,whe,Basis(Vector3.RIGHT,1.05)*_grip_basis[i],1.)
	elif has:
		var gearbase:Transform3D=c.transform
		var authored_carry:bool=hanging and gait<.01 and jump<.01 and a._landing<.01 and not active
		var available:bool=c.has_method("set_art_offset") and ((not c._art_points.is_empty() and not c.is_compass()) or (c.is_compass() and is_instance_valid(c._compass_prop) and not c._compass_prop._art_parts.is_empty()))
		var fitted:=gearbase
		var main_i:=0 if c.is_compass() else 1
		var right_local:=_socket(c,"right",c.grip());var left_local:=_socket(c,"left",c.grip() if main_i==0 else c.support())
		# Seat-specific contact patch on the rolled underside, measured from
		# the full R7 shell and deformed skinned ring/middle fingers.
		if c._key==1 and active==2:
			left_local+=(Vector3(.009,-.012,.009) if seat==0 else Vector3(-.003,-.012,.006))*float(c._one_hand_support)
		# A genuinely low single-handed carry is positioned FROM the curled
		# actor hand, not from the old mannequin's wrist placement. Fade to
		# the existing physical tray trajectory on accepting an interaction.
		if hanging:
			var rest_weight:=1.-strength if active in [1,2] else 1.
			if active==2:rest_weight=1.-smoothstep(0.,.18,minf(progress,1.-progress))
			# Props19 +X follows the dowel; in model space point it along -Z.
			var fitted_basis:=Basis(Vector3.UP,deg_to_rad(81.42 if seat==0 else -102.))
			var swing:=sin(a._phase*TAU)*.045*gait
			var low_grip:Vector3=(Vector3(.35988766,.84342724,-.04102201) if seat==0 else Vector3(.326,.781,-.068))+Vector3(0,-down,swing)
			var low_basis:=fitted_basis*Basis(Vector3.RIGHT,swing*.9)
			if authored_carry:
				# Source pose stays intact, including its elbow plane and all
				# curled fingers. The rigid tool follows the real hand instead.
				var h:=_at("Hand.R");low_grip=h*_grip_in_hand[1];low_basis=h.basis.orthonormalized()*_grip_basis[1].inverse()*fitted_basis
			fitted.basis=gearbase.basis.orthonormalized().slerp(low_basis,rest_weight)
			fitted.origin=gearbase.origin.lerp(low_grip-low_basis*right_local,rest_weight)
		var work_support:float=clampf(c._one_hand_support,0.,1.) if hanging else (0. if c.is_compass() else 1.)
		# Fit the rigid item inside BOTH reach spheres rather than elongating
		# elbows or leaving visible daylight under a working handle. Never move
		# the physical jet through the tank wall to satisfy cosmetic IK.
		if not authored_carry and not (hanging and active==2):
			var before:=fitted.origin
			for iteration in 4:
				for i in 2:
					if i!=main_i and work_support<.998:continue
					var orientation:Basis=_grip_basis[i]
					if hanging and i==1:orientation=fitted.basis.orthonormalized()*Basis(Vector3.UP,deg_to_rad(81.42 if seat==0 else -102.)).inverse()*orientation
					elif hanging:orientation=Basis(Vector3.RIGHT,1.05)*orientation
					else:orientation=Basis(Vector3.RIGHT,.96 if i==main_i else 1.12)*orientation
					var here:=fitted*(right_local if i==1 else left_local)
					fitted.origin+=_near_delta(i,here,orientation)
			fitted.origin=before+(fitted.origin-before).limit_length(.09)
		if not available:fitted=gearbase
		for i in 2:
			if i==1 and authored_carry and available:
				contact_weight[i]=1.;contact_error[i]=(_at("Hand.R")*_grip_in_hand[i]).distance_to(fitted*right_local);continue
			var w:=1. if i==main_i else work_support
			if w<.001 and active>=3:w=.0
			if w<.001:continue
			var loc:=fitted*(right_local if i==1 else left_local)
			var basis:=_grip_basis[i]
			if hanging and i==1:
				var base_prop:=Basis(Vector3.UP,deg_to_rad(81.42 if seat==0 else -102.))
				basis=(fitted.basis.orthonormalized()*base_prop.inverse())*basis
			elif hanging:
				basis=Basis(Vector3.RIGHT,1.05)*basis
			else:
				basis=Basis(Vector3.RIGHT,.96 if main_i==i else 1.12)*basis
			_curl(i,w*(1. if hanging or c.is_compass() else .72))
			_hand(i,loc,basis,w)
		if c.has_method("set_art_offset"):
			c.set_art_offset(gearbase.affine_inverse()*fitted)
		if active>=3 and (hanging or c.is_compass()):
			var free:=0 if hanging else 1;var suffix:=".R" if free else ".L";var shoulder:=_at("UpperArm"+suffix).origin
			_hand(free,shoulder+Vector3(.065 if free else -.065,-.20,-.35),Basis(Vector3.RIGHT,1.)*_grip_basis[free],strength)
	_mounts()
