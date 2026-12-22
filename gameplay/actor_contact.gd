extends RefCounted
## Disc vs island props in the XZ plane, entirely deterministic on the host.
## Box half extents are in local X/Z; yaw matches Node3D.rotation.y.
## Bottom/top are offsets above the nearby ground. Tops are walkable only from above.
const RADIUS := 0.18
const BODY_HEIGHT := 1.68
const SKIN := 0.00015
const NO_HIT := Vector3(2.0, 0, 0)

static func _distance(p: Vector2, o: Dictionary) -> float:
	var rel: Vector2 = p - Vector2(o.center)
	if o.has("radius"):
		return rel.length() - float(o.radius) - RADIUS
	var h := Vector2(o.half)
	var q := rel.rotated(float(o.get("yaw", 0.0))).abs() - h
	return q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - RADIUS

static func _circle_cast(p: Vector2, move: Vector2, radius: float) -> Vector3:
	var a := move.length_squared()
	var b := p.dot(move)
	if a < 1e-14 or b >= 0.0:
		return NO_HIT
	var disc := b*b - a*(p.length_squared()-radius*radius)
	if disc <= 0.0:
		return NO_HIT
	var t := (-b - sqrt(disc))/a
	if t < -0.00005 or t > 1.0:
		return NO_HIT
	var n := (p+move*t).normalized()
	return Vector3(maxf(0.0,t), n.x, n.y)

static func _cast(at: Vector2, move: Vector2, o: Dictionary) -> Vector3:
	var c := Vector2(o.center)
	var r := float(o.get("radius", 0.0))
	var h := Vector2(o.get("half", Vector2.ZERO))
	var broad := maxf(r,h.length()) + RADIUS + move.length() + SKIN
	if (at-c).length_squared() > broad*broad:
		return NO_HIT
	var yaw := float(o.get("yaw", 0.0))
	var p := (at-c).rotated(yaw)
	var v := move.rotated(yaw)
	var round_shape := o.has("radius")
	var n := Vector2.ZERO
	var best := NO_HIT
	if _distance(at,o) < -SKIN * 0.25:
		# A house may be upgraded around an occupant. Accept non-deepening motion
		# (including flat sides), never teleport the player to a different area.
		var old := _distance(at,o)
		if _distance(at+move,o) >= old-0.000001 and _distance(at+move*0.5,o) >= old-0.000001:
			return NO_HIT
		if round_shape:
			n = p.normalized()
		else:
			n = (p - p.clamp(-h,h)).normalized()
			if n.is_zero_approx():
				n = Vector2(signf(p.x),0) if absf(p.x)-h.x >= absf(p.y)-h.y else Vector2(0,signf(p.y))
		if n.is_zero_approx():
			n = -v.normalized()
		best = Vector3(0,n.x,n.y)
	elif round_shape:
		best = _circle_cast(p,v,r+RADIUS)
	else:
		# A rectangle grown by a disc is four faces plus four rounded corners.
		for axis in 2:
			if absf(v[axis]) <= 0.0000001:
				continue
			var side := -signf(v[axis])
			var t := (side*(h[axis]+RADIUS)-p[axis])/v[axis]
			if t >= -0.00005 and t <= 1.0 and t < best.x and absf(p[1-axis]+t*v[1-axis]) <= h[1-axis]+SKIN:
				n = Vector2.ZERO
				n[axis] = side
				best = Vector3(maxf(t,0.0),n.x,n.y)
		for sx in [-1,1]:
			for sz in [-1,1]:
				var sign_pair := Vector2(sx,sz)
				var corner := h*sign_pair
				var hit := _circle_cast(p-corner,v,RADIUS)
				if hit.x >= best.x:
					continue
				var quarter := (p+v*hit.x-corner)*sign_pair
				if quarter.x >= -SKIN and quarter.y >= -SKIN:
					best = hit
	if best.x > 1.0:
		return NO_HIT
	n = Vector2(best.y,best.z).rotated(-yaw)
	return Vector3(best.x,n.x,n.y)

static func solve(at: Vector2, target: Vector2, obstacles: Array, foot_offset: float = 0.0) -> Vector2:
	var here := at
	var delta := target - at
	for slide_index in 3:
		if delta.length_squared() < 1e-13:
			break
		var first := NO_HIT
		for o: Dictionary in obstacles:
			if foot_offset >= float(o.get("top",INF))-SKIN or foot_offset+BODY_HEIGHT <= float(o.get("bottom",0.0))+SKIN:
				continue
			var hit := _cast(here,delta,o)
			if hit.x < first.x:
				first = hit
		if first.x > 1.0:
			return here+delta
		var t := maxf(0,first.x - SKIN/maxf(delta.length(),SKIN))
		here += delta*t
		var left := delta*(1.0-first.x)
		var normal := Vector2(first.y,first.z)
		delta = left - minf(left.dot(normal),0.0)*normal
	return here

static func support(at: Vector2, obstacles: Array, feet_offset: float) -> float:
	var floor_offset := 0.0
	for o: Dictionary in obstacles:
		var top := float(o.get("top",INF))
		if top > floor_offset and top <= feet_offset+0.006 and _distance(at,o) < -SKIN:
			floor_offset = top
	return floor_offset

static func ceiling(at: Vector2, obstacles: Array, feet_offset: float) -> float:
	var limit := INF
	for o: Dictionary in obstacles:
		var bottom := float(o.get("bottom",0.0))
		if bottom > 0.0 and bottom >= feet_offset+BODY_HEIGHT-0.006 and _distance(at,o) < -SKIN:
			limit = minf(limit,bottom-BODY_HEIGHT)
	return limit
