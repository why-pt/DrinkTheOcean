extends Node3D
## Shared first-/third-person original artifact, 188 mm across. Dial normal
## +Y, forward mark -Z. No player data, camera, physics or idle processing.
const HeldArt=preload("res://gameplay/held_art_r7.gd")
var art_lod1:=false
var _art_parts:Dictionary={}
var _needle:=Node3D.new()
var _north:=Node3D.new()

func set_bearings(needle_angle:float,north_angle:float)->void:
	_needle.rotation.y=needle_angle;_north.rotation.y=north_angle

func art_socket(id:String,default_value:=Vector3.ZERO)->Vector3:
	return HeldArt.point(_art_parts,id,self,default_value)
func _ready()->void:
	_art_parts=HeldArt.attach(self,"compass",art_lod1)
	if not _art_parts.is_empty():
		_needle.free();_north.free()
		_needle=_art_parts.needle;_north=_art_parts.north
		for node:Node3D in [_needle,_north,_art_parts.lid]:HeldArt.promote(node,self)
		return
	var brass:=_mat("#c39651",.40,.64,.06)
	var pale:=_mat("#ead298",.38,.38,.1)
	var dark:=_mat("#204b53",.69,.2,.08)
	var green:=_mat("#5dafa1",.64,.07,.15)
	var face:=_mat("#f5e3b1",.82,.05,.22)
	var red:=_mat("#c34f43",.65,.18,.17)
	_disc(self,"PatinatedCase",.094,.088,.027,Vector3(0,-.013,0),dark,64)
	# Leather half-case with two rolled edges. Its lower edge sits against
	# the under-palm; the needle, porcelain face and bearing remain unobstructed.
	var hide_leather:=_mat("#764f37",.87,.02,.025)
	_disc(self,"LeatherBoot",.091,.081,.017,Vector3(0,-.023,0),hide_leather,64)
	_ring(self,"LeatherWelt",.089,.0021,Vector3(0,-.015,0),_mat("#a78051",.82,.05,.025))
	_disc(self,"RolledBezel",.093,.093,.012,Vector3(0,.006,0),brass,64)
	_disc(self,"DialPorcelain",.084,.084,.004,Vector3(0,.012,0),face,64)
	_ring(self,"BrightLip",.087,.0023,Vector3(0,.0138,0),pale)
	_ring(self,"InkBorder",.073,.00075,Vector3(0,.0145,0),dark)
	# Scale ticks are one batch: a real calibrated ring, not 60 draw calls.
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D
	var tick:=BoxMesh.new();tick.size=Vector3.ONE;mm.mesh=tick;mm.instance_count=60
	for i in 60:
		var theta:=TAU*float(i)/60.
		var size_tick:=Vector3(.0019,.0007,.0084) if i%5==0 else Vector3(.001,.0007,.0034)
		var rot:=Basis(Vector3.UP,theta)
		mm.set_instance_transform(i,Transform3D(rot*Basis.from_scale(size_tick),rot*Vector3(0,.015,-.078)))
	var ticks:=MultiMeshInstance3D.new();ticks.name=&"MinuteMarks";ticks.multimesh=mm;ticks.material_override=dark
	ticks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(ticks)
	# Fixed fore-line faces where the player's head faces, while the little
	# turquoise north mark and the red route needle can rotate independently.
	_solid(self,"LubberMark",[Vector3(-.005,.016,-.086),Vector3(.005,.016,-.086),Vector3(0,.016,-.078)],dark)
	_north.name=&"NorthRing";add_child(_north)
	_solid(_north,"NorthInset",[Vector3(0,.016,-.073),Vector3(-.005,.016,-.061),Vector3(.005,.016,-.061)],green)
	# An actual printed compass rose lives in the case UNDER the moving
	# needle, turning with north, rather than a HUD arrow. One mesh for all rays.
	var rose:Array=[];var shadow:Array=[]
	for i in 8:
		var turn:=Basis(Vector3.UP,TAU*i/8.)
		var ray:=.046 if i%2==0 else .030
		var point:=turn*Vector3(0,.0148,-ray)
		var left:=turn*Vector3(-.0045,.0148,-.012)
		var right:=turn*Vector3(.0045,.0148,-.012)
		var middle:=turn*Vector3(0,.0148,-.006)
		rose.append_array([left,point,middle]);shadow.append_array([middle,point,right])
	_solid(_north,"RoseSeaInk",rose,_mat("#91a99a",.85,.02,.03))
	_solid(_north,"RoseSandInk",shadow,_mat("#c9ae76",.82,.03,.03))
	# Raised split needle, finely folded flanks catch the island sun.
	_needle.name=&"RouteNeedle";add_child(_needle)
	_wing(_needle,"VermilionPoint",-.061,red)
	_wing(_needle,"BrassTail",.045,brass)
	_disc(self,"Pin",.006,.006,.003,Vector3(0,.023,0),dark,20)
	_disc(self,"JeweledPivot",.0035,.0035,.002,Vector3(0,.025,0),pale,16)
	# Rolled hinge and an open lid with a unique island motif: a sun over two
	# waves, re-using the game's sea-green paint. No franchise artwork.
	for i in 3:
		var barrel:=_disc(self,"Hinge"+str(i),.006,.006,.035,Vector3((i-1)*.040,.007,-.086),brass if i!=1 else dark,18)
		barrel.rotation.z=PI*.5
	var lid:=Node3D.new();lid.name=&"TideLid";add_child(lid);lid.position=Vector3(0,.01,-.086);lid.rotation.x=1.08
	var centre:=Vector3(0,0,-.083)
	_disc(lid,"LidBody",.086,.084,.007,centre,dark,48)
	_disc(lid,"InnerLid",.077,.077,.0018,centre+Vector3.UP*.0046,brass,48)
	_disc(lid,"InnerEnamel",.071,.071,.0012,centre+Vector3.UP*.0064,dark,48)
	_ring(lid,"GoldRim",.081,.0021,centre+Vector3.UP*.0048,pale)
	_disc(lid,"Sun",.017,.017,.0009,centre+Vector3(0,.0078,-.012),pale,30)
	for row in 2:
		var verts:Array=[]
		var prev:=Vector3.ZERO
		for i in 19:
			var u:=float(i)/18.
			var pt:=centre+Vector3(lerpf(-.044,.044,u),.0085,.008+row*.012+sin(u*TAU*1.25)*.0057)
			if i>0:
				var dv:=Vector3(0,0,.0014)
				verts.append_array([prev-dv,prev+dv,pt-dv,pt-dv,prev+dv,pt+dv])
			prev=pt
		_solid(lid,"Wave"+str(row),verts,green)

