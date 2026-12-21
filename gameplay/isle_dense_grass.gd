extends Node3D
## Streams dense microtufts only around the camera. The sparser mid-distance
## grass and textured terrain are separate layers and remain in place.
const OpenMap = preload("res://gameplay/open_map.gd")
const ROOT_NAME := &"IsleDenseGrass"
const MAX_ACTIVE_TUFTS := 16000
const MAX_ACTIVE_TILES := 28
# Rectangles touching the 9 m shader fade budget precede all outer tiles.
# A stable quota (rather than a changing remainder in the last tile) keeps
# every visible seam supplied when the player crosses a tile boundary.
const KEEP_RANGE := 10.6
const TILE_RENDER_QUOTA := 900
const MAX_EYE_ABOVE_GROUND := 5.0
const REPLAN_STEP := 0.20

var _coverage: Image
var _explicit_camera: Camera3D
var _layout: GDScript
var _tile_size := 6.0
var _blade: Mesh
var _plan: Dictionary = {}
var _active: Dictionary = {}
var _desired: Dictionary = {}
var _pending: Array[Vector2i] = []
var _last_planned := Vector2(INF, INF)
var _out_of_range := true
var _peak_build_us := 0
var _active_count := 0
var _planned_count := 0
var _job_id := -1
var _job: Dictionary = {}
var _commit_costs := PackedInt32Array()
var _root_costs := PackedInt32Array()

static func populate(parent: Node3D, coverage: Image, camera: Camera3D = null) -> Node3D:
	var previous := parent.get_node_or_null(NodePath(ROOT_NAME)) as Node3D
	if previous != null:
		return previous
	var layer: Node3D = load("res://gameplay/isle_dense_grass.gd").new()
	layer.name = ROOT_NAME
	layer._coverage = coverage
	layer._explicit_camera = camera
	parent.add_child(layer)
	return layer

func _ready() -> void:
	set_process(false)
	set_meta(&"planned_count", 0)
	_publish_counts()
	if _coverage == null or _coverage.is_empty():
		return
	_layout = load("res://gameplay/isle_dense_grass_layout.gd") as GDScript
	var source := load("res://gameplay/isle_dense_grass_mesh.gd") as GDScript
	if _layout == null or source == null:
		return
	_tile_size = float(_layout.TILE_SIZE)
	_plan = _layout.plan(_coverage)
	_blade = source.mesh()
	if _blade == null:
		return
	for count in _plan.values():
		_planned_count += int(count)
	set_meta(&"planned_count", _planned_count)
	set_process(true)

func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		_clear_for_remote_camera()
		return
	var camera := _explicit_camera if is_instance_valid(_explicit_camera) else get_viewport().get_camera_3d()
	if camera == null or camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
		_clear_for_remote_camera()
		return
	update_for_camera(to_local(camera.global_position), -1)

## Input is island-local, i.e. the same coordinates used to build the mask.
func update_for_camera(camera_position: Vector3, build_limit := 1) -> void:
	if _blade == null or not camera_position.is_finite():
		_clear_for_remote_camera()
		return
	var at := Vector2(camera_position.x, camera_position.z)
	if not Rect2(OpenMap.VIEW_MIN, OpenMap.VIEW_MAX - OpenMap.VIEW_MIN).has_point(at):
		_clear_for_remote_camera()
		return
	if camera_position.y - OpenMap.ground_y(at) > MAX_EYE_ABOVE_GROUND:
		_clear_for_remote_camera()
		return
	if _out_of_range or at.distance_squared_to(_last_planned) >= REPLAN_STEP * REPLAN_STEP:
		_out_of_range = false
		_last_planned = at
		_schedule(at)
	if build_limit < 0:
		_stream_worker()
		return
	var modified := false
	for _i in mini(clampi(build_limit, 0, 3), _pending.size()):
		var key: Vector2i = _pending.pop_front()
		_build_tile(key, int(_desired[key]))
		modified = true
	if modified:
		_publish_counts()

func _clear_for_remote_camera() -> void:
	if _out_of_range:
		return
	_out_of_range = true
	_pending.clear()
	_desired.clear()
	for key in _active.keys():
		_remove_tile(key)
	_publish_counts()

