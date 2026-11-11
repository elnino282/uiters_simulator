class_name SaveService
extends RefCounted
## File I/O for the one save slot (PD-022): no game rules, no state besides the path. Writes go to a temp file that
## is then renamed over the save, so a crash mid-write never leaves half a file. On the Web `user://` is the
## browser's IndexedDB, which may not persist (is_persistent()).

const DEFAULT_PATH := "user://save_slot_1.json"
const TEMP_SUFFIX := ".tmp"
const BAD_SUFFIX := ".bad.json"

## Test suites point every default save at a throwaway file, so they never touch the player's real slot
## (SceneTreeTest sets it). Empty in the game.
static var test_path_override: String = ""

var path: String


## The slot the game uses: DEFAULT_PATH, or the test file while a test suite runs.
static func default_path() -> String:
	return test_path_override if not test_path_override.is_empty() else DEFAULT_PATH


func _init(save_path: String) -> void:
	path = save_path


func has_save() -> bool:
	return FileAccess.file_exists(path)


func is_persistent() -> bool:
	return OS.is_userfs_persistent()


func save(snapshot: Dictionary) -> bool:
	var temp := path + TEMP_SUFFIX
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		push_error("SaveService: cannot write %s (%s)" % [temp, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(JSON.stringify(snapshot, "\t"))
	file.close()
	return DirAccess.rename_absolute(temp, path) == OK


## The saved snapshot, or an empty dictionary when there is no save or it cannot be parsed.
func load() -> Dictionary:
	if not has_save():
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


## Moves an unreadable or newer save aside (to `<name>.bad.json`) so it is never overwritten (PD-019).
func quarantine() -> bool:
	if not has_save():
		return false
	return DirAccess.rename_absolute(path, path.get_basename() + BAD_SUFFIX) == OK


func delete() -> void:
	if has_save():
		DirAccess.remove_absolute(path)
