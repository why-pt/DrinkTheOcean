extends Node3D
## Presentation only. A side-mounted, two-axis pressure lance is tethered to the tank.
## Meshes are allocated once, with no collision or glass overlap over the price sign.
const Rules = preload("res://gameplay/washer/washer_state.gd")
const Base = preload("res://gameplay/trade_base_layout.gd")
const Land = preload("res://gameplay/open_map.gd")
const TankDressing = preload("res://gameplay/tank_dressing.gd")
const ImportedMount = preload("res://assets/models/washer/Island_Washer.glb")
const SFX = preload("res://gameplay/audio/assets/actions/pipe_flush_01.ogg")
const PADS := [Vector3(-0.49,0.817,0.485), Vector3(-0.22,0.817,0.507), Vector3(0.08,0.817,0.479)]
var _spots: Array[Node3D] = []
var _jet := MeshInstance3D.new()
## Art toggle is only for a separately tested model comparison; enabled by
## this optional overlay. It cannot change an input, collision, economy or save.
@export var use_imported_mount := true
var _lance: Node3D
var _mount: Node3D
var _drip := MeshInstance3D.new()
var _tag := Label3D.new()
var _sound := AudioStreamPlayer3D.new()
var _nozzle: Vector3
var _hinge: Vector3
var _hose_socket: Vector3
var _hose_endpoint: Vector3
var _frame: Vector3
var _drop_from: Vector3
var _last_owner := -1
var _last_serial := -1
var _sea := _finish("#428d85")
var _linen := _finish("#e3d2a3")
var _brass := _finish("#bf9058", 0.53)
var _rubber := _finish("#293e43")

func _ready() -> void:
	hide()
	var arm := Rules.STATION
	_frame = Vector3(Base.CHECKOUT_FRAME.x, Land.ground_y(Base.CHECKOUT_FRAME), Base.CHECKOUT_FRAME.y)
	var floor_at := Vector3(arm.x, Land.ground_y(arm), arm.y)
	_hinge = floor_at + Vector3(0,0.85,0)
	_build_mount(floor_at)
	# Drained catch lip is bolted onto the service side, clear of the till drawer.
	_box(_frame+Vector3(-.2,.793,.49),Vector3(.88,.044,.23),_sea)
	_box(_frame+Vector3(-.2,.812,.602),Vector3(.88,.041,.018),_brass)
	for x in [-.53,.12]:
		_box(_frame+Vector3(x,.725,.448),Vector3(.035,.12,.19),_brass)
	for i in 3:
		var s := Node3D.new()
		add_child(s)
		s.position = _frame + PADS[i]
		var chalk := _finish("#e9e2c5")
		_blob(s, Vector3.ZERO, Vector3(.140,.012,.074), chalk)
		_blob(s, Vector3(.021,.002,.023), Vector3(.063,.011,.036), _finish("#b2ad8b"))
		_blob(s, Vector3(-.061,0,.026), Vector3(.034,.009,.023), chalk)
		_blob(s, Vector3(.082,0,-.013), Vector3(.017,.007,.015), chalk)
		s.rotation.y = float(i) * .81 - .4
		s.hide()
		_spots.append(s)
	# Hose runs along the existing service-pipe corridor, then hugs the stall.
	var pts: Array[Vector3] = []
	for p in Base.PIPE_STRAIGHT:
		var xz: Vector2 = p + Vector2(-.14,.11)
		pts.append(Vector3(xz.x,Land.ground_y(xz)+.036,xz.y))
	# Main._build_tank uses TankDressing.site(), not the logical E anchor.
	# Attach to the visible lower brass tap's outlet. Do not edit the tank mesh.
	_hose_socket = TankDressing.site()+Vector3(.23,.214,.64)
	pts[0] = _hose_socket
	pts.insert(1, _hose_socket+Vector3(0,-.085,.024))
	_hose_endpoint = floor_at + Vector3(-.11,.16,-.02)
	pts[-1] = _hose_endpoint
	for i in range(1,pts.size()):
		_tube(self,pts[i-1],pts[i],.023,_rubber)
	_blob(self, pts[0], Vector3(.10,.10,.10),_brass)
	var stream := CylinderMesh.new()
	stream.top_radius=.006; stream.bottom_radius=.031; stream.height=1.0; stream.radial_segments=7; stream.rings=0
	_jet.mesh=stream
	var mist := _finish("#b4eadf")
	mist.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.albedo_color=Color(.66,.93,.91,.72)
	_jet.material_override=mist
	_jet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_jet); _jet.hide()
	var droplet := SphereMesh.new()
	droplet.radius=.027; droplet.height=.075; droplet.radial_segments=8;droplet.rings=3
	_drip.mesh=droplet; _drip.material_override=_linen
	add_child(_drip); _drip.hide()
	add_child(_tag); _tag.position=floor_at+Vector3(-.06,1.14,.12)
	_tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED; _tag.font_size=28; _tag.pixel_size=.0011
	_tag.modulate=Color("#ffeabc"); _tag.outline_size=5; _tag.hide()
	add_child(_sound); _sound.position=_hinge
	_sound.stream=SFX; _sound.bus=&"SFX"; _sound.volume_db=-8.0; _sound.unit_size=1.4; _sound.max_distance=20.0

