extends SceneTree
# This test instantiates the actual multipart resident meshes driven by Main.
const Walkers = preload("res://gameplay/isle_resident_walkers.gd")
const Housing = preload("res://gameplay/isle_housing_layout.gd")
const Map = preload("res://gameplay/open_map.gd")
const Gait = preload("res://gameplay/buyer_gait.gd")
var checks := 0
var failures := 0

func _expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: ",label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var island := Node3D.new()
	root.add_child(island)
	var people = Walkers.populate(island)
	people.set_process(false)
	var roster: Array[int] = []
	for id in 15:
		roster.append(id % 10)
	people.set_population(roster,{},10)
	var model: Node3D = people.walkers[0].model
	var original_id := model.get_instance_id()
	var home := Housing.home_anchor(0)
	var first: Vector2 = people.resident_world_point(0)
	_expect(first.is_equal_approx(home) and first.is_finite(),"known resident starts at the mainland home")
	_expect(people.resident_world_point(13).is_equal_approx(Housing.home_anchor(1,13)), "hidden resident moves only when authority begins their errand")
	var routes := {0:{"at":first + Vector2(.42,.14),"heading":PI*.35,"stage":"outbound","style":0}}
	people.set_market_tracks(routes)
	routes[0].at = Vector2(70,600)
	_expect(people.resident_world_point(0).distance_to(first) < .5,"consumes copied state, not mutable caller aliases")
	var target: Vector2 = people.resident_world_point(0)
	for frame in range(20):
		people._process(.016)
	var after := Vector2(model.position.x,model.position.z)
	_expect(after.distance_to(target)<.02 and after.distance_to(first)>.3,"actual outbound movement eases into replicated position")
	_expect(absf(model.position.y-Map.foot_y(after))<.001,"walk gait follows local terrain")
	_expect(model.has_meta(Gait.META) and model.get_meta(Gait.META).phase > 0.0,"original GLB gait still bound")
	_expect(model.get_instance_id() == original_id and people.get_child_count()==10,"one resident, no extra decorative or queue model")
	var queue := Vector2(4.21,-.82)
	people.set_market_tracks({0:{"at":queue,"heading":-.6,"stage":2}})
	people._process(.016)
	_expect(Vector2(model.position.x,model.position.z).is_equal_approx(queue),"large/later snapshot corrects without sprint interpolating across terrain")
	for frame in range(14):
		people._process(.016)
	_expect(Vector2(model.position.x,model.position.z).is_equal_approx(queue) and is_equal_approx(model.rotation.y,-.6),
		"waits in the physical queue slot with stable heading")
	_expect(people.walkers[0].path.is_empty() and int(people.walkers[0].step) == 0,"ambient tour logic paused only for active resident")
	people.set_market_tracks({0:{"at":home,"heading":0.0,"stage":&"returning"},
		10:{"at":queue+Vector2(.6,0),"heading":1.0,"stage":&"outbound"},
		11:{"at":queue+Vector2(1.2,0),"heading":1.0,"stage":1},
		12:{"at":queue+Vector2(1.8,0),"heading":1.0,"stage":1}})
	people._process(.016)
	_expect(people.get_child_count()==13 and people._market_temporary.has(10) and people._market_temporary.has(11),
		"visible residents retain their models, additional high IDs stay within count budget")
	_expect(people.roster.size()==15,"appearance does not change permanent roster")
	_expect(Vector2(model.position.x,model.position.z).is_equal_approx(home),"ordinary resident returns home")
	people.set_market_tracks({10:{"at":queue,"heading":0,"stage":2,"queued":false},
		11:{"at":queue,"heading":0,"stage":"returning"},
		12:{"at":queue,"heading":0,"stage":2},
		13:{"at":queue+Vector2(.6,0),"heading":0,"stage":2},
		14:{"at":queue+Vector2(1.2,0),"heading":0,"stage":2}})
	var visible: Array = people._market_temporary.keys()
	visible.sort()
	_expect(visible==[12,13,14] and people.get_child_count()==13, "all high-ID FIFO slots keep a visible model under load")
	people.set_market_tracks({})
	_expect(people.get_child_count()==10 and people._market_temporary.is_empty(),"released visitors stay residents but no temporary actors remain")
	for frame in 20:
		people._process(.05)
	_expect(not people.walkers[0].path.is_empty(),"local ambient tour resumes after track deletion")
	_expect(model.get_instance_id()==original_id,"same actor survives completed errand")
	var before_bad: Vector2 = people.resident_world_point(0)
	people.set_market_tracks({-9:{"at":home,"heading":0,"stage":1},
		1:{"at":Vector2.INF,"heading":0,"stage":1}, 0:{"at":home,"heading":INF,"stage":1},
		"abc":1, 2:{"at":home,"heading":1.0,"stage":"missing"}})
	_expect(people._market_tracks.is_empty() and people.resident_world_point(0)==before_bad, "malformed track never creates model or writes position")
	people.set_market_tracks({14:{"at":queue,"heading":1,"stage":1}})
	_expect(people.get_child_count()==11,"temporary slot can be reused by next tracked resident")
	people.set_population([5,6],{},2)
	_expect(people._market_tracks.is_empty() and people._market_temporary.is_empty() and people.get_child_count()==2,
		"loading a different roster keeps no old track/model")
	print("RESIDENT_MARKET_VISUAL checks=%d failures=%d" % [checks,failures])
	quit(1 if failures else 0)
