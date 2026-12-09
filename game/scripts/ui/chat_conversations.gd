class_name ChatConversations
extends RefCounted
## What the chat box holds (PD-097): one log of the latest lines, the room's and the private ones together in the order
## they came, and, for the room (ROOM) and each friend written with in this session (the friend's account id), how many
## lines arrived unread and the line being written, so a draft never follows the player to another conversation.
## Another room drops the room's lines only. Nothing is saved. Pure data: ChatPanel shows the log and writes to one
## conversation at a time.

const ROOM := 0
const MAX_LINES := 80

## Conversation → {name, unread, draft}, the room first, then as they started.
var _all: Dictionary[int, Dictionary] = {}
## Every line kept, the oldest first: {key, kind, name, text, …}.
var _log: Array[Dictionary] = []
## The friends with unread lines, the latest last.
var _waiting: Array[int] = []


func _init() -> void:
	_all[ROOM] = _empty("")


## Starts (or renames) a conversation.
func start(key: int, display_name: String) -> void:
	if not _all.has(key):
		_all[key] = _empty(display_name)
	elif not display_name.is_empty():
		_all[key].name = display_name


func keys() -> Array[int]:
	var out: Array[int] = []
	out.assign(_all.keys())
	return out


func name_of(key: int) -> String:
	return str(_all[key].name) if _all.has(key) else ""


## Every line, the oldest first.
func all_lines() -> Array[Dictionary]:
	return _log


## The lines of one conversation.
func lines(key: int) -> Array[Dictionary]:
	return _log.filter(func(line: Dictionary) -> bool: return int(line.key) == key)


## Adds a line of conversation `key`; true when the oldest line of the log had to go.
func add(key: int, line: Dictionary) -> bool:
	start(key, "")
	line.key = key
	_log.append(line)
	if _log.size() <= MAX_LINES:
		return false
	_log.pop_front()
	return true


func unread(key: int) -> int:
	return int(_all[key].unread) if _all.has(key) else 0


## The unread lines of every friend together.
func private_unread() -> int:
	var total := 0
	for key in _waiting:
		total += unread(key)
	return total


## The friend whose unread line came last; ROOM when none waits.
func latest_unread() -> int:
	return _waiting.back() if not _waiting.is_empty() else ROOM


func count_unread(key: int) -> void:
	_all[key].unread += 1
	if key != ROOM:
		_waiting.erase(key)
		_waiting.append(key)


func mark_read(key: int) -> void:
	if _all.has(key):
		_all[key].unread = 0
	_waiting.erase(key)


## The player sees the whole log.
func mark_all_read() -> void:
	for key in _all:
		_all[key].unread = 0
	_waiting.clear()


func draft(key: int) -> String:
	return str(_all[key].draft) if _all.has(key) else ""


func set_draft(key: int, text: String) -> void:
	if _all.has(key):
		_all[key].draft = text


## The player went to another room: its lines and its draft start empty, the friends' stay.
func clear_room() -> void:
	var display_name := name_of(ROOM)
	_all[ROOM] = _empty(display_name)
	_log = _log.filter(func(line: Dictionary) -> bool: return int(line.key) != ROOM)


static func _empty(display_name: String) -> Dictionary:
	return {"name": display_name, "unread": 0, "draft": ""}
