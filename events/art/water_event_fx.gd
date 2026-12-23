extends RefCounted
## Pooled rendering helpers, no authoritative game state and no sound.
const SHADER = preload("res://events/art/water_event_surface.gdshader")

static func mat(kind:int,color:Color,alpha:float,outer:bool=false)->ShaderMaterial:
	var m:=ShaderMaterial.new()
	m.shader=SHADER
	m.set_shader_parameter("shape",kind)
	m.set_shader_parameter("tint",color)
	m.set_shader_parameter("opacity",alpha)
	m.set_shader_parameter("sheath",outer)
	return m

static func tube(parent:Node3D,kind:int,color:Color,alpha:float,shell:bool=false)->MeshInstance3D:
	var geometry:=CylinderMesh.new()
	geometry.top_radius=1.0;geometry.bottom_radius=1.0
	geometry.height=1.0;geometry.radial_segments=32
	geometry.rings=34
	geometry.cap_top=false;geometry.cap_bottom=false
	var mesh:=MeshInstance3D.new()
	mesh.mesh=geometry
	mesh.material_override=mat(kind,color,alpha,shell)
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.custom_aabb=AABB(Vector3(-16,-10,-16),Vector3(32,22,32))
	parent.add_child(mesh)
	return mesh

static func path(mesh:MeshInstance3D,head:Vector3,a:Vector3,b:Vector3,h:float,lo:float,hi:float,w:float,t:float,alpha:float)->void:
	mesh.global_transform=Transform3D(Basis.IDENTITY,head)
	var material:ShaderMaterial=mesh.material_override
	material.set_shader_parameter("origin_delta",a-head)
	material.set_shader_parameter("target_delta",b-head)
	material.set_shader_parameter("arc_h",h)
	material.set_shader_parameter("arc_range",Vector2(lo,hi))
	material.set_shader_parameter("width",w)
	material.set_shader_parameter("phase_time",t)
	material.set_shader_parameter("opacity",alpha)
	mesh.visible=hi-lo>.001

static func drops(parent:Node3D,count:int,color:Color)->MultiMeshInstance3D:
	var shape:=SphereMesh.new()
	shape.radius=1.0;shape.height=2.0
	shape.radial_segments=10;shape.rings=6
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=shape
	mm.instance_count=count
	mm.custom_aabb=AABB(Vector3(-20,-14,-20),Vector3(40,28,40))
	for i in count:
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.00001),Vector3.ZERO))
		mm.set_instance_color(i,Color(1,1,1,0))
	var out:=MultiMeshInstance3D.new()
	out.multimesh=mm
	out.material_override=mat(4,color,.86)
	out.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(out)
	out.top_level=true
	out.global_transform=Transform3D.IDENTITY
	return out

static func set_drop(pool:MultiMeshInstance3D,i:int,p:Vector3,velocity:Vector3,size:float,stretch:float,alpha:float)->void:
	# All instances share ONE draw call. Use t=0+alpha=0 for inactive droplets.
	var axis:=velocity.normalized() if velocity.length_squared()>.00001 else Vector3.UP
	var ref:=Vector3.RIGHT if absf(axis.dot(Vector3.RIGHT))<.88 else Vector3.FORWARD
	var x:Vector3=(ref-axis*ref.dot(axis)).normalized()
	var z:Vector3=x.cross(axis).normalized()
	var r:=maxf(size,.00001)
	var basis:=Basis(x*r,axis*r*maxf(1.,stretch),z*r)
	pool.multimesh.set_instance_transform(i,Transform3D(basis,p-pool.global_position))
	pool.multimesh.set_instance_color(i,Color(1.,1.,1.,clampf(alpha,0.,1.)))

static func ring(parent:Node3D,color:Color)->MeshInstance3D:
	var m:=MeshInstance3D.new()
	var mesh:=TorusMesh.new()
	mesh.inner_radius=.83;mesh.outer_radius=1.0;mesh.rings=48;mesh.ring_segments=6
	m.mesh=mesh
	m.material_override=mat(3,color,.72)
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

static func crown(parent:Node3D,color:Color)->MeshInstance3D:
	var m:=MeshInstance3D.new()
	var mesh:=CylinderMesh.new()
	mesh.height=1.0;mesh.bottom_radius=.30;mesh.top_radius=.93
	mesh.radial_segments=54;mesh.rings=8;mesh.cap_top=false;mesh.cap_bottom=false
	m.mesh=mesh;m.material_override=mat(2,color,.68)
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

static func alpha(mesh:MeshInstance3D,value:float,t:float)->void:
	var m:ShaderMaterial=mesh.material_override
	m.set_shader_parameter("opacity",clampf(value,0.,1.))
	m.set_shader_parameter("phase_time",t)
