extends Node3D
## Camera-local hands. Five shapes are fitted to real 3D surfaces; a grip and
## its equipment always share one presentation transform. No gameplay state.
const BAIL_CENTER := Vector3(0.001,0.153,0.034)
const CUP_L := preload("res://gameplay/crew/grips/CupL.glb")
const CUP_R := preload("res://gameplay/crew/grips/CupR.glb")
const BAIL_L := preload("res://gameplay/crew/grips/BailL.glb")
const BAIL_R := preload("res://gameplay/crew/grips/BailR.glb")
const TUBE_L := preload("res://gameplay/crew/grips/TubeL.glb")
const TUBE_R := preload("res://gameplay/crew/grips/TubeR.glb")
const BAR_L := preload("res://gameplay/crew/grips/BarL.glb")
const BAR_R := preload("res://gameplay/crew/grips/BarR.glb")
const BRACE_L := preload("res://gameplay/crew/grips/BraceL.glb")
const BRACE_R := preload("res://gameplay/crew/grips/BraceR.glb")
const EDGE_L := preload("res://gameplay/crew/grips/EdgeL.glb")
const CARRY_BAR_R := preload("res://gameplay/crew/grips/CarryBarR.glb")
enum Shape { CUP, BAIL, TUBE, BAR, BRACE, EDGE, CARRY_BAR }
var _roots: Array[Node3D] = []
var _skin := StandardMaterial3D.new()
const SleeveShader = preload("res://gameplay/crew_sleeve.gdshader")
var _linen := ShaderMaterial.new()
var _trim := StandardMaterial3D.new()
var _strap := StandardMaterial3D.new()
var _costume := -1
var _seat := -1
var _pose_key := -1
var _meshes := {}
var _last_shapes: Array[int] = []
var _sculpts := {}
const HAND_LIGHT_LAYER := 1 << 18
var _bounce:OmniLight3D
var _camera:Camera3D
var _light_tick:=0.


const MarinaRig = preload("res://gameplay/marina_hand19.gd")
var _marina:Array=[]
var _support19:=0.
var _work19:=0.
var _bail19:=0.
var _pitch19:=0.
var _tier19:=0
var _kit19:=0
var _last19:Array=[]
# Displacement of each of the 49 original support-approach samples relative
# to its straight endpoint chord in camera-body axes (metres). Its endpoints
# are retargeted to the actual hip and currently moving vessel, not a fixed pose.
const ROUTE19 := [Vector3(-0.000000,0.000000,0.000000),Vector3(-0.006136,-0.003234,0.002737),Vector3(-0.012419,-0.006606,0.003981),Vector3(-0.018789,-0.010063,0.003906),Vector3(-0.025185,-0.013546,0.002685),Vector3(-0.031547,-0.017002,0.000492),Vector3(-0.037812,-0.020375,-0.002500),Vector3(-0.043922,-0.023608,-0.006117),Vector3(-0.049815,-0.026648,-0.010185),Vector3(-0.055430,-0.029437,-0.014531),Vector3(-0.060706,-0.031921,-0.018981),Vector3(-0.065583,-0.034043,-0.023362),Vector3(-0.070000,-0.035750,-0.027500),Vector3(-0.074107,-0.037038,-0.032011),Vector3(-0.078067,-0.037965,-0.037477),Vector3(-0.081836,-0.038571,-0.043672),Vector3(-0.085370,-0.038889,-0.050370),Vector3(-0.088627,-0.038957,-0.057347),Vector3(-0.091562,-0.038813,-0.064375),Vector3(-0.094133,-0.038490,-0.071230),Vector3(-0.096296,-0.038028,-0.077685),Vector3(-0.098008,-0.037461,-0.083516),Vector3(-0.099225,-0.036826,-0.088495),Vector3(-0.099903,-0.036161,-0.092399),Vector3(-0.100000,-0.035500,-0.095000),Vector3(-0.099455,-0.034771,-0.096435),Vector3(-0.098275,-0.033884,-0.097037),Vector3(-0.096523,-0.032859,-0.096875),Vector3(-0.094259,-0.031713,-0.096019),Vector3(-0.091544,-0.030462,-0.094537),Vector3(-0.088437,-0.029125,-0.092500),Vector3(-0.085001,-0.027719,-0.089977),Vector3(-0.081296,-0.026259,-0.087037),Vector3(-0.077383,-0.024765,-0.083750),Vector3(-0.073322,-0.023255,-0.080185),Vector3(-0.069174,-0.021743,-0.076412),Vector3(-0.065000,-0.020250,-0.072500),Vector3(-0.060188,-0.018546,-0.068336),Vector3(-0.054282,-0.016470,-0.063773),Vector3(-0.047578,-0.014132,-0.058828),Vector3(-0.040370,-0.011648,-0.053519),Vector3(-0.032954,-0.009129,-0.047862),Vector3(-0.025625,-0.006688,-0.041875),Vector3(-0.018678,-0.004437,-0.035576),Vector3(-0.012407,-0.002491,-0.028981),Vector3(-0.007109,-0.000960,-0.022109),Vector3(-0.003079,0.000039,-0.014977),Vector3(-0.000611,0.000397,-0.007601),Vector3(-0.000000,0.000000,0.000000)]

