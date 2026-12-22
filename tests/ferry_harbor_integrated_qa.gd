extends SceneTree
## Integrated geometry & render fixture against the actual island, shore and cast.
## Set FERRY_QA_OUT to write viewport screenshots. Any reported grounding is
## an observation of the original branch, not hidden by tweaking the fixture.
const Island = preload("res://gameplay/trade_island.gd")
const Profile = preload("res://gameplay/coast_light_profile.gd")
const Map = preload("res://gameplay/open_map.gd")
const Cycle = preload("res://economy/isle_ferry_cycle.gd")
const Walkers = preload("res://gameplay/isle_resident_walkers.gd")
const Harbor = preload("res://gameplay/harbor_obstacles.gd")
const Contact = preload("res://gameplay/actor_contact.gd")
const LOW := -1.000 # -0.88 sea base -0.165 tidal swing +0.045 surface offset
const FULL := Map.TIDE_FULL
var failures := []
var notes := []
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func require(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures.append(why)

func _run() -> void:
	var island := Island.new()
	root.add_child(island)
	island.set_process(false)
	var shore = island.tourism_shore
	shore.set_process(false)
	var people = island.ferry_passengers
	people.set_process(false)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 62.0
	cam.current = true
	cam.environment = island.beach_environment
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	Profile.configure_sun(sun)
	sun.shadow_enabled = true
	island.update_sun(sun.global_basis.z)
	root.msaa_3d = Viewport.MSAA_2X
	var use_render := DisplayServer.get_name() != "headless"
	var out := OS.get_environment("FERRY_QA_OUT")
	var town := {"port": 1, "beach":0, "cabins":10}
	for r in [0,1,7,10]:
		town.port = mini(r+1, 10)
		island.update_tourism(town,0)
		island.update_inhabitants({},[],r,0,0)
		var boat = shore.ferry_art()
		var gang := shore.get_node("PortDecor/PassengerGangway") as MeshInstance3D
		for water: float in [FULL,-0.835,LOW]:
			var is_full := is_equal_approx(water,FULL)
			var is_low := is_equal_approx(water,LOW)
			var label := "%02d_%d" % [r, roundi(water*1000)]
			island.update_state(10000 if is_full else 0,10000,0,24,0,true,0,0,water+0.835 if not is_full else 0.0)
			var state := Cycle.start()
			var occupied := 0
			var settle := []
			var trip := -1
			for i in 145:
				for event: Dictionary in Cycle.tick(state, 300, occupied, town, r, 18275):
					if event.type == &"settled":
						settle.append({"resident":occupied, "ticket":event.ticket.id})
						occupied += 1
				island.update_ferry_snapshot(state, settle)
				people.advance_visual(0.0)
				var phase := int(state.phase)
				var attached := phase in [Cycle.AT_BERTH,Cycle.UNLOADING]
				require(gang.visible == attached, "ramp state %s phase %d" % [label,phase])
				require(boat.visible == (phase not in [Cycle.IDLE,Cycle.TURNAROUND]), "vessel state %s phase %d" % [label,phase])
				if phase == Cycle.APPROACH and int(state.trip) != trip:
					trip = int(state.trip)
					if trip == 1: require(state.boat.size() >= 1, "first manifest before landing %s" % label)
					if r in [0,1]:
						require(state.boat.size() == r+1,"rank 0→1 grows 1→2 (%s)" % label)
						require(people.get_child_count() == pending_people(state),"visible full low-tier manifest (%s)" % label)
				if attached:
					var a: Vector3 = boat.to_global(boat.boarding_local())
					var dry := Walkers.ARRIVAL
					var b := Vector3(dry.x, Map.foot_y(dry), dry.y)
					var ramp_ends := PackedVector3Array([gang.to_global(Vector3(-0.5,0.0225,0)),
						gang.to_global(Vector3(0.5,0.0225,0))])
					require(minf(a.distance_to(ramp_ends[0]),a.distance_to(ramp_ends[1])) < 0.003, "boat seam %s" % label)
					require(minf(b.distance_to(ramp_ends[0]),b.distance_to(ramp_ends[1])) < 0.003, "pier seam %s" % label)
					require((Contact.solve(Vector2(3.64,-6.05),Vector2(3.33,-6.05),
						Harbor.obstacles({},town)) as Vector2).is_equal_approx(Vector2(3.33,-6.05)), "open rope route %s" % label)
				if r in [0,1]:
					require(people.get_child_count() <= 2+occupied, "low-tier model budget %s" % label)
				else:
					require(people.get_child_count() <= 12, "global model budget %s" % label)
			state = Cycle.start()
			Cycle.tick(state,1,0,town,r,444)
			state.phase = Cycle.AT_BERTH
			state.total_ms = 4800
			state.left_ms = 4300
			island.update_ferry_snapshot(state,[])
			people.advance_visual(0.0)
			var geo := hull_and_shore(boat,water)
			var d := gang.basis.x.normalized()
			var nadir := rad_to_deg(asin(d.y))
			print("HARBOUR SAMPLE ",label," deck buried ",geo.deck," max burial ", "%.3f" % geo.depth,
				"hull touch ",geo.foot," deck samples ",geo.count," rope/ramp angle ", snappedf(nadir,.1))
			if geo.deck > 0:
				notes.append({"sample":label,"deck_buried":geo.deck,"deck_depth":geo.depth,"ramp_degrees":nadir})
			# Plain minimum and full benchmark angles, enough to verify ring, silhouette and flange.
			if use_render and ((r == 1 and is_full) or (r == 10 and is_low)):
				cam.position = Vector3(7.5,3.5,-8.7) if is_low else Vector3(6.7,2.4,-9.6)
				cam.look_at(Vector3(2.65,-0.06,-8.45) if is_low else Vector3(2.55,0.50,-6.55))
				await shot(out,"berthed_"+label)
			if use_render and r == 10 and is_low:
				state.phase = Cycle.UNLOADING
				state.checkin = state.boat.duplicate(true)
				state.boat = []
				for j in state.checkin.size():
					state.checkin[j].walk_total_ms = Cycle.WALK_TO_CHECKIN_MS
					state.checkin[j].walk_ms = 5100 + j*170
				island.update_ferry_snapshot(state,[])
				people.advance_visual(0.0)
				await shot(out,"unloading_"+label)
				state.phase = Cycle.RETURN
				state.left_ms = 2600
				state.total_ms = Cycle.OUTBOUND_MIN_MS
				state.checkin = []
				island.update_ferry_snapshot(state,[])
				people.advance_visual(0.0)
				await shot(out,"return_"+label)
				state.phase = Cycle.TURNAROUND
				island.update_ferry_snapshot(state,[])
				people.advance_visual(0.0)
				await shot(out,"turnaround_"+label)
	print("FERRY HARBOUR INTEGRATION checks=",checks," FAIL=",failures.size()," findings=", JSON.stringify(notes))
	for failure in failures.slice(0,20):
		printerr(failure)
	quit(failures.size())

func pending_people(state: Dictionary) -> int:
	# Agency ships at most two on these test runs; registered residents are not
	# counted under the passenger layer, which shows only the in-transit/check-in.
	return state.boat.size() + state.checkin.size()

func hull_and_shore(boat: Node3D, water: float) -> Dictionary:
	var draw := boat.find_child("FerryBatchedMesh",true,false) as MeshInstance3D
	var m := draw.mesh as ArrayMesh

	var result := {"deck":0,"depth":0.0,"foot":0,"count":0}
	var unique := {}
	for surf in m.get_surface_count():
		var a := m.surface_get_arrays(surf)
		for p: Vector3 in a[Mesh.ARRAY_VERTEX]:
			if unique.has(p):
				continue
			unique[p] = true
			var world := draw.to_global(p)
			var ground := Map.ground_y(Vector2(world.x,world.z))
			if p.y < 0.0 and ground > world.y + 0.03 and ground > water + .01:
				result.foot += 1
			if absf(p.y - 0.397) < 0.006:
				result.count += 1
				if ground > world.y + 0.02:
					result.deck += 1
				result.depth = maxf(result.depth,ground-world.y)
	return result

func shot(out: String,tag: String) -> void:
	for i in 4:
		await RenderingServer.frame_post_draw
	var y := root.get_texture().get_image()
	if not out.is_empty() and DirAccess.dir_exists_absolute(out):
		var err := y.save_png(out.path_join(tag+".png"))
		require(err == OK, "GL capture "+tag)
	print("GL FRAME ",tag," drawcalls=",
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		" prims=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