func _wing(parent:Node3D,n:String,z:float,mat:Material)->void:
	var tip:=Vector3(0,.018,z);var l:=Vector3(-.009,.017,0);var r:=Vector3(.009,.017,0);var spine:=Vector3(0,.023,0)
	_solid(parent,n,[tip,l,spine,tip,spine,r,tip,r,l],mat)
func _solid(parent:Node3D,n:String,verts:Array,mat:Material)->void:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v:Vector3 in verts:st.add_vertex(v)
	st.generate_normals()
	var two:=mat.duplicate() as StandardMaterial3D;two.cull_mode=BaseMaterial3D.CULL_DISABLED
	_mesh(parent,n,st.commit(),Vector3.ZERO,two)
func _rod(parent:Node3D,n:String,a:Vector3,b:Vector3,r:float,mat:Material)->void:
	var p:=_disc(parent,n,r,r,a.distance_to(b),(a+b)*.5,mat,7)
	p.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
func _disc(parent:Node3D,n:String,top:float,bottom:float,h:float,at:Vector3,mat:Material,segments:int)->MeshInstance3D:
	var mesh:=CylinderMesh.new();mesh.top_radius=top;mesh.bottom_radius=bottom;mesh.height=h
	mesh.radial_segments=segments;mesh.rings=1
	return _mesh(parent,n,mesh,at,mat)
func _ring(parent:Node3D,n:String,r:float,width:float,at:Vector3,mat:Material)->void:
	var m:=TorusMesh.new();m.inner_radius=r-width;m.outer_radius=r+width;m.rings=56;m.ring_segments=6
	_mesh(parent,n,m,at,mat)
func _mesh(parent:Node3D,n:String,m:Mesh,at:Vector3,mat:Material)->MeshInstance3D:
	var out:=MeshInstance3D.new()
	out.name=n;out.mesh=m;out.position=at;out.material_override=mat
	out.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(out,true)
	return out
func _mat(c:String,rough:float,metal:float,em:float)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=Color(c);m.roughness=rough;m.metallic=metal
	m.emission_enabled=true;m.emission=Color(c);m.emission_energy_multiplier=em;return m
