extends RefCounted
## Disk catalog for named local worlds. Never changes the two-save snapshot
## format. Old world_N copies stay in place; a title is optional metadata only.
const Store = preload("res://saves/world_store.gd")
const NAME_LIMIT := 36
const PREFIX := "world_"
const SUFFIXES := [".v24.0.save",".v24.1.save",".v24.0.save.tmp",".v24.1.save.tmp",".v24.name",".v24.name.tmp",
	".v23.0.save",".v23.1.save",".v23.0.save.tmp",".v23.1.save.tmp",".v23.name",".v23.name.tmp",
	".v22.0.save",".v22.1.save",".v22.0.save.tmp",".v22.1.save.tmp",".v22.name",".v22.name.tmp",
	".v21.0.save",".v21.1.save",".v21.0.save.tmp",".v21.1.save.tmp",".v21.name",".v21.name.tmp",
	".0.save",".1.save",".0.save.tmp",".1.save.tmp",".name",".name.tmp"]
const MAX_OPTION_ID := 2147483646

var directory: String

func _init(location := "user://") -> void:
	directory = location

func prefix(slot_id: int) -> String:
	return directory.path_join("%s%d" % [PREFIX, slot_id + 1])

static func default_name(slot_id: int) -> String:
	return "Остров №%d" % (slot_id + 1)

static func clean_title(raw: String) -> String:
	var safe := ""
	for character in raw:
		var cp := character.unicode_at(0)
		if (cp >= 0x202a and cp <= 0x202e) or (cp >= 0x2066 and cp <= 0x2069):
			continue # No direction overrides in a save-picker row.
		if cp <= 0x20 or (cp >= 0x7f and cp <= 0x9f) or cp == 0x2028 or cp == 0x2029:
			if not safe.is_empty() and not safe.ends_with(" "):
				safe += " "
		else:
			safe += character
		if safe.length() >= NAME_LIMIT:
			break
	return safe.strip_edges()

func _slot_of(file: String) -> int:
	if not file.begins_with(PREFIX):
		return -1
	for suffix in SUFFIXES:
		if file.ends_with(suffix):
			var digits := file.substr(PREFIX.length(), file.length() - PREFIX.length() - suffix.length())
			if not digits.is_valid_int() or digits.length() > 10:
				return -1
			var number := int(digits)
			if number < 1 or number > MAX_OPTION_ID or str(number) != digits:
				return -1
			return number - 1
	return -1

func scan(max_water: int) -> Dictionary:
	var ids: Array[int] = []
	var files := DirAccess.get_files_at(directory)
	var known := {}
	for file: String in files:
		var slot_id := _slot_of(file)
		if slot_id >= 0 and not known.has(slot_id):
			known[slot_id] = true
			ids.append(slot_id)
	var next := 0
	# Allocate the first never-reserved number: deleted external files can
	# leave large gaps, but existing files (even partial copies) are untouched.
	while known.has(next):
		next += 1
	var entries: Array[Dictionary] = []
	for slot_id in ids:
		var base := prefix(slot_id)
		var store := Store.new(base)
		var last_write := store.last_modified()
		var state := store.load_latest(max_water) if store.occupied() else {}
		entries.append({"id":slot_id, "title":title(slot_id), "available":not state.is_empty(),
			"trade":bool(state.get("trade_mode", false)), "updated":last_write})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.available != b.available:
			return a.available
		if a.updated != b.updated:
			return a.updated > b.updated
		return a.id < b.id)
	return {"entries":entries, "next_id":next}

func title(slot_id: int) -> String:
	var filename := prefix(slot_id) + ".v24.name"
	if not FileAccess.file_exists(filename): filename=prefix(slot_id)+".v23.name"
	if not FileAccess.file_exists(filename): filename=prefix(slot_id)+".v22.name"
	if not FileAccess.file_exists(filename): filename=prefix(slot_id)+".v21.name"
	if not FileAccess.file_exists(filename):
		filename = prefix(slot_id) + ".name"
	var file := FileAccess.open(filename, FileAccess.READ) if FileAccess.file_exists(filename) else null
	var stored := ""
	if file != null and file.get_length() <= 512:
		stored = clean_title(file.get_as_text())
	return default_name(slot_id) if stored.is_empty() else stored

func save_title(slot_id: int, raw: String) -> bool:
	var name := clean_title(raw)
	if name.is_empty():
		name = default_name(slot_id)
	var base := prefix(slot_id)
	var path := base + ".v24.name"
	var tmp := path + ".tmp"
	if not Store.new(base).has_current_pair() or FileAccess.file_exists(path) or FileAccess.file_exists(base+".v23.name") or FileAccess.file_exists(base+".v22.name") or FileAccess.file_exists(base+".v21.name") or FileAccess.file_exists(base+".name") or FileAccess.file_exists(tmp):
		return false
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(name)
	var wrote := file.get_error() == OK
	file.close()
	return wrote and DirAccess.rename_absolute(tmp, path) == OK
