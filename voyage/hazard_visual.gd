extends Node3D
## Cosmetic only. World root, local +Z forward; no collider or authority.
const Rules := preload("res://voyage/hazards.gd")
const SeaCreatureMaterial := preload("res://voyage/creature_skin.gdshader")
const MarineLOD=preload("res://voyage/marine_visual_lod19.gd")
const KRAKEN_FILE := "Breakwater_Kraken.glb"
const JELLY_FILE := "Lantern_Jelly.glb"
const KRAKEN_ART_PATH := MarineLOD.ART+KRAKEN_FILE
const JELLY_ART_PATH := MarineLOD.ART+JELLY_FILE
const LEGACY_KRAKEN := "res://assets/creatures/Breakwater_Kraken.glb"
var kraken_lod:=MarineLOD.new()
var jelly_lod:=MarineLOD.new()
var _jelly_asset_path:=JELLY_ART_PATH
var _kraken_art:Node3D
var _jelly_art:Node3D
var _jelly_anim:AnimationPlayer
var _kraken_asset_path := KRAKEN_ART_PATH
var _kraken_anim:AnimationPlayer
var _kraken:Node3D
var _jelly:Node3D
var _ring:MeshInstance3D
var _arms:=ShaderMaterial.new()
var _threads:=ShaderMaterial.new()
var _ink:=Color("#5d405f")
var _coral:=Color("#eca17e")
var _aqua:=Color("#7de5d8")
var _state:Dictionary={}
var _y:=0.0
var _elapsed:=0.0
var _beat:=0.0

func _ready() -> void:
	visible=false
	set_process(false)

func _mat(c:Color, glow:=0.0) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=c; m.roughness=0.56; m.emission_enabled=glow>0.0
	m.emission=c; m.emission_energy_multiplier=glow
	return m

func _mesh(parent:Node3D, n:String, m:Mesh, mat:Material, at:Vector3) -> MeshInstance3D:
	var x:=MeshInstance3D.new()
	x.name=n; x.mesh=m; x.material_override=mat; x.position=at
	x.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(x)
	return x

func _oval(parent:Node3D,n:String,c:Color,at:Vector3,dims:Vector3,glow:=0.0) -> MeshInstance3D:
	var sphere:=SphereMesh.new()
	sphere.radius=0.5; sphere.height=1.0; sphere.radial_segments=24; sphere.rings=12
	var obj:=_mesh(parent,n,sphere,_mat(c,glow),at)
	obj.scale=dims
	return obj

func _tube(jelly:bool) -> ArrayMesh:
	# A bent, tapering tube with a differentiated inner face and sucker bands.
	const N:=11
	const R:=22
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in R+1:
		var t:=float(i)/R
		var point:=Vector3(0, -t*1.52,0.12*sin(t*4.8)) if jelly else Vector3(1.16*t+.34*sin(t*5.7),2.40*t+.26*sin(t*5.8),.16*sin(t*4.0))
		var tangent:=Vector3(0,-1.52,.576*cos(t*4.8)).normalized() if jelly else Vector3(1.16+1.938*cos(t*5.7),2.4+1.508*cos(t*5.8),.64*cos(t*4.)).normalized()
		var lateral:=Vector3.FORWARD.cross(tangent).normalized()
		var side:=tangent.cross(lateral).normalized()
		var radius:=lerpf(.067,.017,t) if jelly else lerpf(.34,.026,pow(t,.83))
		for j in N:
			var a:=TAU*float(j)/N
			var norm:=lateral*cos(a)+side*sin(a)
			var color:=Color("#a8eee9").lerp(Color("#beddfb"),t) if jelly else _ink.lerp(Color("#975e7d"),t)
			if not jelly and cos(a)<-.45:
				color= _coral.lightened(.18) if j%2==0 and i%3==0 else _coral.darkened(.17)
			st.set_color(color.srgb_to_linear());st.set_uv(Vector2(float(j)/N,t));st.set_normal(norm);st.add_vertex(point+norm*radius)
	for i in R:
		for j in N:
			var a:=i*N+j
			var b:=i*N+((j+1)%N)
			for k:int in [a,b,a+N,b,b+N,a+N]: st.add_index(k)
	return st.commit()

