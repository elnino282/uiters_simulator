class_name ServerChat
extends RefCounted
## The server's side of chat (G2c, PD-047), kept out of NetServer: checks each message with ChatRules, remembers when
## each player last sent one, filters blocked words and sends the result to the members of the sender's room only
## (the sender included). A refused message gets a system line back to its sender alone.

var lobby: NetLobby
var words: PackedStringArray
## Server time (seconds) of each player's last accepted message.
var _last_sent: Dictionary[int, float] = {}


func _init(chat_lobby: NetLobby, blocked_words: PackedStringArray) -> void:
	lobby = chat_lobby
	words = blocked_words


## A message from `peer_id` in room `code`, received at server time `now`.
func submit(code: String, members: Array[int], peer_id: int, display_name: String, text: String, now: float) -> ChatRules.Refusal:
	var room := lobby.room(code)
	var cleaned := ChatRules.clean(text)
	var reason := ChatRules.check(cleaned, now - _last_sent.get(peer_id, -INF))
	if reason != ChatRules.Refusal.NONE:
		if reason != ChatRules.Refusal.EMPTY:
			room.deliver_system(peer_id, ChatRules.refusal_text(reason))
		return reason
	_last_sent[peer_id] = now
	var shown := ChatRules.filter(cleaned, words)
	for member in members:
		room.deliver_chat(member, peer_id, display_name, shown)
	return reason


## A system line ("X đã vào phòng") to every member of room `code`.
func announce(code: String, members: Array[int], text: String) -> void:
	var room := lobby.room(code)
	for member in members:
		room.deliver_system(member, text)


func forget(peer_id: int) -> void:
	_last_sent.erase(peer_id)