func _ready() -> void:
	for mat in [_skin,_trim,_strap]:
		mat.roughness = 0.87
	_linen.shader = SleeveShader
	_trim.vertex_color_use_as_albedo = true
	# Wrap the sun a little around soft skin. Unlike unshaded/emission this
	# still goes dark at night, without losing the thumb in a hard terminator.
	_skin.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	_skin.roughness = 0.68
	_skin.vertex_color_use_as_albedo = true
	# A shadowless, very short sky bounce on the local skin/cloth only.
	# Avoid lighting the island, the prop, or a distant co-op avatar. Without
	# this reflected light the backlit palm/fingers collapse to one flat patch.
	_camera=get_parent().get_parent() as Camera3D if get_parent() and get_parent().get_parent() else null
	_linen.set_shader_parameter("camera_bound",_camera!=null)
	if _camera:
		_bounce=OmniLight3D.new()
		_bounce.name="HandSkylight"
		_bounce.light_cull_mask=HAND_LIGHT_LAYER
		_bounce.shadow_enabled=false
		_bounce.light_specular=.18
		_bounce.light_color=Color("#ffe6d1")
		_bounce.omni_range=.94
		_bounce.omni_attenuation=1.0
		_bounce.position=Vector3(-.14,.21,.23)
		add_child(_bounce)
		_sync_bounce()
	set_process(_camera!=null)
	for idx in 2:
		var hand := Node3D.new()
		hand.name = "RightHand" if idx==1 else "LeftHand"
		add_child(hand)
		_roots.append(hand)
		var part := MeshInstance3D.new()
		part.name = "FittedHandAndSleeve"
		if _bounce:
			part.layers=HAND_LIGHT_LAYER
			# The shader moves the distal cloth past its rest mesh bounds.
			# Conservative local bounds for two ~0.6 m arms, never a world unit.
			part.custom_aabb=AABB(Vector3(-1.25,-1.25,-1.25),Vector3(2.5,2.5,2.5))
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hand.add_child(part)
	set_crew_slot(0)
	set_grip(0,0)

func _sync_bounce()->void:
	if not _bounce:return
	var env:=_camera.environment
	var daylight:=smoothstep(.325,.415,env.ambient_light_energy) if env else 1.
	# The sky palette already provides the dusk transition; never light dark
	# hands with a white headlamp or affect positions/network simulation.
	_bounce.light_energy=lerpf(.012,.19,daylight)
	_bounce.light_color=Color("#a3bad7").lerp(Color("#ffe8d9"),daylight)

func _process(delta:float)->void:
	if not is_visible_in_tree():return
	_light_tick-=delta
	if not _marina.is_empty():_pose19()
	if _light_tick<=0.:
		_light_tick=.16
		_sync_bounce()

func set_crew_slot(seat: int) -> void:
	seat = clampi(seat,0,1)
	if _seat==seat:
		return
	_seat = seat
	_costume = -1
	_skin.albedo_color = Color("#dd9c75") if seat==0 else Color("#ca8e64")
	_linen.set_shader_parameter("cloth_tint", Color("#da6047") if seat==0 else Color("#277d81"))
	_trim.albedo_color = Color("#f0b47d") if seat==0 else Color("#8dc4ad")
	_strap.albedo_color = Color("#277d81") if seat==0 else Color("#233f53")

	if _camera and _roots.size()==2 and bool(ProjectSettings.get_setting("art/marina19_enabled",true)):
		if _marina.is_empty():_marina=[MarinaRig.new(),MarinaRig.new()]
		_last19.clear()
		var valid:=true
		for i in 2:
			if not _marina[i].attach(_roots[i].get_child(0),seat,i):valid=false
		if not valid:
			# Bad optional art never changes inventory, player, action or HUD.
			for old_rig in _marina:old_rig.detach()
			_marina.clear()
			push_warning("Marina render rig unavailable; using legacy hand visuals.")
			var was:=_pose_key;_pose_key=-1
			if was==-2:set_compass_grip()
			else:set_grip(_tier19,_kit19)
		elif _pose_key==-2 or _pose_key>=0:_pose19()

