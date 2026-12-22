extends Node
## No guest-write APIs: host owns arrival, tickets and simulated motion.
## Independent methods preserve Session's older RPC indices for version rejection.
const Compact = preload("res://network/resident_motion_v1.gd")
var compact := Compact.new()

func _ready() -> void:
	compact.name = "CompactMotion1"
	add_child(compact)
	multiplayer.peer_disconnected.connect(compact.forget_peer)

func send_motion(tracks: Dictionary, revision: int) -> void:
	if compact.subscriber>1:
		compact.motion.rpc_id(compact.subscriber,Compact.pack_tracks(tracks),revision)
	else:
		motion.rpc(tracks,revision) # Unchanged preview.8 decoder.

@rpc("authority", "call_remote", "reliable")
func snapshot(tracks: Dictionary, tickets: Dictionary, revision: int) -> void:
	get_parent().apply_resident_market_snapshot(tracks, tickets, revision)

@rpc("authority", "call_remote", "unreliable_ordered", 3)
func motion(tracks: Dictionary, revision: int) -> void:
	get_parent().apply_resident_market_motion(tracks, revision)
