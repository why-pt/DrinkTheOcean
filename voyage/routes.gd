extends RefCounted
## Pure route + durable ledger. Seat, position and velocity are not inventory.
const HOME := Vector2(-3.48,-9.6)
const BOARD := Vector2(-1.85,-9.35)
const GANGWAY := preload("res://gameplay/open_map.gd").FREIGHT_GANGWAY
const HOME_RADIUS := 2.25
const PORT_RADIUS := 2.65
const EMPTY := 0
const ACCEPTED := 1
const LOADED := 2
const RETURN := 3
const MAX_TICKET := 1_000_000_000
# Bounding the full rank-10 ferry track at both tides, including our bow.
# 3.35 - 2*1.28 - 1.60 - .42 - 1.70 = -2.93 (western extreme)
# -6.05 - 2.15 - 16.0 - 3.93 - 1.70 = -29.83 (southern extreme).
const FERRY_FAIRWAY:=Rect2(-3.04,-30.05,8.35,28.0)
const MOUTH:=Vector2(-3.48,-32.0)
const SPEED := 4.2
const UNIT := 10000
# The receiving piers extend shoreward from the INSIDE of these two separate islands.
const PORTS := [
	{"name":"Остров медного маяка","land":Vector2(-55,-34),"dock":Vector2(-46.6,-34),"r":4.65,"ml":3000,"pay":13},
	{"name":"Чайный архипелаг","land":Vector2(66,-35),"dock":Vector2(56.9,-35),"r":5.3,"ml":6000,"pay":28}
]

static func initial_anchor()->Dictionary:
	return {"at":HOME,"face":Vector2(0,-1),"helm":-1,"mate":-1,"hazard":{}}

static func valid_anchor(a:Variant)->bool:
	if not a is Dictionary or a.size()!=5 or not a.get("at") is Vector2 or not a.get("face") is Vector2:return false
	if not a.at.is_finite() or not Rect2(-70,-45,150,44).has_point(a.at) or not a.face.is_finite() or absf(a.face.length_squared()-1.0)>.015:return false
	if not a.get("helm") is int or not a.get("mate") is int or not a.helm in [-1,0,1] or not a.mate in [-1,0,1] or (a.helm>=0 and a.helm==a.mate):return false
	if not a.get("hazard") is Dictionary:return false
	if not a.hazard.is_empty():
		if not ResourceLoader.exists("res://voyage/hazards.gd"):return false
		return bool(load("res://voyage/hazards.gd").call("valid",a.hazard))
	return true

static func initial() -> Dictionary:
	return {"ticket":0,"phase":EMPTY,"cargo_ml":0}

static func port(s:Dictionary) -> Dictionary:
	# While idle show the next contract; during the remainder of a voyage keep its target.
	var index := int(s.ticket) if int(s.phase)==EMPTY else maxi(0,int(s.ticket)-1)
	return PORTS[index % PORTS.size()]

static func valid(s:Variant) -> bool:
	if not s is Dictionary or s.size()!=3: return false
	for key in ["ticket","phase","cargo_ml"]:
		if not s.get(key) is int: return false
	if s.ticket<0 or s.ticket>MAX_TICKET or s.phase<0 or s.phase>RETURN: return false
	if s.ticket==0 and s.phase!=EMPTY: return false
	return s.cargo_ml==(int(port(s).ml) if int(s.phase)==LOADED else 0)

# Return a transaction proposal; caller persists ledger+tank+wallet in ONE save.
# No RPC supplies an amount, port, price, coordinates or wallet.
static func propose(s:Dictionary, expected:int, phase:int, boat:Vector2, aboard:bool, at_board:bool, tank:int, wallet:int, cap:int) -> Dictionary:
	if not valid(s) or s.ticket!=expected or s.phase!=phase or not boat.is_finite():return {}
	if tank < 0 or wallet < 0 or wallet > cap:return {}
	var p:=port(s)
	var home:=boat.distance_to(HOME)<=HOME_RADIUS
	var n:=s.duplicate()
	match phase:
		EMPTY:
			if not home or not at_board or s.ticket>=MAX_TICKET:return {}
			n.ticket+=1
			n.phase=ACCEPTED
		ACCEPTED:
			if not home or not at_board or tank<int(p.ml):return {}
			n.cargo_ml=int(p.ml)
			tank-=int(p.ml)
			n.phase=LOADED
		LOADED:
			if not aboard or boat.distance_to(p.dock)>PORT_RADIUS or s.cargo_ml!=int(p.ml):return {}
			var payout:=int(p.pay)*UNIT
			if wallet>cap-payout:return {}
			n.cargo_ml=0
			n.phase=RETURN
			wallet+=payout
		RETURN:
			if not home or not (aboard or at_board):return {}
			n.phase=EMPTY
		_:return {}
	return {"state":n,"tank":tank,"wallet":wallet}