func set_costume(id:int)->void:
	if _costume==id or id<0 or id>2:return
	_costume=id
	for rig in _marina:rig.costume(id)
	var art:=preload("res://resort_wear/wardrobe_art.gd")
	var base:Color=Color("#da6047") if _seat==0 else Color("#277d81")
	var trim:Color=Color("#f0b47d") if _seat==0 else Color("#8dc4ad")
	_linen.set_shader_parameter("cloth_tint",base if id==0 else art.CLOTH[id])
	_trim.albedo_color=trim if id==0 else art.TRIM[id]

static func _anchor(kind: int, point: Vector3, along := Vector3.RIGHT, width := 1.0, height := 1.0, depth := 1.0) -> Dictionary:
	var x := along.normalized()
	var z := (Vector3.BACK-x*x.dot(Vector3.BACK)).normalized()
	var y := z.cross(x).normalized()
	return {"shape":kind,"xf":Transform3D(Basis(x*width,y*height,z*depth),point)}

# Coconut has a 0.91-depth shell. Swing the grip forward along the ellipse
# (not around a perfect sphere) so fingertips are readable from the actual
# camera without opening the silhouette or putting them into the husk.
static func _shell_side(angle_deg:float) -> Dictionary:
	var oval:=Basis.from_scale(Vector3(1.,1.,.91))
	return {"shape":Shape.CUP,"xf":Transform3D(oval*Basis(Vector3.UP,deg_to_rad(angle_deg))*oval.inverse(),Vector3.ZERO)}

# Rotate a closed palm about the grip rather than rotating the item away:
# thumb opposes the curled fingertips, while the handle remains coincident.
static func _rolled(grip:Dictionary,degrees:float) -> Dictionary:
	var xf:Transform3D=grip.xf
	xf.basis=xf.basis*Basis(Vector3.RIGHT,deg_to_rad(degrees))
	grip.xf=xf
	return grip

# Reorient the supporting palm along the near lip, where a player can actually
# see it wrapping under the floor, instead of hiding a flat hand behind the body.
static func _shelf(at:Vector3,yaw:float=-62.) -> Dictionary:
	return {"shape":Shape.BRACE,"xf":Transform3D(Basis(Vector3.UP,deg_to_rad(yaw)),at)}

# The fingertips curl +Y beyond a real lower rim: the sculpt turns up at
# local Z=-20 mm. Align this line with the physical base instead of pushing
# the whole flat hand through its wall. Use only where a distinct edge exists.
static func _edge(at:Vector3,yaw:float=180.,palm_width:float=1.) -> Dictionary:
	return {"shape":Shape.EDGE,"xf":Transform3D(Basis(Vector3.UP,deg_to_rad(yaw))*Basis.from_scale(Vector3(palm_width,1.,1.)),at)}

