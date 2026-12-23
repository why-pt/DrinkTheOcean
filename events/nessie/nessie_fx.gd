extends Node3D
## Cosmetic projectiles only, independent of ocean accounting and inventory.
## Every position is a pure function of replicated origin / target / age / stop.
const Water=preload("res://events/art/water_event_fx.gd")
var bead: MeshInstance3D
var ribbon: MeshInstance3D
var drops: MultiMeshInstance3D
var circle: MeshInstance3D
var second_circle:MeshInstance3D
var crown:MeshInstance3D

func _ready()->void:
	# Shader-displaced continuous tubes trace the SAME parabolic arc as collision.
	# No game rule, speed, target, ray test, stop or splash lifetime changed.
	bead=Water.tube(self,0,Color("#70dbf2"),.95)
	ribbon=Water.tube(self,0,Color("#90eafb"),.38,true)
	drops=Water.drops(self,32,Color("#9ceafa"))
	circle=Water.ring(self,Color("#a8e7f2"))
	second_circle=Water.ring(self,Color("#75d6e5"))
	crown=Water.crown(self,Color("#8cd9e9"))
	reset()

func reset()->void:
	visible=false

static func arc(origin:Vector3,target:Vector3,u:float)->Vector3:
	var t:=clampf(u,0.0,1.0)
	var h:=clampf(origin.distance_to(target)*0.13,0.75,2.4)
	return origin.lerp(target,t)+Vector3.UP*(4.0*h*t*(1.0-t))

func draw_shot(origin:Vector3,target:Vector3,elapsed:float,flight:float,stop:float=1.0)->void:
	var u:=elapsed/flight
	var arrival:=flight*stop
	var impact:=arc(origin,target,stop)
	visible=u>=0.0 and elapsed<arrival+0.58
	if not visible:return
	var flying:=u<stop
	bead.visible=flying;ribbon.visible=flying
	circle.visible=not flying;second_circle.visible=not flying;crown.visible=not flying
	var h:=clampf(origin.distance_to(target)*0.13,0.75,2.4)
	if flying:
		var head:=arc(origin,target,u)
		var tail_u:=maxf(0.0,u-0.31)
		# Tapered cohesive body and a wider atomized envelope, both curved,
		# plus droplets breaking off the stream into its wake.
		Water.path(bead,head,origin,target,h,tail_u,u,.137,elapsed,.94)
		Water.path(ribbon,head,origin,target,h,maxf(0.0,u-.45),u,.118,elapsed,.36)
		drops.global_position=head
		var direction:Vector3=(target-origin).normalized()
		var side:=Vector3.UP.cross(direction).normalized()
		if side.length_squared()<.1:side=Vector3.RIGHT
		for i in 32:
			var age:=.018+.013*float(i)
			var delayed:=u-age
			var visible_drop:=delayed>0.0
			var dev:=float(i)*2.39996323
			var spread:=.025+.32*age
			var p:=arc(origin,target,maxf(0.0,delayed))+side*sin(dev)*spread+Vector3.UP*cos(dev)*spread
			# Downward gravity only affects the tiny cosmetic mist.
			p.y-=2.0*age*age
			var derivative:=target-origin+Vector3.UP*(4.0*h*(1.-2.*delayed))
			var size:=.008+.017*float((i*7)%11)/10.0
			Water.set_drop(drops,i,p,derivative,size,1.35+float(i%3)*.75,(1.-age*1.35)*float(visible_drop))
	else:
		var v:=clampf((elapsed-arrival)/.58,0.,1.)
		# Impact sheet is oriented against incoming momentum (rather than a
		# floating horizontal puddle at a player's chest). Sheet expands once,
		# dissipates into atomized droplets and falls away under gravity.
		var reverse:Vector3=-(target-origin+Vector3.UP*(4.0*h*(1.-2.*stop))).normalized()
		if reverse.length_squared()<.01:reverse=Vector3.UP
		var ref:=Vector3.UP if absf(reverse.y)<.9 else Vector3.RIGHT
		var tangent_x:=ref.cross(reverse).normalized()
		var tangent_z:=tangent_x.cross(reverse).normalized()
		var radius:=.085+.54*v
		circle.global_transform=Transform3D(Basis(tangent_x*radius,reverse*.035,tangent_z*radius),impact)
		Water.alpha(circle,.48*(1.-v),v)
		var second_radius:=.06+.41*maxf(0.,v-.13)
		second_circle.global_transform=Transform3D(Basis(tangent_x*second_radius,reverse*.026,tangent_z*second_radius),impact+reverse*.027)
		Water.alpha(second_circle,.37*smoothstep(.04,.18,v)*(1.-v),v+.3)
		var crown_radius:=.10+v*.53
		var height:=maxf(.018,.33*sin(PI*clampf(v*1.22,0.,1.)))
		crown.global_transform=Transform3D(Basis(tangent_x*crown_radius,reverse*height,tangent_z*crown_radius),impact+reverse*(height*.49))
		Water.alpha(crown,.72*(1.-smoothstep(.29,.83,v)),v*2.)
		drops.global_position=impact
		for i in 32:
			var angle:=float(i)*2.39996323
			var reach:=.49+.085*float(i%9)
			var dt:=v*.58
			var flight_speed:=.60+float(i%5)*.31
			var radial:=tangent_x*cos(angle)+tangent_z*sin(angle)
			var p:=impact+radial*(v*reach)+reverse*(flight_speed*dt)+Vector3.DOWN*(3.25*dt*dt)
			var velocity:=radial*(reach/.58)+reverse*flight_speed+Vector3.DOWN*(6.5*dt)
			var size:=(.010+.026*float((i*7)%13)/12.)*pow(maxf(.012,1.-v),.58)
			Water.set_drop(drops,i,p,velocity,size,1.50+float(i%3)*.76,1.-smoothstep(.59,1.0,v))
