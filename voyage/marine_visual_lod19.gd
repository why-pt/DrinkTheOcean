extends RefCounted
## Purely local rendering. One live model per actor; never expose or accept a gameplay state.
## Keep the old image while loading. An invalid distance tier is skipped for this instance.
const FOLDERS := ["","lod1/","lod2/","distance/"]
const CUTS := [20.0,41.0,72.0]
const HYSTERESIS := 2.0
const ART := "res://assets/marine19/"
var active := -1
var enabled := true
var _pending := -1
var _pending_path := ""
var _invalid: Dictionary = {}
var _wait := 0.0

static func guarded_scene(path:String) -> PackedScene:
	if path.is_empty() or not ResourceLoader.exists(path,"PackedScene"):return null
	return ResourceLoader.load(path,"PackedScene") as PackedScene

static func choose(distance_m:float, tier:int)->int:
	if not is_finite(distance_m):return clampi(tier,0,3)
	var i := clampi(tier,0,3)
	while i<3 and distance_m>CUTS[i]+HYSTERESIS:i+=1
	while i>0 and distance_m<CUTS[i-1]-HYSTERESIS:i-=1
	return i

static func from_pack(scene:PackedScene)->Node3D:
	if scene==null:return null
	var obj:=scene.instantiate()
	var model:=obj as Node3D
	if model==null:
		if obj!=null:obj.free()
		return null
	if not model.transform.is_equal_approx(Transform3D.IDENTITY) or not model.find_children("*","CollisionObject3D",true,false).is_empty():
		model.free();return null
	return model

func update(dt:float,distance_m:float,filename:String,accept:Callable)->void:
	if not enabled:return
	_wait-=maxf(0.0,dt)
	if _wait>0.0:return
	_wait=.12
	var target:=choose(distance_m,active)
	if _pending>=0:
		var status:=ResourceLoader.load_threaded_get_status(_pending_path)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:return
		var loaded:PackedScene
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			loaded=ResourceLoader.load_threaded_get(_pending_path) as PackedScene
		if loaded==null:
			_invalid[_pending]=true
		elif target==_pending:
			if accept.call(loaded):active=_pending
			else:_invalid[_pending]=true
		_pending=-1;_pending_path=""
	if active==target or _invalid.has(target):return
	var path:=ART+String(FOLDERS[target])+filename
	if not ResourceLoader.exists(path,"PackedScene") or ResourceLoader.load_threaded_request(path,"PackedScene")!=OK:
		_invalid[target]=true
		return
	_pending_path=path;_pending=target
