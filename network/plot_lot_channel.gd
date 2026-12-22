extends Node
## Do not add RPC methods to Session, where a different table would
## prevent an older build from receiving the explicit version mismatch.
@rpc("any_peer", "call_remote", "reliable")
func request(plot_id: int, kind: int, expected_revision: int) -> void:
	if multiplayer.is_server():
		get_parent()._lot_action(multiplayer.get_remote_sender_id(), plot_id, kind, expected_revision)

@rpc("authority", "call_remote", "reliable")
func result(plot_id: int, ok: bool, message: String) -> void:
	get_parent().lot_result.emit(plot_id, ok, message)
