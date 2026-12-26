extends RefCounted
## Pure visual geometry, shared by shell, first-person and partner pose.
## Coordinates are relative to the original TankDressing.site().
const AXIS:=Vector3(.917,0.,.398)
const SIDE:=Vector3(.398,0.,-.917)
const ANGLE:=.4095
const CUT_HALF:=deg_to_rad(32.)
const TRAY_HALF:=deg_to_rad(25.)
const INNER:=.265
const OUTER:=.480
const LIP_Y:=1.135
const CUT_BOTTOM:=.985
const CUT_TOP:=1.2845
const POUR_DURATION:=1.40

static func mouth(site:Vector3)->Vector3:
	return site+AXIS*.40+Vector3.UP*LIP_Y

static func opening(p:Vector3,margin:=.008)->bool:
	var flat:=Vector2(p.x,p.z)
	var along:=p.dot(AXIS)
	var across:=p.dot(SIDE)
	return flat.length()>INNER+margin and flat.length()<OUTER-margin and along>0. and absf(across)<along*tan(TRAY_HALF)-margin

# Conservative volume of the removed shell above the tray. The pitch changes
# only visual placement, never the cylinder used by player collision.
static func can_enter(p:Vector3,margin:=.012)->bool:
	var along:=p.dot(AXIS)
	var across:=absf(p.dot(SIDE))
	var radius:=Vector2(p.x,p.z).length()
	if along < INNER-.024+margin or across>=along*tan(CUT_HALF)-margin or p.y<=CUT_BOTTOM+margin:return false
	if p.y>LIP_Y+margin:return true
	var edge:=along*tan(TRAY_HALF)
	if across>edge+margin:return true # clearance beside the sheet-metal side wall
	var floor:=lerpf(.994,1.055,clampf((radius-INNER)/(OUTER-INNER),0.,1.))
	if p.y<floor+margin or across>=edge-margin:return false
	return radius<OUTER-.007-margin or radius>OUTER+.005+margin

static func shell_radius(y:float)->float:
	if y<.15 or y>1.45:return 0.
	for ring in [.20,.45,1.07,1.20]:
		if absf(y-ring)<.024:return .501
	if y<=1.205:return .465
	if y<=1.2845:return lerpf(.467,.375,clampf((y-1.1995)/.085,0.,1.))
	return .167

static func outside_shell(p:Vector3,margin:=.008)->bool:
	if p.y>1.45 or p.y<-.01:return true
	if p.y>CUT_BOTTOM and p.y<LIP_Y and can_enter(p,margin):return true
	var radius:=shell_radius(p.y)
	# In the notch, its own recessed rolled lip is the outermost material.
	if p.y>CUT_BOTTOM and p.y<=LIP_Y and p.dot(AXIS)>INNER and absf(p.dot(SIDE))<p.dot(AXIS)*tan(CUT_HALF):
		radius=maxf(radius,OUTER+.005)
	return Vector2(p.x,p.z).length()>=radius+margin or can_enter(p,margin)

static func point(r:float,y:float,a:float)->Vector3:
	return Vector3(cos(a)*r,y,sin(a)*r)

static func floor_height(local:Vector3)->float:
	var radius:=Vector2(local.x,local.z).length()
	return lerpf(.994,1.055,clampf((radius-INNER)/(OUTER-.007-INNER),0.,1.))

static func _tri_norm(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,na:Vector3,nb:Vector3,nc:Vector3)->void:
	for row in [[a,na],[b,nb],[c,nc]]:
		var v:Vector3=row[0]
		st.set_normal(row[1]);st.set_uv(Vector2(v.x+v.z,v.y));st.add_vertex(v)

static func _tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3)->void:
	var normal:Vector3=(c-a).cross(b-a).normalized()
	if normal.length_squared()<.5:return
	for p in [a,b,c]:
		st.set_normal(normal)
		st.set_uv(Vector2(p.x+p.z,p.y))
		st.add_vertex(p)

static func _quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3)->void:
	_tri(st,a,b,c);_tri(st,a,c,d)

static func _add(parent:Node3D,origin:Vector3,st:SurfaceTool,material:Material,label:String)->MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.name=label
	node.mesh=st.commit()
	node.material_override=material
	node.position=origin
	parent.add_child(node)
	return node