## Anchors follow the actual modeled handle centres. Non-handled props receive
## a shallow supporting palm, never a fist suspended alongside an empty wall.
static func grip_anchors(tier: int, kit: int) -> Array[Dictionary]:
	if kit==1: # Dipper dark grip and bottom of the offset metal bowl.
		return [_edge(Vector3(-.051,-.092,.004),160.,.88),
			_anchor(Shape.BAR,Vector3(.131,.045,-.068),Vector3(.99,.06,-.30),.92,1.0,.72)]
	if kit==2: # Intake pump carry bar and underside of its metal cradle.
		return [_edge(Vector3(-.011,-.131,.018)),
			_anchor(Shape.BAR,Vector3(.061,-.003,-.039),Vector3.RIGHT,1.0,1.00,.81)]
	if kit==3: # Rolltop dry loop, steady it from under the liquid bladder.
		return [_edge(Vector3(-.041,-.1315,.0135)),
			_anchor(Shape.TUBE,Vector3(.002,.114,-.025),Vector3.RIGHT,1.0,.82,.82)]
	match tier:
		0:
			return [_shell_side(3.),_shell_side(-2.)]
		1:
			return [_edge(Vector3(-.036,-.062,.046),142.),_rolled(_anchor(Shape.BAIL,BAIL_CENTER,Vector3.RIGHT,1.0,1.12,1.12),-18.)]
		2:
			return [_edge(Vector3(-.056,-.1525,.0365)),
				_anchor(Shape.BAR,Vector3(-.029,.092,0),Vector3.RIGHT,.87,1.02,1.06)]
		3:
			return [_edge(Vector3(-.051,-.160,.0455)),
				_anchor(Shape.TUBE,Vector3(-.006,.106,0),Vector3.RIGHT,.89,.93,.93)]
		4:
			return [_edge(Vector3(.000,-.157,.0305)),
				_anchor(Shape.TUBE,Vector3(.012,.091,.045),Vector3.RIGHT,.94,.93,.93)]
		5:
			return [_anchor(Shape.TUBE,Vector3(-.128,.006,.008),Vector3(-.02,1,-.16),.80,.86,.86),
				_anchor(Shape.TUBE,Vector3(.128,.006,.008),Vector3(.02,-1,.16),.80,.86,.86)]
		6:
			return [_edge(Vector3(.006,-.133,.030),180.,.91),
				_anchor(Shape.TUBE,Vector3(.035,.080,.045),Vector3.RIGHT,.95,.93,.93)]
		7:
			return [_edge(Vector3(-.024,-.133,.047)),
				_anchor(Shape.TUBE,Vector3(.001,.117,.037),Vector3.RIGHT,1.0,.91,.91)]
		8:
			return [_shelf(Vector3(-.060,-.139,.032)),
				_anchor(Shape.TUBE,Vector3(0,.104,.009),Vector3.RIGHT,1.0,.88,.88)]
		_:
			return [_edge(Vector3(-.025,-.124,.043)),
				_anchor(Shape.TUBE,Vector3(.057,.066,.049),Vector3.RIGHT,.97,.92,.92)]

## The dial is not a miniature pump. This location is in the actual compass
## coordinates; fingers turn around the leather boot, below the porcelain dial.
static func compass_anchor() -> Dictionary:
	return _edge(Vector3(.032,-.0305,.05543),-150.)

func set_compass_grip() -> void:
	if _roots.size()!=2 or _pose_key==-2:
		return
	_pose_key=-2
	if not _marina.is_empty():
		_pose19();return
	_roots[0].transform=Transform3D.IDENTITY
	_roots[1].transform=Transform3D.IDENTITY
	_linen.set_shader_parameter("body_carry",false)
	(_roots[0].get_child(0) as MeshInstance3D).mesh=_fitted_mesh(compass_anchor(),0)
	_roots[0].show()
	_roots[1].hide()

## One-handed load carry is a body posture, not a way of showing both skins.
static func carry_one_handed(tier: int, kit: int) -> bool:
	return kit==0 and tier in [1,2]

func set_carry_pose(tier:int,kit:int,support:float,working:float,pitch:float,bail_angle:=0.) -> void:
	if _roots.size()!=2 or _camera==null:return
	if not _marina.is_empty():
		_tier19=tier;_kit19=kit;_support19=clampf(support,0.,1.);_work19=clampf(working,0.,1.);_pitch19=pitch;_bail19=bail_angle
		_pose19();return
	var relaxed:=carry_one_handed(tier,kit)
	_linen.set_shader_parameter("body_carry",relaxed)
	_linen.set_shader_parameter("body_pitch",pitch)
	_linen.set_shader_parameter("work_blend",working)
	_roots[0].visible=not relaxed or support>.002
	_roots[1].visible=true
	_roots[0].transform=Transform3D.IDENTITY
	_roots[1].transform=Transform3D.IDENTITY
	if not relaxed:return
	# The round bail can roll around the fingers with the wrist without any
	# relative slip through its centre. Neutral hanging and working grips
	# differ continuously. A rectangular can handle keeps its exact fitting.
	if tier==1:
		var turn:=Basis(Vector3.RIGHT,deg_to_rad(lerpf(-77.,0.,working)))
		_roots[1].transform=Transform3D(turn,BAIL_CENTER-turn*BAIL_CENTER)
		if absf(bail_angle)>.00001:
			var pin:=Vector3(0.,.055,0.)
			var hinge:=Basis(Vector3.RIGHT,bail_angle)
			_roots[1].transform=Transform3D(hinge,pin-hinge*pin)*_roots[1].transform
			# Fingers stay round the wooden grip, which can turn inside a
			# round bail. Don't roll the wrist over just because it swung.
			var new_at:=pin+hinge*(BAIL_CENTER-pin)
			var palm_roll:=Basis(Vector3.RIGHT,-bail_angle*.95)
			_roots[1].transform=Transform3D(palm_roll,new_at-palm_roll*new_at)*_roots[1].transform
	if support<1.:
		var inv:Basis=(get_parent() as Node3D).basis.inverse()
		_roots[0].position=inv*Vector3(-.25,-.33,.06)*(1.-support)

