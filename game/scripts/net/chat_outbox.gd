class_name ChatOutbox
extends RefCounted
## The chat messages the server has not confirmed yet (PD-097). A message gets a random number and waits as SENDING until
## the server confirms it, refuses it, the connection drops or SENDING_SECONDS pass; a message that did not go through
## stays here as FAILED with its text, to be sent again (under the same number, so the server never says it twice) or
## dropped. A late confirmation still clears a FAILED message. A room message belongs to the room it was written in and
## never moves to another one. Pure data: ChatWiring sends and shows.

signal changed

enum State { SENDING, FAILED }

## The target of a message to the room; a friend's account id otherwise.
const ROOM := 0
const SENDING_SECONDS := 5.0
const CONFIRMED_KEPT := 50
const LOST := "Mất kết nối"
const NO_ANSWER := "Máy chủ chưa xác nhận"

## Message number → {id, target, room, text, state, reason, attempt}, in the order written.
var _entries: Dictionary[int, Dictionary] = {}
var _confirmed: Array[int] = []


## Puts a message in and returns its number. `room` is the code of the room it is written in (empty for a friend).
func add(target: int, room: String, text: String) -> int:
	var id := maxi(randi(), 1)
	while _entries.has(id) or _confirmed.has(id):
		id = maxi(randi(), 1)
	_entries[id] = {"id": id, "target": target, "room": room, "text": text, "state": State.SENDING, "reason": "", "attempt": 1}
	changed.emit()
	return id


## The server took message `id`. False when it had already said so (a message sent again is confirmed twice).
func confirm(id: int) -> bool:
	if _confirmed.has(id):
		return false
	_confirmed.append(id)
	if _confirmed.size() > CONFIRMED_KEPT:
		_confirmed.remove_at(0)
	if _entries.erase(id):
		changed.emit()
	return true


## Message `id` did not go through.
func fail(id: int, reason: String) -> void:
	if _entries.has(id):
		_entries[id].state = State.FAILED
		_entries[id].reason = reason
		changed.emit()


## The connection dropped: nothing still being sent can be counted on.
func fail_all(reason: String) -> void:
	for id in _entries:
		if _entries[id].state == State.SENDING:
			_entries[id].state = State.FAILED
			_entries[id].reason = reason
	changed.emit()


## SENDING_SECONDS passed since `attempt` of message `id`.
func expire(id: int, attempt: int) -> void:
	if _entries.has(id) and _entries[id].state == State.SENDING and int(_entries[id].attempt) == attempt:
		fail(id, NO_ANSWER)


## Message `id` is being sent again; {} when there is nothing to send.
func retry(id: int) -> Dictionary:
	if not _entries.has(id) or _entries[id].state != State.FAILED:
		return {}
	_entries[id].state = State.SENDING
	_entries[id].reason = ""
	_entries[id].attempt += 1
	changed.emit()
	return _entries[id]


func drop(id: int) -> void:
	if _entries.erase(id):
		changed.emit()


## The player is in room `code` now: what was written in another room is dropped.
func enter_room(code: String) -> void:
	for id: int in _entries.keys():
		if int(_entries[id].target) == ROOM and str(_entries[id].room) != code:
			_entries.erase(id)
	changed.emit()


## The waiting messages to `target`, oldest first.
func entries(target: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in _entries:
		if int(_entries[id].target) == target:
			out.append(_entries[id])
	return out


func entry(id: int) -> Dictionary:
	return _entries.get(id, {})
