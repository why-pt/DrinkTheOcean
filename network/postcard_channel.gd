extends Node
## Opt-in node, never used until the existing world RPC advertised postcard v1.
## The Session RPC table and the wire protocol number stay unchanged.
@rpc("any_peer", "call_remote", "unreliable_ordered", 4)
func lens(site: int, look: Vector3, generation: int) -> void:
	if multiplayer.is_server():
		get_parent()._postcard_take_sample(multiplayer.get_remote_sender_id(), site, look, generation)

@rpc("authority", "call_remote", "unreliable_ordered", 4)
func exposure(site: int, held_ms: int) -> void:
	get_parent()._postcard_apply_exposure(site, held_ms)

@rpc("authority", "call_remote", "reliable")
func notice(message: String) -> void:
	get_parent().postcard_notice.emit(message)
