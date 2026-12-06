class_name PianoMailWiring
extends RefCounted
## The melody mailbox on the client (PD-096), split from PianoWiring: the letters the server lists, the friends one can
## send to, sending and marking heard. Nothing is kept on the device. PianoWiring swaps the screens.

## The letters or the friends changed.
signal changed
## The server's answer to a letter (PianoLetter.Refusal; NONE when it was sent).
signal sent(reason: int)

## [{id, from, name, notes: PackedInt32Array, reply, age, heard}], newest first.
var letters: Array[Dictionary] = []
## [{id, name, online, …}] (NetFriends.friends_received).
var friends: Array[Dictionary] = []
var _net: NetClient
var _channel: NetFriends


func _init(net: NetClient) -> void:
	_net = net
	net.room_joined.connect(_on_room_joined)
	net.disconnected.connect(_on_disconnected)
	if net.room != null:
		_on_room_joined("")


func is_ready() -> bool:
	return _channel != null and _net.is_online() and _net.room != null


func unheard() -> int:
	return letters.filter(func(letter: Dictionary) -> bool: return not letter.heard).size()


func letter(id: int) -> Dictionary:
	for row in letters:
		if row.id == id:
			return row
	return {}


## Asks the server for the letters and the friends again.
func refresh() -> void:
	if is_ready():
		_channel.request_letters()
		_channel.request_list()


func send(account_id: int, notes: PackedInt32Array, reply_to: int = 0) -> void:
	if is_ready():
		_channel.send_letter(account_id, notes, reply_to)
	else:
		sent.emit(PianoLetter.Refusal.OFFLINE)


func hear(id: int) -> void:
	var row := letter(id)
	if row.is_empty() or row.heard or not is_ready():
		return
	row.heard = true
	_channel.mark_letter_heard(id)
	changed.emit()


func _on_room_joined(_code: String) -> void:
	if _net.friends == _channel:
		return
	_channel = _net.friends
	_channel.letters_received.connect(_on_letters)
	_channel.friends_received.connect(_on_friends)
	_channel.letter_answered.connect(_on_answered)
	_channel.event_received.connect(_on_event)


func _on_disconnected() -> void:
	letters = []
	friends = []
	changed.emit()


func _on_event(kind: String, _display_name: String) -> void:
	if kind in ["letter", "letters"]:
		refresh()


func _on_answered(reason: int) -> void:
	sent.emit(reason)


func _on_letters(rows: Array) -> void:
	letters = []
	for row: Variant in rows:
		if row is Dictionary and row.get("notes") is Array:
			var notes := PackedInt32Array()
			for number: Variant in row.notes:
				notes.append(int(number))
			if PianoLetter.is_valid(notes):
				letters.append({"id": int(row.id), "from": int(row.from), "name": str(row.name), "notes": notes,
						"reply": bool(row.reply), "age": int(row.age), "heard": bool(row.heard)})
	changed.emit()


func _on_friends(data: Dictionary) -> void:
	friends = []
	for row: Dictionary in data.get("friends", []):
		friends.append({"id": int(row.id), "name": str(row.name), "online": bool(row.get("online", false))})
	changed.emit()