func _attach_kraken_art()->bool:
	if _replace_kraken(MarineLOD.guarded_scene(_kraken_asset_path)):
		kraken_lod.active=0;kraken_lod.enabled=_kraken_asset_path==KRAKEN_ART_PATH
		return true
	kraken_lod.enabled=false
	return _kraken_asset_path==KRAKEN_ART_PATH and _replace_kraken(MarineLOD.guarded_scene(LEGACY_KRAKEN))

func _replace_kraken(packed:PackedScene)->bool:
	var model:=MarineLOD.from_pack(packed)
	if model==null:return false
	var arm_animation:=model.find_child("AnimationPlayer",true,false) as AnimationPlayer
	var meshes:=model.find_children("*","MeshInstance3D",true,false)
	if not model.transform.is_equal_approx(Transform3D.IDENTITY) or arm_animation==null or not arm_animation.has_animation("Swell") or absf(arm_animation.get_animation("Swell").length-3.)>.01 or meshes.size()!=2 or not model.find_children("*","CollisionObject3D",true,false).is_empty():
		model.free()
		return false
	var rigs:=model.find_children("*","Skeleton3D",true,false)
	if rigs.size()!=1 or (rigs[0] as Skeleton3D).get_bone_count()!=29:
		model.free();return false
	for mesh:MeshInstance3D in meshes:
		if mesh.mesh==null:
			model.free();return false
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.extra_cull_margin=.45
	if is_instance_valid(_kraken_art):_kraken_art.free()
	_kraken.add_child(model);_kraken_art=model
	_kraken_anim=arm_animation
	_kraken_anim.play("Swell");_kraken_anim.pause()
	return true

func _replace_jelly(packed:PackedScene)->bool:
	var model:=MarineLOD.from_pack(packed)
	if model==null:return false
	var clocks:=model.find_children("*","AnimationPlayer",true,false)
	var meshes:=model.find_children("*","MeshInstance3D",true,false)
	if clocks.size()!=1 or meshes.size()!=3:
		model.free();return false
	var clock:=clocks[0] as AnimationPlayer
	if not clock.has_animation("LanternPulse") or absf(clock.get_animation("LanternPulse").length-3.)>.01:
		model.free();return false
	for mesh:MeshInstance3D in meshes:
		if mesh.mesh==null or mesh.get_blend_shape_count()!=1:
			model.free();return false
		mesh.extra_cull_margin=.45
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if is_instance_valid(_jelly_art):_jelly_art.free()
	_jelly.add_child(model);_jelly_art=model;_jelly_anim=clock
	clock.play("LanternPulse");clock.pause()
	return true

