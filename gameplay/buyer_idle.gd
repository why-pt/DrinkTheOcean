extends RefCounted
## Small style-specific offsets for the original GLB pivots. Never moves the root,
## the feet, the prop attachment or any authority/queue state.
const GRANDMA := 2
const LIFTER := 3
const HANGOVER := 4
const PERIODS := [5.4,6.6,5.2,4.4,7.1,4.9,6.1,4.6,3.8,7.6]

static func pose(style: int, seconds: float) -> Vector3:
	var t := maxf(seconds,0.0)
	var beat := TAU*t/float(PERIODS[posmod(style,PERIODS.size())])
	var turn := sin(beat)
	var pulse := .5 - .5*cos(beat)
	var degrees := Vector3.ZERO
	match style:
		0: degrees = Vector3(.35*sin(beat*2.0),1.25*turn,.35*turn)
		1: degrees = Vector3(.48*pulse,-.70*turn,.45*cos(beat+.35))
		GRANDMA: degrees = Vector3(.58*sin(beat*2.0),.68*turn,.75*turn*turn)
		LIFTER: degrees = Vector3(.28*sin(beat*2.0),-.55*turn,.78*turn)
		HANGOVER: degrees = Vector3(1.65*pulse*pulse,-.42*sin(beat*2.0)*pulse,1.05*turn*pulse)
		5: degrees = Vector3(.42*sin(beat*2.0),.98*turn,.63*turn)
		6: degrees = Vector3(.91*pulse,-.86*turn,.35*sin(beat*2.0))
		7: degrees = Vector3(.44*sin(beat*2.0),1.18*turn,-.40*turn)
		8: degrees = Vector3(.66*sin(beat*2.0),1.25*turn,.74*cos(beat+.30))
		9: degrees = Vector3(.83*pulse,-.76*turn,.68*sin(beat*.75))
	return degrees * (PI/180.0) * smoothstep(0.0,.72,t)

static func head_pose(style: int, seconds: float) -> Vector3:
	var t := maxf(seconds,0.0)
	var beat := TAU*t/float(PERIODS[posmod(style,PERIODS.size())])
	var pulse := .5-.5*cos(beat)
	var degrees := Vector3.ZERO
	match style:
		0: degrees = Vector3(1.3*sin(beat*2.0),6.6*sin(beat),1.2*sin(beat+.5)) # Survey the quay.
		1: degrees = Vector3(2.6*pulse,-5.7*sin(beat),1.8*sin(beat*.75)) # Watch the water.
		GRANDMA: degrees = Vector3(3.9*pulse,2.1*sin(beat),1.1*sin(beat))
		LIFTER: degrees = Vector3(1.4*sin(beat*2.0),4.3*sin(beat),-.9*sin(beat))
		HANGOVER: degrees = Vector3(4.6*pulse*pulse,-2.5*sin(beat),3.0*sin(beat)*pulse)
		5: degrees = Vector3(-2.0*pulse,-6.9*sin(beat),1.1*sin(beat)) # Check behind.
		6: degrees = Vector3(4.6*pulse,4.1*sin(beat),1.5*sin(beat*.75)) # Glance toward the flask.
		7: degrees = Vector3(.7*sin(beat*2.0),8.0*sin(beat),-1.0*sin(beat)) # Lifeguard scan.
		8: degrees = Vector3(2.5*sin(beat*1.5),6.0*sin(beat),3.1*sin(beat*.75))
		9: degrees = Vector3(3.9*pulse,-5.0*sin(beat),2.5*sin(beat*.75))
	return degrees * (PI/180.0) * smoothstep(0.0,.72,t)

static func free_arm_pose(style: int, seconds: float) -> Vector3:
	var t := maxf(seconds,0.0)
	if style == LIFTER:
		var flex := pow(.5-.5*cos(TAU*t/4.4),2.0)
		return Vector3(deg_to_rad(-4.2*flex),0.0,deg_to_rad(1.4*flex))*smoothstep(0.0,.72,t)
	if style == 8:
		var flick := pow(.5-.5*cos(TAU*t/4.1),2.0)
		return Vector3(deg_to_rad(-2.9*flick),0.0,deg_to_rad(-1.3*flick))*smoothstep(0.0,.72,t)
	return Vector3.ZERO

static func lift(style: int, seconds: float) -> float:
	var offset := pose(style,seconds)
	return .15*absf(offset.z)+.10*absf(offset.x)

## Compatibility helper for an optional single-frame idle-only preview.
static func animate_parts(model: Node3D, style: int, seconds: float) -> void:
	if not is_instance_valid(model):
		return
	var key := &"_buyer_idle_parts"
	if not model.has_meta(key):
		var original := model.get_node_or_null("OriginalBuyer")
		if original == null:
			return
		var head := original.find_child("Head",true,false) as Node3D
		var arm := original.find_child("Arm-1",true,false) as Node3D
		if arm == null:
			arm = original.find_child("Arm_1",true,false) as Node3D
		var cached := {}
		if head != null:
			cached["head"] = [head,head.quaternion]
		if arm != null:
			cached["arm"] = [arm,arm.quaternion]
		model.set_meta(key,cached)
	var parts: Dictionary = model.get_meta(key)
	_part(parts,"head",head_pose(style,seconds))
	_part(parts,"arm",free_arm_pose(style,seconds))

static func _part(parts: Dictionary, key: String, delta: Vector3) -> void:
	if not parts.has(key):
		return
	var stored: Array = parts[key]
	if is_instance_valid(stored[0]):
		var pivot: Node3D = stored[0]
		var rest: Quaternion = stored[1]
		pivot.quaternion = (rest*Quaternion.from_euler(delta)).normalized()