# Return unsold cargo to the tank at the real home berth. An overfull tank,
# old command, or interrupted save leaves both the order and hold unchanged.
static func unload(s:Dictionary, expected:int, phase:int, boat:Vector2, at_board:bool, tank:int, capacity:int, wallet:int)->Dictionary:
	if not valid(s) or s.ticket!=expected or s.phase!=phase or phase!=LOADED:return {}
	if not at_board or not boat.is_finite() or boat.distance_to(HOME)>HOME_RADIUS:return {}
	if tank<0 or tank>capacity or int(s.cargo_ml)>capacity-tank:return {}
	var n:=s.duplicate()
	n.cargo_ml=0
	n.phase=ACCEPTED
	return {"state":n,"tank":tank+int(s.cargo_ml),"wallet":wallet}

# Navigation points only; collision/travel and transactions are unchanged.
# Before turning east, clear the southern end of the ferry fairway. On return
# reach the west corridor with a safe lateral margin, not just 1m of the mouth.
# If a helmsman has detoured east of the fairway, first go south.
static func navigation_goal(s:Dictionary,at:Vector2)->Vector2:
	var north_of_mouth:=at.y>MOUTH.y+.9
	if north_of_mouth and at.x>=FERRY_FAIRWAY.end.x+.16:
		return Vector2(at.x,MOUTH.y)
	if int(s.phase)==LOADED:
		return MOUTH if north_of_mouth else port(s).dock
	var west_safe:=at.x<=FERRY_FAIRWAY.position.x-.16
	if west_safe and (north_of_mouth or absf(at.x-MOUTH.x)<=.25):
		return HOME
	return MOUTH

# Near the two narrow piers, check the full authored 1.44 x 3m hull footprint,
# not just beam radius. A boat can reverse out before completing a safe yaw.
# SAT against fixed deck rectangles, with a 1.5cm margin and cheap distant cull.
static func _hull_touches_pier(at:Vector2,face:Vector2,rect:Rect2)->bool:
	if not rect.grow(1.74).has_point(at):return false
	var forward:=face.normalized()
	var right:=Vector2(-forward.y,forward.x)
	var delta:=at+forward*.20-rect.get_center()
	var half:=rect.size*.5
	const FORE:=1.515
	const BEAM:=.735
	if absf(delta.x)>=half.x+absf(forward.x)*FORE+absf(right.x)*BEAM:return false
	if absf(delta.y)>=half.y+absf(forward.y)*FORE+absf(right.y)*BEAM:return false
	if absf(delta.dot(forward))>=FORE+absf(forward.x)*half.x+absf(forward.y)*half.y:return false
	if absf(delta.dot(right))>=BEAM+absf(right.x)*half.x+absf(right.y)*half.y:return false
	return true

static func berth_pose_clear(at:Vector2,face:Vector2)->bool:
	if not at.is_finite() or not face.is_finite() or absf(face.length_squared()-1.0)>.015:return false
	return not _hull_touches_pier(at,face,GANGWAY) and not _hull_touches_pier(at,face,preload("res://gameplay/open_map.gd").PIER)

static func traversable(p:Vector2,level:float) -> bool:
	if not p.is_finite() or not is_finite(level) or not Rect2(-70,-45,150,44).has_point(p):return false
	# All intermediate hull centers, never just the destination, must be wet.
	if FERRY_FAIRWAY.has_point(p):return false
	if p.y > -17.5:
		var map=preload("res://gameplay/open_map.gd")
		if map.ground_y(p)>level-.48:return false
		if GANGWAY.grow(.68).has_point(p) or map.PIER.grow(.75).has_point(p):return false
	for dest:Dictionary in PORTS:
		if p.distance_to(dest.land)<float(dest.r)+2.9:return false
	return true

static func travel(at:Vector2,vel:Vector2,dt:float,level:float) -> Vector2:
	var span:=vel*clampf(dt,0.,.1)
	var steps:=maxi(1,ceili(span.length()/.12))
	var d:=span/float(steps)
	for i in steps:
		if not traversable(at+d,level):break
		at+=d
	return at