func _schedule(at: Vector2) -> void:
	_desired.clear()
	_pending.clear()
	var candidates: Array[Dictionary] = []
	var lower := Vector2i(((at - Vector2.ONE * KEEP_RANGE) / _tile_size).floor())
	var upper := Vector2i(((at + Vector2.ONE * KEEP_RANGE) / _tile_size).floor())
	for z in range(lower.y, upper.y + 1):
		for x in range(lower.x, upper.x + 1):
			var key := Vector2i(x, z)
			if not _plan.has(key):
				continue
			var center := (Vector2(key) + Vector2.ONE * 0.5) * _tile_size
			var gap := (center - at).abs() - Vector2.ONE * (_tile_size * 0.5)
			var dist := Vector2(maxf(0.0, gap.x), maxf(0.0, gap.y)).length_squared()
			if dist <= KEEP_RANGE * KEEP_RANGE:
				candidates.append({"key": key, "rank": dist, "center": center.distance_squared_to(at)})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if not is_equal_approx(a.rank, b.rank):
			return a.rank < b.rank
		if not is_equal_approx(a.center, b.center):
			return a.center < b.center
		var ak: Vector2i = a.key
		var bk: Vector2i = b.key
		return ak.y < bk.y if ak.y != bk.y else ak.x < bk.x)
	var quota := MAX_ACTIVE_TUFTS
	for candidate in candidates:
		if _desired.size() >= MAX_ACTIVE_TILES or quota == 0:
			break
		var key: Vector2i = candidate.key
		var available := int(_plan[key])
		var want := mini(available, TILE_RENDER_QUOTA)
		if want <= 0 or want > quota:
			continue
		_desired[key] = want
		quota -= want
	for key in _active.keys():
		if not _desired.has(key) or int(_active[key].quota) != int(_desired[key]):
			_remove_tile(key)
	for key in _desired:
		if not _active.has(key) and (_job_id < 0 or _job.key != key or int(_job.count) != int(_desired[key])):
			_pending.append(key)
	_publish_counts()

func _remove_tile(key: Vector2i) -> void:
	var record: Dictionary = _active[key]
	var node: MultiMeshInstance3D = record.node
	_active_count -= int(record.count)
	_active.erase(key)
	node.hide()
	node.queue_free()

# Root sampling is pure after the plan is compiled. Keep it off the gameplay
# thread; MultiMesh resources are created only after the joined job finishes.
func _stream_worker() -> void:
	if _job_id >= 0:
		if not WorkerThreadPool.is_task_completed(_job_id):
			return
		WorkerThreadPool.wait_for_task_completion(_job_id)
		_job_id = -1
		var ready_key: Vector2i = _job.key
		if _desired.has(ready_key) and int(_desired[ready_key]) == int(_job.count) and not _active.has(ready_key):
			_commit_roots(ready_key, _job.roots, int(_job.elapsed), int(_job.count))
		_job.clear()
		_publish_counts()
	if not _pending.is_empty():
		var key: Vector2i = _pending.pop_front()
		_job = {"key": key, "count": _desired[key], "roots": PackedVector3Array(), "elapsed": 0}
		_job_id = WorkerThreadPool.add_task(_generate_roots.bind(_job), false, "Grass roots")
		_publish_counts()

func _generate_roots(job: Dictionary) -> void:
	var started := Time.get_ticks_usec()
	job.roots = _layout.roots(_coverage, job.key, int(job.count))
	job.elapsed = Time.get_ticks_usec() - started

func _exit_tree() -> void:
	if _job_id >= 0:
		WorkerThreadPool.wait_for_task_completion(_job_id)
		_job_id = -1

func _build_tile(key: Vector2i, quota: int) -> void:
	var started := Time.get_ticks_usec()
	var roots: PackedVector3Array = _layout.roots(_coverage, key, quota)
	_commit_roots(key, roots, Time.get_ticks_usec() - started, quota)

func _commit_roots(key: Vector2i, roots: PackedVector3Array, root_usec: int, quota: int) -> void:
	var started := Time.get_ticks_usec()
	if roots.is_empty():
		return
	var anchor := (Vector2(key) + Vector2.ONE * 0.5) * _tile_size
	var origin := Vector3(anchor.x, 0.0, anchor.y)
	var buffer := MultiMesh.new()
	buffer.transform_format = MultiMesh.TRANSFORM_3D
	buffer.mesh = _blade
	buffer.instance_count = roots.size()
	var bounds := AABB(roots[0] - origin, Vector3.ZERO)
	var rng := RandomNumberGenerator.new()
	rng.seed = 131627 + key.x * 24131 + key.y * 38747
	for i in roots.size():
		var p := roots[i] - origin
		p.y -= 0.003
		var turn := rng.randf_range(-PI, PI)
		var width := rng.randf_range(0.82, 1.17)
		var stature := rng.randf_range(0.69, 1.19)
		var basis := Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(width, stature, width))
		buffer.set_instance_transform(i, Transform3D(basis, p))
		bounds = bounds.expand(p)
	buffer.custom_aabb = bounds.grow(0.36)
	var tile := MultiMeshInstance3D.new()
	tile.name = "Dense_%d_%d" % [key.x, key.y]
	tile.multimesh = buffer
	tile.position = origin
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tile)
	_active[key] = {"node": tile, "count": roots.size(), "quota": quota}
	_active_count += roots.size()
	var commit_usec := Time.get_ticks_usec() - started
	_peak_build_us = maxi(_peak_build_us, commit_usec)
	if _commit_costs.size() >= 128:
		_commit_costs.remove_at(0)
		_root_costs.remove_at(0)
	_commit_costs.append(commit_usec)
	_root_costs.append(root_usec)

func _publish_counts() -> void:
	set_meta(&"active_count", _active_count)
	set_meta(&"active_tiles", _active.size())
	set_meta(&"pending_tiles", _pending.size() + int(_job_id >= 0))
	set_meta(&"commit_costs_usec", _commit_costs)
	set_meta(&"root_costs_usec", _root_costs)
	set_meta(&"peak_build_usec", _peak_build_us)
