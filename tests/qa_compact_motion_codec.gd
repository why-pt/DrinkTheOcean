extends SceneTree
# Pure local regression using bounded synthetic records (no network traffic).
const Session=preload("res://network/session.gd")
const Codec=preload("res://network/resident_motion_v1.gd")
const REV:=71
var s:=Session.new()
var checks:=0
var failures:=0
var commits:=0
var compact: Codec
func _initialize()->void:
	_run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func reject(rows:PackedVector4Array, revision:int, label:String)->void:
	var old:=s.resident_market_tracks.duplicate(true)
	var serial:=commits
	compact.motion(rows,revision)
	check(commits==serial and s.resident_market_tracks==old,label)

func _run()->void:
	root.add_child(s)
	compact=s._resident_market_channel.compact
	s.resident_market_changed.connect(func():commits+=1)
	var sentinel:={"at":Vector2(-1,-2),"heading":.875,"stage":3,"queued":false}
	s.apply_resident_market_snapshot({29:sentinel},{},REV)
	var good:=Vector4(3,4,-.23,1)
	reject(PackedVector4Array([good]),REV,"no subscription")
	compact.subscribe() # Local invocation has no admitted remote ID. Must not register a subscriber.
	check(compact.subscriber==0,"no subscription from local/non-admitted peer")
	compact.requested=true
	for tag in [-1,0,4,5,7,9.5,240,1000]:
		reject(PackedVector4Array([good,Vector4(0,0,0,tag)]),REV,"illegal tag "+str(tag))
	reject(PackedVector4Array([good,Vector4(8,9,10,3)]),REV,"duplicate ID differing phase")
	for v in [Vector4(NAN,0,0,9),Vector4(0,INF,0,9),Vector4(0,0,-INF,9),Vector4(0,0,0,NAN)]:
		reject(PackedVector4Array([good,v]),REV,"nonfinite lane")
	var too_many:=PackedVector4Array()
	too_many.resize(31)
	reject(too_many,REV,"31 exceeds maximum")
	reject(PackedVector4Array([good]),REV-1,"stale revision")
	reject(PackedVector4Array([good]),REV+1,"not-yet-baselined revision")
	var expected:={}
	for id in 30:
		var stage:=1+id%3
		expected[id]={"at":Vector2(id+.25,-id-.5),"heading":.125*id,"stage":stage,"queued":stage==2 and id%2==1}
	var rows:=Codec.pack_tracks(expected)
	compact.motion(rows,REV)
	check(rows.size()==30 and s.resident_market_tracks==expected and commits==1,"full 30 records preserve ID 29, flags, heading, positions")
	compact.motion(PackedVector4Array(),REV)
	check(s.resident_market_tracks.is_empty() and commits==2,"legitimate empty pulse clears list")
	compact.subscriber=253
	compact.forget_peer(99)
	check(compact.subscriber==253,"irrelevant peer ignored")
	compact.forget_peer(253)
	check(compact.subscriber==0,"departing subscriber cleared")
	s.close("")
	check(not compact.requested and compact.subscriber==0,"closing session resets both flags")
	print("RESIDENT MOTION CODEC ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
