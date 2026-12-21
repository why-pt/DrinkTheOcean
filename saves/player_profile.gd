extends RefCounted

const PATH := "user://player.id"

static func valid(value: String) -> bool:
	return value.length() == 32 and value.is_valid_hex_number(false) and value == value.to_lower()

static func local_id() -> String:
	if not FileAccess.file_exists(PATH):
		var id := Crypto.new().generate_random_bytes(16).hex_encode()
		if not valid(id):
			return ""
		var file := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
		if not file:
			return ""
		file.store_string(id)
		file.close()
		if DirAccess.rename_absolute(PATH + ".tmp", PATH) != OK:
			return ""
	var saved := FileAccess.get_file_as_string(PATH)
	return saved if valid(saved) else ""
