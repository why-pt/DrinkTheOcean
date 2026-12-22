extends Node
## Opt-in wire-26 extension. Old peers never have to resolve this node or RPC.
const OFFER := "_resident_motion_v1"
const MAX_ACTORS := preload("res://economy/isle_resident_ferry.gd").MAX_RESIDENTS
var subscriber := 0
var requested := false

func reset() -> void:
	subscriber=0
	requested=false

func accept_offer(value: Variant) -> void:
	if not requested and value is bool and value and not multiplayer.is_server():
		requested=true
		subscribe.rpc_id(1)

@rpc("any_peer","call_remote","reliable")
func subscribe() -> void:
	var id:=multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and id>1 and get_parent().get_parent().positions.has(id):
		subscriber=id

func forget_peer(id: int) -> void:
	if id==subscriber:
		subscriber=0

# Vectors are already float32 in this build. The fourth lane stores the exact
# small integer (resident ID, four-value phase, queued bit). At most 480 bytes.
static func pack_tracks(tracks: Dictionary) -> PackedVector4Array:
	var rows := PackedVector4Array()
	for id:int in tracks:
		var t:Dictionary=tracks[id]
		var at:Vector2=t.at
		var meta:int=id*8+int(t.stage)+(4 if t.queued else 0)
		rows.append(Vector4(at.x,at.y,float(t.heading),float(meta)))
	return rows

@rpc("authority","call_remote","unreliable_ordered",3)
func motion(rows: PackedVector4Array, revision: int) -> void:
	if not requested or rows.size()>MAX_ACTORS:
		return
	var tracks := {}
	for row:Vector4 in rows:
		if not row.is_finite() or row.w!=floorf(row.w) or row.w<0 or row.w>=8*MAX_ACTORS:
			return
		var meta:=int(row.w)
		var id:=meta>>3
		var stage:=meta&3
		var queued:=(meta&4)!=0
		if stage==0 or tracks.has(id) or (queued and stage!=2):
			return
		tracks[id]={"at":Vector2(row.x,row.y),"heading":float(row.z),"stage":stage,"queued":queued}
	get_parent().get_parent().apply_resident_market_motion(tracks,revision)