# Arc shell with horizontal annular faces and radial endplates; there is no
# original solid disk spanning the new opening. Lower full wall stays intact.
static func shell(parent:Node3D,site:Vector3,bottom:float,top:float,r0:float,r1:float,inner:float,mat:Material,label:String,cut:=true,pivot:=0.)->void:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var from:=ANGLE+CUT_HALF if cut else 0.
	var to:=ANGLE+TAU-CUT_HALF if cut else TAU
	bottom-=pivot;top-=pivot
	var segments:=48
	for i in segments:
		var a:=lerpf(from,to,float(i)/segments)
		var b:=lerpf(from,to,float(i+1)/segments)
		var p0:=point(r0,bottom,a);var p1:=point(r0,bottom,b)
		var p2:=point(r1,top,b);var p3:=point(r1,top,a)
		var q0:=point(inner,bottom,a);var q1:=point(inner,bottom,b)
		var q2:=point(inner,top,b);var q3:=point(inner,top,a)
		# Keep the painted cylinder smooth even though the cutaway is
		# authored as a complete set of individually closed arc segments.
		var slope:float=(r0-r1)/maxf(.001,top-bottom)
		var na:=Vector3(cos(a),slope,sin(a)).normalized()
		var nb:=Vector3(cos(b),slope,sin(b)).normalized()
		_tri_norm(st,p0,p1,p2,na,nb,nb);_tri_norm(st,p0,p2,p3,na,nb,na)
		_quad(st,p3,p2,q2,q3)
		_quad(st,q0,q3,q2,q1)
		_quad(st,q0,q1,p1,p0)
		if cut and i==0:_quad(st,q0,p0,p3,q3)
		if cut and i==segments-1:_quad(st,p1,q1,q2,p2)
	_add(parent,site+Vector3.UP*pivot,st,mat,label)

static func trough(parent:Node3D,steel:Material,dark:Material)->void:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Seamlessly slope to the recessed throat, away from the player.
	for i in 20:
		var a:=ANGLE-TRAY_HALF+2.*TRAY_HALF*i/20.
		var b:=ANGLE-TRAY_HALF+2.*TRAY_HALF*(i+1)/20.
		# The central inner four sectors leave a real open drainage slot,
		# with the dark catch chamber lower than the surrounding slope.
		var start:=.325 if i>=8 and i<12 else INNER
		var h:=floor_height(Vector3(start,0.,0.))
		var p0:=point(start,h,a);var p1:=point(start,h,b)
		var p2:=point(OUTER-.007,1.055,b);var p3:=point(OUTER-.007,1.055,a)
		_quad(st,p0,p3,p2,p1)
		# Rounded rectangular rolled edge: inner and outer face at the
		# previous ring, not outside the original radius .50.
		var edge0:=point(OUTER-.006,LIP_Y,a);var edge1:=point(OUTER-.006,LIP_Y,b)
		var edge2:=point(OUTER+.005,LIP_Y-.010,b);var edge3:=point(OUTER+.005,LIP_Y-.010,a)
		_quad(st,p3,edge0,edge1,p2)
		_quad(st,edge0,edge3,edge2,edge1)
		_quad(st,edge3,point(OUTER+.005,1.048,a),point(OUTER+.005,1.048,b),edge2)
		if i==0:
			_quad(st,p0,p3,edge0,point(INNER,LIP_Y,a))
		if i==19:
			_quad(st,p2,p1,point(INNER,LIP_Y,b),edge1)
	var sheet:=steel.duplicate() as StandardMaterial3D
	sheet.cull_mode=BaseMaterial3D.CULL_DISABLED
	_add(parent,Vector3.ZERO,st,sheet,"RecessedFillTrough")
	var drain:=SurfaceTool.new();drain.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 16:
		var a:=ANGLE-TRAY_HALF+2.*TRAY_HALF*i/16.
		var b:=ANGLE-TRAY_HALF+2.*TRAY_HALF*(i+1)/16.
		_quad(drain,point(INNER-.023,.976,a),point(.327,.982,a),point(.327,.982,b),point(INNER-.023,.976,b))
	_add(parent,Vector3.ZERO,drain,dark,"SlopedDrainThroat")
