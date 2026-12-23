extends Node3D
## Pure presentation. External director supplies phase and phase progress, no private time/RNG.
const Water=preload("res://events/art/water_event_fx.gd")
const TankDressing=preload("res://gameplay/tank_dressing.gd")

var ship: Node3D
var crew: Array[Node3D] = []
var arms: Array[Node3D] = []
var beam: MeshInstance3D
var packets: Array[MeshInstance3D] = []
var inner_stream:MeshInstance3D
var spray:MultiMeshInstance3D
var tank_ripples:Array[MeshInstance3D]=[]
var lift_crown:MeshInstance3D
var target_world := Vector3.ZERO
var got_target := false
var current_phase := "approach"
var current_t := 0.0
var pose_ready := false

func _ready() -> void:
	ship = $Model.find_child("Saucer", true, false)
	for id in ["CrewLeft", "CrewRight"]:
		crew.append($Model.find_child(id, true, false))
	for id in ["WaveLeft", "WaveRight"]:
		arms.append($Model.find_child(id, true, false))
	# A curved, attenuated water column, surrounded by a thin tractor field.
	# The liquid itself carries much brighter moving highlights than the field.
	beam=Water.tube(self,1,Color("#5ddfcb"),.42,true)
	beam.name = "SiphonCone"
	inner_stream=Water.tube(self,1,Color("#5bc5e4"),.84)
	inner_stream.name="LiftedWaterCore"
	var drop := SphereMesh.new()
	drop.radius = .022
	drop.height = .060
	drop.radial_segments = 10
	drop.rings = 6
	var tracer := StandardMaterial3D.new()
	tracer.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tracer.albedo_color = Color("#c1f3fc")
	drop.material = tracer
	for i in range(5):
		var part := MeshInstance3D.new()
		part.mesh = drop
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
		packets.append(part)
	spray=Water.drops(self,28,Color("#8de9ef"))
	for i in 2:tank_ripples.append(Water.ring(self,Color("#a3eaf4")))
	lift_crown=Water.crown(self,Color("#71d7e8"))
	pose_ready = true
	set_pose(current_phase, current_t)

func set_beam_target(world_point: Vector3) -> void:
	target_world = world_point
	got_target = true
	if pose_ready and current_phase == "drain":
		_update_beam()

func set_pose(phase: String, t01: float) -> void:
	current_phase = phase
	current_t = clampf(t01, 0.0, 1.0)
	if not pose_ready:
		return
	var t := current_t
	var ease_t := smoothstep(0.0, 1.0, t)
	var park := Vector3(0, 2.12, 0)
	var far := Vector3(-5.3, 5.9, 7.4)
	var deployed := 0.0
	visible = phase in ["approach", "land", "drain", "leave"]
	if not visible:
		return
	ship.position = park
	ship.rotation = Vector3.ZERO
	match phase:
		"approach":
			ship.position = far.lerp(park, ease_t) + Vector3(0, sin(t * PI) * .55, 0)
			ship.rotation.z = .24 * sin(t * PI)
			ship.rotation.y = (-.65) * (1.0 - ease_t)
		"land":
			ship.position.y -= .055 * sin(t * PI)
			deployed = smoothstep(.08, .86, t)
		"drain":
			ship.position.y += .035 * sin(t * TAU * 3.0)
			ship.rotation.z = .026 * sin(t * TAU * 2.0)
			deployed = 1.0
		"leave":
			deployed = 1.0 - smoothstep(.015, .35, t)
			var lift := smoothstep(.33, 1.0, t)
			ship.position = park.lerp(far + Vector3(4, 1, 0), lift)
			ship.rotation.z = -.23 * sin(lift*PI)
			ship.rotation.y = lift * 1.1
	for i in range(crew.size()):
		var who := crew[i]
		var side := -1.0 if i == 0 else 1.0
		who.visible = deployed > .02
		if not who.visible:
			continue
		who.position = ship.position + Vector3(side * .10, -.25, -.04)
		who.position = who.position.lerp(Vector3(side * .43, .013, -.16 - .16*i), deployed)
		who.scale = Vector3.ONE * lerpf(.25, 1.0, deployed)
		who.rotation.y = side * -.28
		var sway := sin((t*3.0 + .23*i) * TAU) if phase == "drain" else 0.0
		who.rotation.z = .047 * sway
		arms[i].rotation.z = .42 * deployed + .58 * absf(sway)
		arms[i].rotation.x = -.35 * deployed
	_update_beam()

