class_name OpenRooms
extends RefCounted
## The codes of the open private rooms, written beside the database (NetServer.maintenance_dir), so that a deploy or a
## crash does not close them: every client connects again by itself and asks for the room it was in. NetServer opens them
## again at its start and closes the ones nobody joins within empty_room_grace, as a room everybody dropped out of. Only
## codes that were open come back; any other is refused as before, and nothing tells a client which ones there are.
## Static, no state.

const FILE_NAME := "open_rooms.json"


## The private codes of the file in `dir`: none without a folder, a file or a readable list.
static func read(dir: String) -> PackedStringArray:
	var codes := PackedStringArray()
	var path := dir.path_join(FILE_NAME)
	if dir.is_empty() or not FileAccess.file_exists(path):
		return codes
	var json := JSON.new()  # not parse_string, which logs an error for a damaged file
	if json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Array:
		for code: Variant in json.data:
			if code is String and RoomRules.is_private_code(code) and not codes.has(code):
				codes.append(code)
	return codes


## Replaces the file (atomically: a temporary file, then a rename). Nothing without a folder.
static func write(dir: String, codes: Array) -> void:
	if dir.is_empty():
		return
	var path := dir.path_join(FILE_NAME)
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		push_warning("NetServer: cannot write %s; the private rooms will not outlast a restart" % path)
		return
	file.store_string(JSON.stringify(codes))
	file.close()
	DirAccess.rename_absolute(path + ".tmp", path)
