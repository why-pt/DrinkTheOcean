extends Node
## No guest chooses a seat. Session derives it from its existing admission.
@rpc("any_peer","call_remote","reliable")
func request(index:int, item:int, revision:int)->void:
	if multiplayer.is_server() and item>=0:
		get_parent()._hand_request(multiplayer.get_remote_sender_id(),index,item,revision)

# Multiple hotkeys are common within one RTT. Ordered inputs carry both the
# item seen in the slot and the most recent reliable loadout revision.
@rpc("any_peer","call_remote","reliable")
func quick_select(index:int,expected_item:int,seen_revision:int,serial:int)->void:
	if multiplayer.is_server():
		get_parent()._hand_quick_select(multiplayer.get_remote_sender_id(),index,expected_item,seen_revision,serial)
