extends RefCounted
## Static, original surface treatment for crew-held equipment. Camera meshes are
## built once on equip; no per-frame material/texture work or gameplay state.
const COIR := preload("res://assets/held_prop_finish/coir.png")
const COIR_NORMAL := preload("res://assets/held_prop_finish/coir_normal.png")
const ASH := preload("res://assets/held_prop_finish/oiled_ash.png")
const ZINC := preload("res://assets/held_prop_finish/salt_zinc.png")
const BADGE := preload("res://assets/held_prop_finish/shore_badge.png")
static var _badge_mat: StandardMaterial3D

static func texture(material: StandardMaterial3D, tex: Texture2D) -> StandardMaterial3D:
	material.albedo_color=Color.WHITE
	material.albedo_texture=tex
	material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if tex==COIR:
		material.normal_enabled=true
		material.normal_texture=COIR_NORMAL
		material.normal_scale=.44
	return material

## A closed, lightly barrel-shaped turned grip around the X axis. Metal ferrules
## are part of the same mesh; sleeves have room for four fingers, not a dot.
static func turned_grip(parent: Node3D, at: Vector3, axis: Vector3, half: float, radius: float, finish: Material, trim: Material) -> void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(finish)
	var a:=axis.normalized()
	var b:Vector3=(Vector3.BACK-a*a.dot(Vector3.BACK)).normalized()
	var c:Vector3=b.cross(a).normalized()
	var p:=PackedVector2Array([Vector2(-1,0),Vector2(-1,.68),Vector2(-.92,.86),Vector2(-.71,.90),Vector2(-.53,1.00),Vector2(-.14,1.07),Vector2(.23,1.06),Vector2(.61,.96),Vector2(.88,.85),Vector2(1,.68),Vector2(1,0)])
	for j in range(p.size()-1):
		for h in 16:
			for ij:Vector2i in [Vector2i(j,h),Vector2i(j+1,h),Vector2i(j+1,h+1),Vector2i(j,h),Vector2i(j+1,h+1),Vector2i(j,h+1)]:
				var profile:=p[ij.x];var theta:=TAU*float(ij.y)/16.
				var lateral:=c*cos(theta)+b*sin(theta)
				var dx:float=(p[j+1].x-p[j].x)*half
				var dr:float=(p[j+1].y-p[j].y)*radius
				st.set_normal((lateral*dx-a*dr).normalized())
				st.set_uv(Vector2((profile.x+1.)*.5,float(ij.y)/16.))
				st.add_vertex(a*(half*profile.x)+lateral*(radius*profile.y))
	var mesh:=st.commit()
	for sign_x:float in [-1,1]:
		var cylinder:=CylinderMesh.new()
		cylinder.radial_segments=16;cylinder.rings=0;cylinder.height=.0036
		cylinder.bottom_radius=radius*.90;cylinder.top_radius=radius*.90
		var rings:=MeshInstance3D.new();rings.name="Ferrule";rings.mesh=cylinder;rings.material_override=trim
		rings.position=at+a*(sign_x*half*.91);rings.quaternion=Quaternion(Vector3.UP,a)
		rings.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(rings,true)
	var part:=MeshInstance3D.new();part.name="TurnedHandle";part.mesh=mesh
	part.position=at;part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(part,true)

## Screenprint follows the front face. A positive cylindrical radius wraps to
## the shoulder, rather than a rectangular card floating in front of it.
static func badge(parent: Node3D, at: Vector3, width: float, height: float, radius:=0.0, slope:=0.0) -> void:
	if not _badge_mat:
		_badge_mat=StandardMaterial3D.new();_badge_mat.albedo_texture=BADGE
		_badge_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_badge_mat.alpha_scissor_threshold=.4;_badge_mat.roughness=.70
		_badge_mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_badge_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(_badge_mat)
	for i in 12:
		for d:Vector2 in [Vector2(0,0),Vector2(1,1),Vector2(1,0),Vector2(0,0),Vector2(0,1),Vector2(1,1)]:
			var u:float=(float(i)+d.x)/12.;var x:float=(u-.5)*width;var y:float=(.5-d.y)*height
			var angle:float=x/radius if radius>0.0 else 0.0
			st.set_uv(Vector2(u,d.y));st.set_normal(Vector3(sin(angle),-slope,cos(angle)).normalized())
			st.add_vertex(Vector3(radius*sin(angle) if radius>0.0 else x,y,(cos(angle)-1.0)*radius+slope*y))
	var part:=MeshInstance3D.new();part.name="ShoreEnamel";part.position=at;part.mesh=st.commit()
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(part,true)
