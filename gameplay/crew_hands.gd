extends Node3D
## Camera-local hands. Five shapes are fitted to real 3D surfaces; a grip and
## its equipment always share one presentation transform. No gameplay state.
const BAIL_CENTER := Vector3(0.001,0.153,-0.052)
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
enum Shape { CUP, BAIL, TUBE, BAR, BRACE }
var _roots: Array[Node3D] = []
var _skin := StandardMaterial3D.new()
var _linen := StandardMaterial3D.new()
var _trim := StandardMaterial3D.new()
var _strap := StandardMaterial3D.new()
var _seat := -1
var _pose_key := -1
var _meshes := {}
var _last_shapes: Array[int] = []
var _sculpts := {}

func _ready() -> void:
	for mat in [_skin,_linen,_trim,_strap]:
		mat.roughness = 0.87
	_skin.roughness = 0.74
	for idx in 2:
		var hand := Node3D.new()
		hand.name = "RightHand" if idx==1 else "LeftHand"
		add_child(hand)
		_roots.append(hand)
		var part := MeshInstance3D.new()
		part.name = "FittedHandAndSleeve"
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hand.add_child(part)
	set_crew_slot(0)
	set_grip(0,0)

func set_crew_slot(seat: int) -> void:
	seat = clampi(seat,0,1)
	if _seat==seat:
		return
	_seat = seat
	_skin.albedo_color = Color("#dd9c75") if seat==0 else Color("#ca8e64")
	_linen.albedo_color = Color("#da6047") if seat==0 else Color("#277d81")
	_trim.albedo_color = Color("#f0b47d") if seat==0 else Color("#8dc4ad")
	_strap.albedo_color = Color("#277d81") if seat==0 else Color("#233f53")

static func _anchor(kind: int, point: Vector3, along := Vector3.RIGHT, width := 1.0, height := 1.0, depth := 1.0) -> Dictionary:
	var x := along.normalized()
	var z := (Vector3.BACK-x*x.dot(Vector3.BACK)).normalized()
	var y := z.cross(x).normalized()
	return {"shape":kind,"xf":Transform3D(Basis(x*width,y*height,z*depth),point)}

## Anchors follow the actual modeled handle centres. Non-handled props receive
## a shallow supporting palm, never a fist suspended alongside an empty wall.
static func grip_anchors(tier: int, kit: int) -> Array[Dictionary]:
	if kit==1: # Dipper dark grip and bottom of the offset metal bowl.
		return [_anchor(Shape.BRACE,Vector3(-.052,-.092,.000)),
			_anchor(Shape.BAR,Vector3(.131,.045,-.068),Vector3(.99,.06,-.30),.92,1.0,.72)]
	if kit==2: # Intake pump carry bar and underside of its metal cradle.
		return [_anchor(Shape.BRACE,Vector3(-.012,-.129,-.006)),
			_anchor(Shape.BAR,Vector3(.061,-.003,-.039),Vector3.RIGHT,1.0,1.62,1.33)]
	if kit==3: # Rolltop dry loop, steady it from under the liquid bladder.
		return [_anchor(Shape.BRACE,Vector3(-.052,-.133,-.006)),
			_anchor(Shape.TUBE,Vector3(.002,.114,-.025),Vector3.RIGHT,1.0,.82,.82)]
	match tier:
		0:
			return [_anchor(Shape.CUP,Vector3.ZERO),_anchor(Shape.CUP,Vector3.ZERO)]
		1:
			return [_anchor(Shape.BRACE,Vector3(-.046,-.064,.014)),_anchor(Shape.BAIL,BAIL_CENTER)]
		2:
			return [_anchor(Shape.BRACE,Vector3(-.053,-.154,.025)),
				_anchor(Shape.BAR,Vector3(-.029,.092,0),Vector3.RIGHT,.87,1.02,1.06)]
		3:
			return [_anchor(Shape.BRACE,Vector3(-.050,-.163,.031)),
				_anchor(Shape.TUBE,Vector3(-.006,.106,0),Vector3.RIGHT,.89,.93,.93)]
		4:
			return [_anchor(Shape.BRACE,Vector3(-.033,-.158,.027)),
				_anchor(Shape.TUBE,Vector3(.012,.091,.045),Vector3.RIGHT,.94,.93,.93)]
		5:
			return [_anchor(Shape.BRACE,Vector3(-.052,-.131,.022)),
				_anchor(Shape.TUBE,Vector3(.128,.006,.008),Vector3(.02,-1,.16),.80,.86,.86)]
		6:
			return [_anchor(Shape.BRACE,Vector3(-.054,-.138,.033)),
				_anchor(Shape.TUBE,Vector3(.035,.080,.045),Vector3.RIGHT,.95,.93,.93)]
		7:
			return [_anchor(Shape.BRACE,Vector3(-.044,-.139,.026)),
				_anchor(Shape.TUBE,Vector3(.001,.117,.037),Vector3.RIGHT,1.0,.91,.91)]
		8:
			return [_anchor(Shape.BRACE,Vector3(-.059,-.142,.022)),
				_anchor(Shape.TUBE,Vector3(0,.104,.009),Vector3.RIGHT,1.0,.88,.88)]
		_:
			return [_anchor(Shape.BRACE,Vector3(-.059,-.128,.030)),
				_anchor(Shape.TUBE,Vector3(.057,.066,.049),Vector3.RIGHT,.97,.92,.92)]

func set_grip(tier: int, kit: int) -> void:
	if _roots.size()!=2:
		return
	tier = clampi(tier,0,9)
	kit = clampi(kit,0,3)
	var key := tier+16*kit
	if key==_pose_key:
		return
	_pose_key = key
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
	var pairs := [[CUP_L,CUP_R],[BAIL_L,BAIL_R],[TUBE_L,TUBE_R],[BAR_L,BAR_R],[BRACE_L,BRACE_R]]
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
			wrist_start = xf*Vector3(.088*side,-.076,.071)
		Shape.BRACE:
			cuff_at = xf*Vector3(.086*side,-.073,.115)
			wrist_start = xf*Vector3(.023*side,-.030,.053)
		_:
			var depth: float = [.0,.006,.011,.026][kind]
			cuff_at = xf*Vector3(.073*side,-.025,.098+depth)
			wrist_start = xf*Vector3(.021*side,.001,.044+depth)
	# Sleeves use the global vessel-local posture, not the roll of a handle.
	# The cuff ends bury slightly inside the smooth wrist, so no detachable gap.
	var elbow := Vector3(side*(.214 if kind!=Shape.CUP else .255),-.192 if cuff_at.y>.015 else -.227,.275)
	if kind==Shape.BRACE:
		elbow = Vector3(side*.207,-.232,.244)
	var d := (elbow-cuff_at).normalized()
	var cuff_front := cuff_at - d*.008
	var cuff_back := cuff_at + d*.028
	_commit_tube(bundle,cuff_front,cuff_back,.031,.039,_trim)
	_commit_tube(bundle,cuff_back-d*.003,elbow,.039,.055,_linen)
	if index==1:
		# Band follows the sculpted wrist axis (not elbow rollout at side grips).
		var wrist_axis := (cuff_at-wrist_start).normalized()
		var band_at := cuff_at-wrist_axis*.027
		var band_radius := .0285*sqrt(xf.basis.y.length())
		_commit_tube(bundle,band_at-wrist_axis*.010,band_at+wrist_axis*.010,band_radius,band_radius+.0007,_strap)
	return bundle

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
