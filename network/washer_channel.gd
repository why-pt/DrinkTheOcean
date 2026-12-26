extends Node
## Opt-in peer->host only. Dedicated child does not change legacy Session RPC signatures.
@rpc("any_peer", "call_remote", "unreliable_ordered")
func trigger(observed: int, look: Vector3) -> void:
	if multiplayer.is_server():
		get_parent().washer_receive(multiplayer.get_remote_sender_id(), observed, look)