func set_grip(tier: int, kit: int) -> void:
	if _roots.size()!=2:
		return
	tier = clampi(tier,0,9)
	kit = clampi(kit,0,3)
	var key := tier+16*kit
	if key==_pose_key:
		return
	_pose_key = key
	if not _marina.is_empty():
		_tier19=tier;_kit19=kit;_support19=0.;_work19=0.;_bail19=0.
		_pose19();return
	_roots[0].transform=Transform3D.IDENTITY
	_roots[1].transform=Transform3D.IDENTITY
	_roots[0].show()
	_roots[1].show()
	var shape_key := tier if kit==0 else 16*kit
	if not _meshes.has(shape_key):
		var shapes := grip_anchors(tier,kit)
		if tier==2 and kit==0 and _camera!=null:
			shapes[1]["shape"]=Shape.CARRY_BAR
		_meshes[shape_key] = [_fitted_mesh(shapes[0],0),_fitted_mesh(shapes[1],1)]
	_last_shapes.erase(shape_key)
	_last_shapes.append(shape_key)
	while _last_shapes.size()>4:
		_meshes.erase(_last_shapes.pop_front())
	for i in 2:
		(_roots[i].get_child(0) as MeshInstance3D).mesh = _meshes[shape_key][i]
	if _camera!=null:
		set_carry_pose(tier,kit,0.,0.,asin(clampf(-_camera.global_basis.z.y,-1.,1.)))

func _sculpt(kind: int, index: int) -> Mesh:
	var code := kind*2+index
	if _sculpts.has(code):
		return _sculpts[code]
	var pairs := [[CUP_L,CUP_R],[BAIL_L,BAIL_R],[TUBE_L,TUBE_R],[BAR_L,BAR_R],[BRACE_L,BRACE_R],[EDGE_L,BRACE_R],[BAR_L,CARRY_BAR_R]]
	var scene: PackedScene = pairs[kind][index]
	var instance := scene.instantiate()
	var piece := instance as MeshInstance3D
	if not piece:
		piece = instance.find_child("GripShape",true,false) as MeshInstance3D
	var mesh := piece.mesh
	_sculpts[code] = mesh
	instance.free()
	return mesh

