class_name ChatConversations
extends RefCounted
## What the chat box holds, by conversation (PD-097): the room (ROOM) and one for each friend written with in this
## session (the friend's account id). Each keeps its latest lines, how many arrived unread and the line being written, so
## a draft never follows the player to another conversation. Another room empties the room's conversation only. Nothing
## is saved. Pure data: ChatPanel shows one conversation at a time.

const ROOM := 0
const MAX_LINES := 50

## Conversation → {name, lines: [{kind, name, place, text, peer}], unread, draft}, the room first, then as they started.
var _all: Dictionary[int, Dictionary] = {}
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


func lines(key: int) -> Array:
	return _all[key].lines if _all.has(key) else []


## Adds a line; true when the oldest one had to go.
func add(key: int, line: Dictionary) -> bool:
	start(key, "")
	var list: Array = _all[key].lines
	list.append(line)
	if list.size() <= MAX_LINES:
		return false
	list.pop_front()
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


func draft(key: int) -> String:
	return str(_all[key].draft) if _all.has(key) else ""


func set_draft(key: int, text: String) -> void:
	if _all.has(key):
		_all[key].draft = text


## The player went to another room: its lines and its draft start empty, the friends' stay.
func clear_room() -> void:
	var display_name := name_of(ROOM)
	_all[ROOM] = _empty(display_name)


static func _empty(display_name: String) -> Dictionary:
	return {"name": display_name, "lines": [], "unread": 0, "draft": ""}
