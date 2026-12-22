extends RefCounted
## Props use the same local centres for art and movement footprints.
const SIGN := Vector2(2.64,-.69)
const SIGN_YAW := 2.67
const SERVICE := Vector2(6.65,-.05)
const MIN_SERVICE_RANK := 1
const POST_X := .435
const POST_Z := .345
const POST_HALF := .035
const CART := Vector2(-.105,.025)
const CART_HALF := Vector2(.185,.375)
const STACK := Vector2(.285,.219)
const STACK_HALF := Vector2(.163,.180)
const SHADE_HALF := Vector2(.53,.48)
const SHADE_LOW := 1.94
const SHADE_HIGH := 2.17

static func obstacles(port_rank: int) -> Array:
	var result := []
	for x in [-.42,.42]:
		result.append(_part(SIGN,Vector2(x,-.040),Vector2(.034,.043),1.56,0.0,SIGN_YAW))
		result.append(_part(SIGN,Vector2(x,-.053),Vector2(.0545,.059),.104,0.0,SIGN_YAW))
	result.append(_part(SIGN,Vector2(0,.010),Vector2(.58,.051),1.63,1.14,SIGN_YAW))
	if port_rank < MIN_SERVICE_RANK:
		return result
	for x in [-POST_X,POST_X]:
		for z in [-POST_Z,POST_Z]:
			result.append(_part(SERVICE,Vector2(x,z),Vector2.ONE*POST_HALF,SHADE_HIGH))
	result.append(_part(SERVICE,CART,CART_HALF,.63))
	result.append(_part(SERVICE,STACK,STACK_HALF,.53))
	result.append(_part(SERVICE,Vector2.ZERO,SHADE_HALF,SHADE_HIGH,SHADE_LOW))
	return result

static func _part(origin: Vector2, offset: Vector2, half: Vector2, top: float, bottom := 0.0, yaw := 0.0) -> Dictionary:
	return {"center":origin+offset.rotated(-yaw),"half":half,"yaw":yaw,"top":top,"bottom":bottom}