func _fitted_mesh(anchor: Dictionary,index: int) -> ArrayMesh:
	var kind := int(anchor.shape)
	var xf: Transform3D = anchor.xf
	var bundle := ArrayMesh.new()
	_commit_piece(bundle,_sculpt(kind,index),xf,_skin)
	var side := 1.0 if index==1 else -1.0
	var cuff_at: Vector3
	var wrist_start: Vector3
	match kind:
		Shape.CUP:
			cuff_at = xf*Vector3(.137*side,-.106,.133)
			wrist_start = xf*Vector3(.102*side,-.081,.109)
		Shape.CARRY_BAR:
			cuff_at = xf*Vector3(.066,.039,.116)
			wrist_start = xf*Vector3(.041,.016,.090)
		Shape.BRACE,Shape.EDGE:
			cuff_at = xf*Vector3(.086*side,-.073,.115)
			wrist_start = xf*Vector3(.040*side,-.040,.073)
		_:
			var depth: float = [.0,.006,.011,.026][kind]
			cuff_at = xf*Vector3(.073*side,-.025,.098+depth)
			wrist_start = xf*Vector3(.041*side,-.006,.065+depth)
	# Start tangent to the wrist and gradually arc back towards the shoulder.
	# Two co-axial cylinders used to kink sharply at the wrist, exposing an
	# apparent gap between skin and cuff at side handles (notably the samovar).
	var wrist_axis := (cuff_at-wrist_start).normalized()
	var seam_start := cuff_at - wrist_axis*.013
	var elbow := Vector3(side*(.250 if kind!=Shape.CUP else .282),-.218 if cuff_at.y>.015 else -.244,.324)
	if kind==Shape.BRACE or kind==Shape.EDGE:
		elbow = Vector3(side*.248,-.247,.310)
	var cuff_end := cuff_at+wrist_axis*.018
	var back := (elbow-cuff_end).normalized()
	# Shaped cuff: narrow fabric welt, lifted stitched bead and a second fold.
	_fabric(bundle,seam_start,seam_start+wrist_axis*.010,cuff_end-wrist_axis*.009,cuff_end,
		[Vector3(0,.026,.0305),Vector3(.09,.029,.033),Vector3(.25,.0294,.0338),
		Vector3(.31,.029,.0331),Vector3(.76,.0295,.0345),Vector3(.82,.0301,.0352),
		Vector3(.94,.0308,.0358),Vector3(1,.0297,.0347)],_trim)
	# Radius varies like an actual tapered forearm, flattened across the ulna,
	# with subtle cross folds in the cuff area rather than conical pipe sides.
	_fabric(bundle,cuff_end-wrist_axis*.003,cuff_end+wrist_axis*.036,elbow-back*.065,elbow,
		[Vector3(0,.0285,.0339),Vector3(.08,.0296,.0347),Vector3(.13,.0325,.0374),
		Vector3(.18,.0308,.0353),Vector3(.30,.0334,.0383),Vector3(.37,.0329,.0371),
		Vector3(.57,.0402,.043),Vector3(.78,.0456,.048),Vector3(1,.0468,.0501)],_linen)
	if index==1:
		# Band follows the sculpted wrist axis (not elbow rollout at side grips).
		var band_at := cuff_at-wrist_axis*.027
		var band_radius := .0285*sqrt(xf.basis.y.length())
		_commit_tube(bundle,band_at-wrist_axis*.010,band_at+wrist_axis*.010,band_radius,band_radius+.0007,_strap)
	return bundle

## A single lit/closed-in-the-wrist fabric shell per section. Rings share vertices,
## have explicit radial normals and follow a cubic rather than pointing directly
## from a hand center to the screen edge. Geometry is built once on equipment swap.
func _fabric(target: ArrayMesh,a: Vector3,b: Vector3,c: Vector3,d: Vector3,rings: Array,mat: Material) -> void:
	const SIDES := 20
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors:=PackedColorArray()
	var indices := PackedInt32Array()
	var uv:=PackedVector2Array()
	var uv2:=PackedVector2Array()
	var custom:=PackedFloat32Array()
	var offsets:=PackedFloat32Array()
	var tangents:=PackedFloat32Array()
	var flexible:=mat==_linen
	for i in rings.size():
		var ring:Vector3=rings[i]
		var t:=ring.x
		var point:=a.bezier_interpolate(b,c,d,t)
		var velocity:=a.bezier_derivative(b,c,d,t)
		var tangent:=velocity.normalized()
		var lateral:=(Vector3.RIGHT-tangent*tangent.x).normalized()
		var dorsal:=tangent.cross(lateral)
		for j in SIDES:
			var angle:=TAU*float(j)/SIDES
			var x:=cos(angle)
			var y:=sin(angle)
			# Nearly invisible bias of the cloth weave, strongest on the arm.
			var wrinkle:=1.+.014*cos(3.*angle+.55*t)
			vertices.append(point+(lateral*x*ring.z+dorsal*y*ring.y)*wrinkle)
			normals.append((lateral*x/ring.z+dorsal*y/ring.y).normalized())
			var seam:=smoothstep(.85,1.,cos(angle+.85))
			var tint:=clampf(1.-seam*.08-.035*cos(t*13.+angle),.85,1.)
			if mat==_trim and (i==2 or i==5):tint*=.83
			colors.append(Color(tint,tint,tint,1.))
			if flexible:
				uv.append(Vector2(t,velocity.length()))
				uv2.append(Vector2(d.x,d.y))
				custom.append_array(PackedFloat32Array([c.x,c.y,c.z,d.z]))
				var radius:Vector3=vertices[-1]-point
				offsets.append_array(PackedFloat32Array([radius.x,radius.y,radius.z]))
				tangents.append_array(PackedFloat32Array([tangent.x,tangent.y,tangent.z,1.]))
			if i>0:
				var k:=(i-1)*SIDES+j
				var n:=(i-1)*SIDES+(j+1)%SIDES
				indices.append_array(PackedInt32Array([k,k+SIDES,n,n,k+SIDES,n+SIDES]))
	var arrays: Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=indices
	var flags:=0
	if flexible:
		arrays[Mesh.ARRAY_TEX_UV]=uv
		arrays[Mesh.ARRAY_TEX_UV2]=uv2
		arrays[Mesh.ARRAY_CUSTOM0]=custom
		arrays[Mesh.ARRAY_CUSTOM1]=offsets
		arrays[Mesh.ARRAY_TANGENT]=tangents
		flags=(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	target.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},flags)
	target.surface_set_material(target.get_surface_count()-1,mat)

