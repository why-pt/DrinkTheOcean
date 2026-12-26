extends RefCounted
## Pure voyage state. Run advance/defend on the host ONLY; passengers receive
## snapshots. No payments, inventory writes or actor damage occur in this module.
enum Phase { CALM, WARNING, DRAG, RETREAT }
enum Kind { KRAKEN, LANTERN_JELLY }
const WARNING_SEC := 5.0
const DRAG_SEC := 3.0
const RETREAT_SEC := 1.8
const FIRST_SEC := 4.0
const GAP_SEC := 26.0
const MAX_SERIAL := 2000000000

static func initial() -> Dictionary:
	return {"v":1,"phase":Phase.CALM,"kind":Kind.KRAKEN,"left":FIRST_SEC,"serial":0,"origin_x":0.0,"origin_z":0.0,"last_x":0.0,"last_z":0.0,"hx":0.0,"hz":-1.0,"track":false,"dodged":false,"warn_dx":0.0,"warn_dz":-1.0}

static func valid(s: Variant) -> bool:
	if not s is Dictionary or s.get("v") != 1: return false
	for k: String in ["phase","kind","serial"]:
		if not s.get(k) is int: return false
	if int(s.phase) < 0 or int(s.phase) > Phase.RETREAT or not int(s.kind) in [Kind.KRAKEN,Kind.LANTERN_JELLY] or int(s.serial) < 0 or int(s.serial) > MAX_SERIAL: return false
	for k: String in ["left","origin_x","origin_z","last_x","last_z","hx","hz","warn_dx","warn_dz"]:
		if not (s.get(k) is int or s.get(k) is float) or not is_finite(float(s[k])) or absf(float(s[k]))>1000000.0: return false
	return float(s.left) >= 0.0 and float(s.left) <= GAP_SEC and s.get("track") is bool and s.get("dodged") is bool

static func snapshot(s: Dictionary) -> Dictionary:
	return s.duplicate() if valid(s) else initial()

static func _reset_run(s: Dictionary) -> void:
	var serial := int(s.serial)
	s.assign(initial())
	s.serial = serial

static func advance(s: Dictionary, dt:float, boat_xz:Vector2, sailing:bool) -> void:
	if not valid(s): s.assign(initial())
	if not sailing:
		if bool(s.track): _reset_run(s)
		return
	if not is_finite(dt) or dt <= 0.0 or not boat_xz.is_finite(): return
	var last := Vector2(s.last_x,s.last_z)
	if s.track and last.distance_squared_to(boat_xz) > 0.000001:
		var h := last.direction_to(boat_xz)
		s.hx=h.x; s.hz=h.y
	s.track=true; s.last_x=boat_xz.x; s.last_z=boat_xz.y
	# Don't skip a warning during a hitch: bound progression to live play time.
	var remaining := minf(dt,0.5)
	while remaining > 0.0:
		var step := minf(remaining,float(s.left))
		s.left=maxf(0.0,float(s.left)-step)
		remaining-=step
		if s.left > 0.0: return
		match int(s.phase):
			Phase.CALM:
				s.serial=(int(s.serial)%MAX_SERIAL)+1
				s.kind=Kind.KRAKEN if (int(s.serial)%2)==1 else Kind.LANTERN_JELLY
				s.phase=Phase.WARNING; s.left=WARNING_SEC; s.dodged=false
				var heading:=Vector2(s.hx,s.hz).normalized()
				var side:=Vector2(-heading.y,heading.x)
				s.warn_dx=heading.x;s.warn_dz=heading.y
				var origin:=boat_xz+heading*15.0+side*(4.5 if s.kind==Kind.KRAKEN else -4.5)
				s.origin_x=origin.x; s.origin_z=origin.y
			Phase.WARNING:
				var side:=Vector2(-float(s.warn_dz),float(s.warn_dx))
				var offset:=4.5 if s.kind==Kind.KRAKEN else -4.5
				var lateral:float=(boat_xz-Vector2(s.origin_x,s.origin_z)).dot(side)+offset
				if absf(lateral)>=6.5:
					s.phase=Phase.RETREAT;s.left=RETREAT_SEC;s.dodged=true
				else:
					s.phase=Phase.DRAG;s.left=DRAG_SEC
			Phase.DRAG:
				s.phase=Phase.RETREAT; s.left=RETREAT_SEC
			Phase.RETREAT:
				s.phase=Phase.CALM; s.left=GAP_SEC

static func defend(s:Dictionary, action:StringName) -> void:
	if not valid(s) or not int(s.phase) in [Phase.WARNING,Phase.DRAG]: return
	if (s.kind==Kind.KRAKEN and action!=&"bell") or (s.kind==Kind.LANTERN_JELLY and action!=&"lamp"): return
	s.phase=Phase.RETREAT; s.left=RETREAT_SEC; s.dodged=true

static func speed_scale(s:Dictionary) -> float:
	if s.get("phase")==Phase.DRAG: return 0.65 if s.get("kind")==Kind.KRAKEN else 0.76
	return 1.0

static func hint(s:Dictionary) -> String:
	match int(s.get("phase",Phase.CALM)):
		Phase.WARNING, Phase.DRAG:
			return "Кракен у борта! Отпугните его судовым колоколом." if s.kind==Kind.KRAKEN else "Светомедуза у борта! Дайте сигнал фонарём."
		Phase.RETREAT:
			return "Путь свободен. Груз цел." if s.dodged else "Течение отпустило лодку. Груз цел."
	return ""