func _update_beam() -> void:
	var active := current_phase == "drain" and visible and got_target
	beam.visible = active
	inner_stream.visible=active
	spray.visible=active
	lift_crown.visible=active
	for r in tank_ripples:r.visible=active
	for part in packets:
		part.visible = active
	if not active:
		return
	var top := ship.to_global(Vector3(0, -.24, 0))
	var bottom := target_world
	# The interaction anchor lies 32cm east / 30cm south of the actual
	# barrel. Aim visuals at the physical fill cap, not the interaction marker.
	# Allow the rig to aim at arbitrary preview targets in the standalone scene.
	var fill_mouth:=TankDressing.site()+Vector3.UP*1.40
	if bottom.distance_to(fill_mouth)<.85:bottom=fill_mouth
	var d := top - bottom
	if d.length_squared() < .0004:
		beam.hide();inner_stream.hide();spray.hide();lift_crown.hide()
		for r in tank_ripples:r.hide()
		for part in packets: part.hide()
		return
	var axis := d.normalized()
	var ref := Vector3.RIGHT if absf(axis.dot(Vector3.RIGHT)) < .88 else Vector3.FORWARD
	var x := (ref - axis * ref.dot(axis)).normalized()
	var z := x.cross(axis).normalized()
	var middle:Vector3=(top+bottom)*.5
	var effect_time:=current_t*4.0
	var fade:=smoothstep(0.0,.07,current_t)*(1.0-smoothstep(.90,1.0,current_t))
	Water.path(beam,middle,bottom,top,0.0,0.0,1.0,.148,effect_time,.61*fade)
	Water.path(inner_stream,middle,bottom,top,0.0,0.0,1.0,.094,effect_time,.91*fade)
	for i in range(packets.size()):
		var t := fposmod(current_t * 7.0 + float(i)/packets.size(), 1.0)
		var rot := TAU*(t+float(i)/packets.size())
		var p := bottom.lerp(top,t) + (.035+.070*(1.0-t)) * (x*cos(rot)+z*sin(rot))
		var zoom:=maxf(.001,fade*sin(t*PI)*.92)
		packets[i].global_transform=Transform3D(Basis(x*zoom,axis*zoom*1.65,z*zoom),p)
	spray.global_position=middle
	for i in 28:
		# Independent deterministic ribbons of droplets fold into the pump core.
		var u:=fposmod(current_t*(4.0+.45*float(i%3))+float(i)*.618033988,1.0)
		var spin:=TAU*(u*1.68+float(i)*.381966)
		var distance:=lerpf(.27,.055,smoothstep(0.0,.91,u))*(.60+.43*cos(float(i)*2.399963))
		var radial:=x*cos(spin)+z*sin(spin)
		var swirl:Vector3=bottom.lerp(top,u)+radial*distance
		var tangent:Vector3=axis*.75+(-x*sin(spin)+z*cos(spin))*.35
		var size:=.008+.015*float((i*7)%11)/10.0
		Water.set_drop(spray,i,swirl,tangent,size,1.5+float(i%3)*.65,sin(PI*u)*fade)
	for i in tank_ripples.size():
		var wave:=fposmod(effect_time*1.22+float(i)*.50,1.0)
		var r:=tank_ripples[i]
		var radius:=lerpf(.092,.205,wave)
		r.global_position=bottom+Vector3.UP*.016
		r.scale=Vector3(radius,.08,radius)
		Water.alpha(r,fade*(1.-wave)*.82,effect_time)
	lift_crown.global_position=bottom+Vector3.UP*.067
	lift_crown.scale=Vector3(.115,.12+.04*sin(effect_time*9.0),.115)
	Water.alpha(lift_crown,fade*.76,effect_time)