func _commit_tube(target: ArrayMesh, a: Vector3,b: Vector3,r0: float,r1: float,mat: Material) -> void:
	var tube := CylinderMesh.new()
	tube.radial_segments = 24
	tube.rings = 2
	tube.bottom_radius = r0
	tube.top_radius = r1
	tube.height = a.distance_to(b)
	var basis := Basis(Quaternion(Vector3.UP,(b-a).normalized()))
	_commit_piece(target,tube,Transform3D(basis,(a+b)*.5),mat)

func _commit_piece(target: ArrayMesh,src: Mesh,xf: Transform3D,mat: Material) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.append_from(src,0,xf)
	surface.set_material(mat)
	surface.commit(target)

# R7 samovar grips are mirrored around X (not merely rotated in Y).
# Two calibrated rigid frames around the wooden sleeves retain life-size palms.
const SAMOVAR19 := [
 Transform3D(Basis(Vector3(-0.00092149,0.98446020,-0.17560541),Vector3(0.00867927,0.17560674,0.98442214),Vector3(0.99996191,-0.00061699,-0.00870622)),Vector3(-0.00331166,0.00015376,0.00405736)),
 Transform3D(Basis(Vector3(-0.03293051,-0.97942488,0.19910419),Vector3(0.48099398,0.15909526,0.86216790),Vector3(-0.87610523,0.12415954,0.46585838)),Vector3(0.00208748,0.00012518,0.00718762))
]
## All transforms below are visual. A rigid hand grasps the actual physical
## socket, a shoulder stays attached to the player even while looking down.
# Calibrated to the underside of the actual R7 meshes. Each tripod is
# (X rotation, Z rotation, vertical translation in metres). Placing the
# wrist origin directly on a bottom marker used to put the curled fingers
# up to several centimetres INSIDE a can. The pads, not the wrist, bear it.
const SUPPORT19:=[Vector3.ZERO,Vector3(8,18,-.072088),Vector3(24,0,-.073369),
 Vector3(24,0,-.074319),Vector3(-32,18,-.039267),Vector3.ZERO,
 Vector3(16,-42,-.092048),Vector3(0,18,-.069998),Vector3(24,0,-.075569),Vector3(24,0,-.073219)]
const SUPPORT_KIT19:=[Vector3.ZERO,Vector3(8,-6,-.069443),Vector3(32,0,-.073723),Vector3(-32,-6,-.041386)]
func _shelf19(point:Vector3)->Transform3D:
	var q:Vector3=SUPPORT_KIT19[_kit19] if _kit19>0 else SUPPORT19[_tier19]
	return Transform3D(Basis(Vector3.RIGHT,deg_to_rad(q.x))*Basis(Vector3.BACK,deg_to_rad(q.y))*Basis(Vector3.UP,PI),point+Vector3.UP*q.z)

