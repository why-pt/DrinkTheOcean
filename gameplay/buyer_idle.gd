extends RefCounted
## A cosmetic offset for the buyer's visual pivot, never the navigation node.
## style is the zero-based index from the numbered Buyer GLB lineup.
## Supply a buyer-local clock; reset its pose to zero when movement takes over.

const GRANDMA := 2
const LIFTER := 3
const HANGOVER := 4

static func pose(style: int, seconds: float) -> Vector3:
	var t := maxf(seconds, 0.0)
	var pitch: float
	var yaw: float
	var roll: float
	match style:
		GRANDMA:
			var beat := TAU * t / 5.2
			pitch = 0.58 * sin(beat * 2.0)
			yaw = 0.68 * sin(beat)
			roll = 0.75 * sin(beat) * sin(beat)
		LIFTER:
			var beat := TAU * t / 4.4
			pitch = 0.28 * sin(beat * 2.0)
			yaw = -0.55 * sin(beat)
			roll = 0.78 * sin(beat)
		HANGOVER:
			var beat := TAU * t / 7.1
			var droop := pow(0.5 - 0.5 * cos(beat), 2.0)
			pitch = 1.65 * droop
			yaw = -0.42 * sin(beat * 2.0) * droop
			roll = 1.05 * sin(beat) * droop
		_:
			return Vector3.ZERO
	var arrive := smoothstep(0.0, 0.8, t)
	return Vector3(deg_to_rad(pitch), deg_to_rad(yaw), deg_to_rad(roll)) * arrive

static func lift(style: int, seconds: float) -> float:
	var offset := pose(style, seconds)
	# A few millimetres of sole clearance, not a hop.
	return 0.15 * absf(offset.z) + 0.10 * absf(offset.x)

## Call on TradeTourist.make()'s stable wrapper; passing 0 resets the rest pose.
static func animate_parts(model: Node3D, style: int, seconds: float) -> void:
	if style not in [GRANDMA, LIFTER, HANGOVER] or not is_instance_valid(model):
		return
	var key := &"_buyer_idle_parts"
	if not model.has_meta(key):
		var original := model.get_node_or_null("OriginalBuyer")
		if original == null:
			return
		var head := original.find_child("Head", true, false) as Node3D
		# Arm1 carries the prop in all three GLBs; only use the empty arm.
		var free_arm := original.find_child("Arm-1", true, false) as Node3D
		if free_arm == null:
			free_arm = original.find_child("Arm_1", true, false) as Node3D
		var cached := {}
		if head != null:
			cached["head"] = [head, head.quaternion]
		if free_arm != null:
			cached["arm"] = [free_arm, free_arm.quaternion]
		model.set_meta(key, cached)
	var parts: Dictionary = model.get_meta(key)
	var t := maxf(seconds, 0.0)
	var arrive := smoothstep(0.0, 0.8, t)
	match style:
		GRANDMA:
			var beat := TAU * t / 5.2
			_part(parts, "head", Vector3(deg_to_rad(2.2 * (1.0 - cos(beat))), 0.0, deg_to_rad(1.0 * sin(beat))) * arrive)
		LIFTER:
			var beat := TAU * t / 4.4
			var flex := pow(0.5 - 0.5 * cos(beat), 2.0)
			_part(parts, "arm", Vector3(deg_to_rad(-4.2 * flex), 0.0, deg_to_rad(1.4 * flex)) * arrive)
		HANGOVER:
			var beat := TAU * t / 7.1
			var droop := pow(0.5 - 0.5 * cos(beat), 2.0)
			_part(parts, "head", Vector3(deg_to_rad(4.0 * droop), 0.0, deg_to_rad(3.0 * sin(beat) * droop)) * arrive)

static func _part(parts: Dictionary, key: String, delta: Vector3) -> void:
	if not parts.has(key):
		return
	var stored: Array = parts[key]
	if not is_instance_valid(stored[0]):
		return
	var pivot: Node3D = stored[0]
	var rest: Quaternion = stored[1]
	pivot.quaternion = (rest * Quaternion.from_euler(delta)).normalized()
