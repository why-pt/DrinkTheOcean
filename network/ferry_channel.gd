extends Node
## Separate method table keeps preview.5 rejection and original ENet RPC IDs stable.
@rpc("authority", "call_remote", "reliable")
func snapshot(state: Dictionary, recently_settled: Array) -> void:
	get_parent().apply_ferry_snapshot(state, recently_settled)