func _build() -> void:
	_arms.shader=SeaCreatureMaterial;_threads.shader=SeaCreatureMaterial;_threads.set_shader_parameter("sway",.14)
	_kraken=Node3D.new();_kraken.name="BreakwaterKraken";add_child(_kraken)
	_jelly=Node3D.new();_jelly.name="LanternJelly";add_child(_jelly)
	if not _attach_kraken_art():
		_oval(_kraken,"Mantle",_ink,Vector3(0,.27,0),Vector3(2.6,2.13,2.4))
		for j in [-1,1]:
			var xp:=.62*float(j)
			_oval(_kraken,"Eye%d"%j,_coral,Vector3(xp,.67,.91),Vector3(.34,.31,.23))
			_oval(_kraken,"Pupil%d"%j,Color("#242237"),Vector3(xp,.66,1.02),Vector3(.11,.18,.07))
		var arm:=_tube(false)
		for i in 7:
			var a:=float(i)*TAU/7.
			var part:=_mesh(_kraken,"Tentacle%d"%i,arm,_arms,Vector3(cos(a)*1.48,-.42,sin(a)*1.48))
			part.rotation.y=-a;part.scale=Vector3.ONE*(.79+.18*sin(float(i)*2.1))
	if _replace_jelly(MarineLOD.guarded_scene(_jelly_asset_path)):
		jelly_lod.active=0;jelly_lod.enabled=_jelly_asset_path==JELLY_ART_PATH
	else:
		jelly_lod.enabled=false
		_oval(_jelly,"Bell",Color("#589cae"),Vector3(0,.84,0),Vector3(2.20,1.04,2.20),.15)
		_oval(_jelly,"LanternHeart",_aqua,Vector3(0,.52,0),Vector3(1.87,.55,1.87),.48)
		var thread:=_tube(true)
		for i in 9:
			var a:=float(i)*TAU/9.
			var part:=_mesh(_jelly,"Ribbon%d"%i,thread,_threads,Vector3(cos(a)*.70,.59,sin(a)*.70))
			part.rotation.y=-a
	var rim:=TorusMesh.new()
	rim.inner_radius=2.7;rim.outer_radius=2.81;rim.rings=40;rim.ring_segments=5
	_ring=_mesh(self,"Ripple",rim,_mat(Color("#99d3c8")) ,Vector3.ZERO)

func show_state(wire:Dictionary,water_y:float,heading:Vector2) -> void:
	if not Rules.valid(wire) or int(wire.phase)==Rules.Phase.CALM:
		visible=false;set_process(false);_state.clear();return
	if not _kraken: _build()
	_state=wire.duplicate();_y=water_y;_elapsed=0.0
	global_position=Vector3(wire.origin_x,water_y,wire.origin_z)
	var h:=Vector2(wire.warn_dx,wire.warn_dz)
	if h.length_squared()<.01: h=heading
	if h.is_finite() and h.length_squared()>.01: rotation.y=atan2(-h.x,-h.y)
	visible=true;set_process(true)
	_update()

func _process(dt:float)->void:
	_elapsed+=dt
	var camera:=get_viewport().get_camera_3d()
	if camera!=null:
		var distance:=camera.global_position.distance_to(global_position)
		if _kraken.visible:kraken_lod.update(dt,distance,KRAKEN_FILE,_replace_kraken)
		else:jelly_lod.update(dt,distance,JELLY_FILE,_replace_jelly)
	_update()

func _update()->void:
	var phase:=int(_state.phase)
	var left:=maxf(0.0,float(_state.left)-_elapsed)
	var duration:=Rules.WARNING_SEC if phase==Rules.Phase.WARNING else (Rules.DRAG_SEC if phase==Rules.Phase.DRAG else Rules.RETREAT_SEC)
	var t:=clampf(1.0-left/duration,0.,1.)
	_beat=float(_state.serial)*1.93+(duration-left)
	var elevation:=smoothstep(0.0,.38,t) if phase==Rules.Phase.WARNING else (1.0-smoothstep(0.,1.,t) if phase==Rules.Phase.RETREAT else 1.0)
	var bob:=.06*sin(_beat*3.1)
	_kraken.visible=_state.kind==Rules.Kind.KRAKEN;_jelly.visible=not _kraken.visible
	_kraken.position.y=-2.65*(1.-elevation)+bob
	_jelly.position.y=-1.52*(1.-elevation)+.31+2.*bob
	_jelly.scale=Vector3(1.+bob,1.-bob,1.+bob)
	if _kraken.visible and is_instance_valid(_kraken_anim):
		_kraken_anim.seek(fposmod(_beat,3.),true)
	else:
		_arms.set_shader_parameter("beat",_beat)
	if _jelly.visible and is_instance_valid(_jelly_anim):
		_jelly_anim.seek(fposmod(_beat,3.),true)
	else:
		_threads.set_shader_parameter("beat",_beat)
	_ring.position.y=.025;_ring.scale=Vector3.ONE*(.80+.20*sin(_beat*2.7))
	_ring.visible=phase==Rules.Phase.WARNING

