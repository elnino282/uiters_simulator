class_name ErrorLog
extends Logger
## The game server's own errors and warnings, grouped (PD-128): the same message in the same place is one group with a
## count, so that the admin page can show what goes wrong without a look at the container's log. Digits, quoted text and
## long hexadecimal words are blanked: an account's number, a name or a key in a message never gets here.
## Godot calls it on whichever thread the error happened, so everything is behind a mutex and nothing here may log.

const MAX_GROUPS := 60
const MAX_TEXT := 160
const KEEP_SECONDS := 30 * 86400
## The engine's files that read what a client sends. Anybody can cause an error there: it is listed, but raises no alert.
const NETWORK_FILES := ["wsl_peer.cpp", "websocket_multiplayer_peer.cpp", "marshalls.cpp"]
## The same, with words of the client's own in the message (the path of a node): only the place is kept.
const RPC_FILES := ["scene_multiplayer.cpp", "scene_rpc_interface.cpp", "scene_cache_interface.cpp", "scene_replication_interface.cpp"]

var _mutex := Mutex.new()
## "place|text" → {place, text, warning, count, first, last}.
var _groups: Dictionary[String, Dictionary] = {}
## Errors (not warnings) since take_count().
var _errors := 0
var _changed := false
var _blank := RegEx.create_from_string("'[^']*'|\"[^\"]*\"|\\b(?=[0-9a-fA-F]*\\d)[0-9a-fA-F]{8,}\\b|\\d+")


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
		error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
	var pushed := function == "push_error" or function == "push_warning"
	var name := file.get_file()
	var message := rationale if not rationale.is_empty() else code
	var asked := name in NETWORK_FILES or name in RPC_FILES or (name == "node.cpp" and message.begins_with("Node not found"))
	add("" if pushed else "%s:%d" % [name, line], "Gói tin không hợp lệ từ một kết nối" if name in RPC_FILES else message,
			error_type == ERROR_TYPE_WARNING, int(Time.get_unix_time_from_system()), not asked)


## `counts`: whether an error is one for take_count().
func add(place: String, message: String, warning: bool, now: int, counts: bool = true) -> void:
	_mutex.lock()
	var text := _blank.sub(message.strip_edges().trim_prefix("--> ").get_slice("\n", 0).left(MAX_TEXT * 2), "…", true).left(MAX_TEXT)
	var key := "%s|%s" % [place, text]
	if not _groups.has(key):
		if _groups.size() >= MAX_GROUPS:
			_drop_oldest()
		_groups[key] = {"place": place, "text": text, "warning": warning, "count": 0, "first": now, "last": now}
	_groups[key].count += 1
	_groups[key].last = now
	if not warning and counts:
		_errors += 1
	_changed = true
	_mutex.unlock()


## How many errors there were since the last call.
func take_count() -> int:
	_mutex.lock()
	var count := _errors
	_errors = 0
	_mutex.unlock()
	return count


## The groups, the latest first.
func groups() -> Array[Dictionary]:
	_mutex.lock()
	var out: Array[Dictionary] = []
	for group: Dictionary in _groups.values():
		out.append(group.duplicate())
	_mutex.unlock()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.last > b.last)
	return out


## Saves the groups to `path` when there is something new in them, without the ones older than KEEP_SECONDS.
func save(path: String, now: int) -> void:
	_mutex.lock()
	var changed := _changed
	_changed = false
	for key: String in _groups.keys():
		if now - int(_groups[key].last) > KEEP_SECONDS:
			_groups.erase(key)
			changed = true
	_mutex.unlock()
	if not changed:
		return
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(groups()))
	file.close()
	DirAccess.rename_absolute(path + ".tmp", path)


## The groups an earlier run saved.
func restore(path: String) -> void:
	if not FileAccess.file_exists(path):
		return
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK or not parser.data is Array:
		return
	_mutex.lock()
	for row: Variant in parser.data:
		if row is Dictionary and row.has_all(["place", "text", "warning", "count", "first", "last"]) and _groups.size() < MAX_GROUPS:
			_groups["%s|%s" % [row.place, row.text]] = {"place": str(row.place), "text": str(row.text),
					"warning": bool(row.warning), "count": int(row.count), "first": int(row.first), "last": int(row.last)}
	_mutex.unlock()


func _drop_oldest() -> void:
	var oldest := ""
	for key: String in _groups:
		if oldest.is_empty() or int(_groups[key].last) < int(_groups[oldest].last):
			oldest = key
	_groups.erase(oldest)
