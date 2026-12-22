extends RefCounted
## Physical keys: same hotbar with a Cyrillic or Latin keyboard; let modified
## application shortcuts, release, repeat and unrelated keys pass untouched.
static func index_for(event: InputEventKey) -> int:
	if not event.pressed or event.echo or event.ctrl_pressed or event.alt_pressed or event.meta_pressed or event.shift_pressed:
		return -1
	var code:=event.physical_keycode
	if code>=KEY_0 and code<=KEY_5: return code-KEY_0
	if code>=KEY_KP_0 and code<=KEY_KP_5: return code-KEY_KP_0
	return -1
