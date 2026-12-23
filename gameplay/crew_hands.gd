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
enum Shape { CUP, BAIL, TUBE, BAR, BRACE, EDGE }
var _roots: Array[Node3D] = []
var _skin := StandardMaterial3D.new()
const SleeveShader = preload("res://gameplay/crew_sleeve.gdshader")
var _linen := ShaderMaterial.new()
var _trim := StandardMaterial3D.new()
var _strap := StandardMaterial3D.new()
var _seat := -1
var _pose_key := -1
var _meshes := {}
var _last_shapes: Array[int] = []
var _sculpts := {}
const HAND_LIGHT_LAYER := 1 << 18
var _bounce:OmniLight3D
var _camera:Camera3D
var _light_tick:=0.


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
	if _light_tick<=0.:
		_light_tick=.16
		_sync_bounce()

func set_crew_slot(seat: int) -> void:
	seat = clampi(seat,0,1)
	if _seat==seat:
		return
	_seat = seat
	_skin.albedo_color = Color("#dd9c75") if seat==0 else Color("#ca8e64")
	_linen.set_shader_parameter("cloth_tint", Color("#da6047") if seat==0 else Color("#277d81"))
	_trim.albedo_color = Color("#f0b47d") if seat==0 else Color("#8dc4ad")
	_strap.albedo_color = Color("#277d81") if seat==0 else Color("#233f53")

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
	(_roots[0].get_child(0) as MeshInstance3D).mesh=_fitted_mesh(compass_anchor(),0)
	_roots[0].show()
	_roots[1].hide()

func set_grip(tier: int, kit: int) -> void:
	if _roots.size()!=2:
		return
	tier = clampi(tier,0,9)
	kit = clampi(kit,0,3)
	var key := tier+16*kit
	if key==_pose_key:
		return
	_pose_key = key
	_roots[0].show()
	_roots[1].show()
	var shape_key := tier if kit==0 else 16*kit
	if not _meshes.has(shape_key):
		var shapes := grip_anchors(tier,kit)
		_meshes[shape_key] = [_fitted_mesh(shapes[0],0),_fitted_mesh(shapes[1],1)]
	_last_shapes.erase(shape_key)
	_last_shapes.append(shape_key)
	while _last_shapes.size()>4:
		_meshes.erase(_last_shapes.pop_front())
	for i in 2:
		(_roots[i].get_child(0) as MeshInstance3D).mesh = _meshes[shape_key][i]

func _sculpt(kind: int, index: int) -> Mesh:
	var code := kind*2+index
	if _sculpts.has(code):
		return _sculpts[code]
	var pairs := [[CUP_L,CUP_R],[BAIL_L,BAIL_R],[TUBE_L,TUBE_R],[BAR_L,BAR_R],[BRACE_L,BRACE_R],[EDGE_L,BRACE_R]]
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