func _build_mount(floor_at: Vector3) -> void:
	if use_imported_mount:
		_mount = ImportedMount.instantiate() as Node3D
		_lance = _mount.find_child("LancePivot", true, false) as Node3D
		# Do not tolerate a damaged or renamed resource when building the mount:
		# fallback retains both the actual previous shape and nozzle transform.
		if _lance != null and _lance.position.distance_to(Vector3(0,.85,0)) < 0.0001:
			_mount.name = &"BlenderWasherMount"
			add_child(_mount)
			_mount.position = floor_at
			return
		_mount.free()
		_mount = null
		_lance = null
	_box(floor_at + Vector3(0,.27,0), Vector3(.26,.42,.25), _sea)
	_box(floor_at + Vector3(0,.49,0), Vector3(.24,.065,.22), _linen)
	_tube(self, floor_at + Vector3(0,.47,0), _hinge, .035, _brass)
	_lance = Node3D.new()
	_lance.name = &"MountedWashLance"
	add_child(_lance)
	_lance.position = _hinge
	_tube(_lance,Vector3(0,0,-.06),Vector3(0,0,.16),.042,_sea)
	_tube(_lance,Vector3(0,0,-.32),Vector3(0,0,-.05),.018,_brass)
	_tube(_lance,Vector3(0,0,-.36),Vector3(0,0,-.31),.023,_rubber)
	_tube(_lance,Vector3(0,-.10,.10),Vector3(0,0,.06),.032,_rubber)

func update_world(s, camera: Camera3D, here: Vector2, usable: bool) -> void:
	var w = s.washer
	for i in 3:
		var n := clampi(int(w.layers)-i*3,0,3)
		_spots[i].visible=n>0
		_spots[i].scale=Vector3.ONE*(.45+.55*float(n)/3.0)
	var who := int(w.owner)
	var spraying: bool = w.fx_left>0.0 and who>=0 and w.target>=0
	var hit: Vector3 = _frame + PADS[clampi(int(w.target),0,2)] + Vector3.UP*.004
	_lance.look_at(hit if spraying else _frame+PADS[0]+Vector3.UP*.11)
	_nozzle = _lance.to_global(Vector3(0,0,-.36))
	_jet.visible=spraying
	if spraying:
		var dir:=(_nozzle-hit).normalized()
		_jet.transform=Transform3D(Basis(Quaternion(Vector3.UP,dir))*Basis.from_scale(Vector3(1,_nozzle.distance_to(hit),1)),(_nozzle+hit)*.5)
		if _last_owner<0 or (_last_serial!=w.serial and not _sound.playing): _sound.play()
	elif _sound.playing: _sound.stop()
	_last_owner=who if spraying else -1
	_last_serial=w.serial
	var was_falling := _drip.visible
	_drip.visible=w.fly_left>Rules.LAND_LEFT and w.fly_left<Rules.LAND_LEFT+.38
	if _drip.visible:
		var drop_t:=1.0-clampf((float(w.fly_left)-Rules.LAND_LEFT)/.38,0,1)
		@warning_ignore("integer_division")
		var spot:=clampi(int(w.layers)/3,0,2)
		var aim: Vector3 = _frame+PADS[spot]
		if not was_falling:
			# Start at the visible bird, not an arbitrary position in midair.
			var gull: Vector3 = get_parent().coast_gulls.sound_position(0)
			_drop_from = to_local(gull)-Vector3.UP*.1 if gull.is_finite() else aim+Vector3.UP*1.35
		_drip.position = _drop_from.lerp(aim,drop_t)
		_drip.position.y = lerpf(_drop_from.y,aim.y,drop_t*drop_t)
	_tag.visible=usable and s.washer_available() and here.distance_to(Rules.STATION)<Rules.REACH+.45
	if _tag.visible:
		var seat: int=s.slot(s.multiplayer.get_unique_id())
		if w.layers==0: _tag.text="Мойка кассы · чисто"
		elif not Rules.at_station(here): _tag.text="Мойка · подойдите к шлангу сбоку кассы"
		elif s.cargo[seat]>0: _tag.text="Мойка · сначала перелейте воду"
		elif not s.washer_operator_ready(s.multiplayer.get_unique_id()): _tag.text="Мойка · встаньте рядом с кассой"
		elif s.tank_units-s.trade_quote_ml()<Rules.DOSE_ML: _tag.text="Долейте воду в бак\nЗапас на заказ сохранён"
		elif spraying and who!=seat: _tag.text="Напарник моет кассу"
		elif not s.washer_facing(here,s.actor_foot_y(s.multiplayer.get_unique_id()),-camera.global_basis.z): _tag.text="Мойка · повернитесь к кассе"
		else: _tag.text="Удерживайте Q · смыть помёт\n%d мл до чистоты" % (int(w.layers)*Rules.DOSE_ML)

func _finish(hex: String, metal: float = 0.0) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=Color(hex);m.metallic=metal;m.roughness=.69
	return m

func _box(p: Vector3, size: Vector3, mat: Material) -> void:
	var mesh:=BoxMesh.new();mesh.size=size
	var m:=MeshInstance3D.new();m.position=p;m.mesh=mesh;m.material_override=mat;add_child(m)

func _blob(parent: Node3D,p: Vector3,size: Vector3,mat: Material) -> void:
	var mesh:=SphereMesh.new();mesh.radial_segments=9;mesh.rings=4
	var m:=MeshInstance3D.new();m.mesh=mesh;m.scale=size;m.position=p;m.material_override=mat;parent.add_child(m)

func _tube(parent: Node3D,a: Vector3,b: Vector3,r: float,mat: Material) -> void:
	var m:=MeshInstance3D.new();var mesh:=CylinderMesh.new()
	mesh.top_radius=r;mesh.bottom_radius=r;mesh.height=a.distance_to(b);mesh.radial_segments=8;mesh.rings=0
	m.mesh=mesh;m.material_override=mat;m.transform=Transform3D(Basis(Quaternion(Vector3.UP,(b-a).normalized())),(a+b)*.5);parent.add_child(m)