func _pose19()->void:
	if _marina.size()!=2 or not is_instance_valid(_camera):return
	var compass:=_pose_key==-2
	var relaxed:bool=not compass and carry_one_handed(_tier19,_kit19)
	var pitch:=asin(clampf(-_camera.global_basis.z.y,-1.,1.))
	# body_to_local maps level-camera/body coordinates into the item frame.
	var body:=global_transform.affine_inverse()*_camera.global_transform*Transform3D(Basis(Vector3.RIGHT,-pitch),Vector3.ZERO)
	var holder:=get_parent()
	var anchors:Array=grip_anchors(_tier19,_kit19) if not compass else [compass_anchor(),compass_anchor()]
	var is_pour:=relaxed and _support19>.0001
	var sockets:Array[Vector3]=[]
	var prop_holder=holder.get_node_or_null("TideCompassProp") if compass else holder
	for i in 2:
		var fallback:Vector3=anchors[i].xf.origin
		if not compass and _kit19==0:
			if _tier19==0:fallback=Vector3(-.073 if i==0 else .073,-.015,.048)
			elif _tier19==1 and i==1:
				var pin:=Vector3(0,.055,0);fallback=pin+Basis(Vector3.RIGHT,_bail19)*(BAIL_CENTER-pin)
		sockets.append(prop_holder.art_socket("left" if i==0 else "right",fallback) if prop_holder and prop_holder.has_method("art_socket") else fallback)
	var current:Array=[_pose_key,_seat,_support19,_work19,body,sockets[0],sockets[1]]
	if current==_last19:return
	_last19=current
	for i in 2:
		var hand:=_roots[i];var r:MarinaRig=_marina[i]
		var side:=1. if i==1 else -1.
		hand.visible=not(compass and i==1)
		if not hand.visible:continue
		var anchor:Transform3D=anchors[i].xf
		var socket:Vector3=sockets[i]
		var stage:=Transform3D.IDENTITY
		if compass:
			r.sample(4,4,0.)
			# The compass pose is authored in item coordinates, not relative to the rim.
			stage.origin=socket-compass_anchor().xf.origin
		elif _kit19==0 and _tier19==0:
			r.sample(3,3,0.)
			# Coconut's fist is authored around the shell origin on BOTH sides.
			var shell_socket:=Vector3(.073*side,-.015,.048)
			stage.origin=socket-shell_socket
		elif relaxed and i==1:
			var start:=1 if _tier19==1 else 2
			var end:=(8 if is_pour else 7) if _tier19==1 else (10 if is_pour else 9)
			r.sample(start,end,_work19,_tier19==2)
			if _tier19==1:
				# Wood and the corrective fingertips were fitted in carry palm
				# space, including scoop/pour. Let the bail rotate about its own
				# pin; rotation about its round handle is not imparted to a wrist.
				var palm_adjust:=r.palm_keys[1]*r.palm_transform().affine_inverse()
				stage=Transform3D(Basis.IDENTITY,socket)*palm_adjust
			else:
				stage.origin=socket
		elif relaxed:
			var u:=_support19;var smooth:=smoothstep(0.,1.,u)
			r.sample(0,5 if _tier19==1 else 6,smooth)
			# Before the pour the left hand is free at its own hip, not glued
			# under the carried bucket. Use the same path in reverse on return.
			var rest:=body*Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3(-.32,-.61,-.135))
			var support_end:=_shelf19(socket)
			var a:Vector3=rest*r.palm_keys[0].origin
			var b:Vector3=support_end*r.palm_keys[5 if _tier19==1 else 6].origin
			var tick:=u*48.;var j:=mini(47,floori(tick))
			var bow:Vector3=ROUTE19[j].lerp(ROUTE19[j+1],tick-float(j))
			stage.basis=rest.basis.orthonormalized().slerp(support_end.basis,smooth)
			stage.origin=a.lerp(b,u)+body.basis*bow-stage.basis*r.palm_transform().origin
		elif _kit19==0 and _tier19==5:
			r.sample(1,2,.50 if i==0 else .75)
			stage=SAMOVAR19[i];stage.origin+=socket
		elif i==1:
			var broad:=_kit19==2
			r.sample(2 if broad else 1,2 if broad else 1,0.)
			# Turn the wrist behind the instrument rather than driving a
			# downward carrying hand through an upright bridge or bowl.
			stage=Transform3D(anchor.basis.orthonormalized()*Basis(Vector3.RIGHT,deg_to_rad(17. if broad else 42.)),socket+(Vector3(.0025,.003,-.002) if broad else Vector3.ZERO))
		else:
			r.sample(6,6,0.)
			stage=_shelf19(socket)
		hand.transform=stage
		var model_to_body:=stage.affine_inverse()*body
		var body_shoulder:=Vector3(side*.31,-.155,.10)
		var pole:=Vector3(side*.65,-.75,.41)
		r.solve(model_to_body*body_shoulder,model_to_body.basis*pole)
