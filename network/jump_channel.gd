extends Node
## Separate node keeps the old Session RPC method table stable, so older clients
## receive the explicit version mismatch instead of calling a different RPC.
@rpc("any_peer", "call_remote", "reliable")
func request_jump() -> void:
	if multiplayer.is_server():
		get_parent()._start_jump(multiplayer.get_remote_sender_id())
