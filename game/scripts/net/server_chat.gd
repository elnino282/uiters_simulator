class_name ServerChat
extends RefCounted
## The server's side of chat (G2c, PD-047), kept out of NetServer: checks each message with ChatRules, limits how
## fast each player sends (a RateLimit bucket per player), filters blocked words and sends the result to the members
## of the sender's room only (the sender included). A refused message gets a system line back to its sender alone.
## Moderation (PD-084): a muted player is told until when; two players with a block between them never get each
## other's messages; each room keeps its latest lines for the reports made in it. A private message to a friend
## (P1-4, ServerFriends) goes through the same checks (screen), the same rate and the same filter.

var lobby: NetLobby
var words: PackedStringArray
## Whether there is a block between two peers (either way). ServerModeration sets it.
var blocked: Callable = func(_a: int, _b: int) -> bool: return false
## Until when (Unix seconds) a peer may not chat; 0 for none. ServerModeration sets it.
var muted_until: Callable = func(_peer: int) -> int: return 0
## Unix seconds (tests replace it).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## Each player's sending rate; only accepted messages spend from it.
var _rate := RateLimit.new(ChatRules.RATE_PER_SECOND, ChatRules.BURST)
## Room code → its latest lines, [{at, name, text}] (at most ModerationRules.CONTEXT_LINES).
var _history: Dictionary[String, Array] = {}


func _init(chat_lobby: NetLobby, blocked_words: PackedStringArray) -> void:
	lobby = chat_lobby
	words = blocked_words


## A message from `peer_id` in room `code`, received at server time `now`.
func submit(code: String, members: Array[int], peer_id: int, display_name: String, text: String, now: float) -> ChatRules.Refusal:
	var room := lobby.room(code)
	var cleaned := ChatRules.clean(text)
	var reason := ChatRules.check(cleaned)
	var until: int = muted_until.call(peer_id)
	if reason == ChatRules.Refusal.NONE and until > int(clock.call()):
		room.deliver_system(peer_id, ModerationRules.MUTED_FORMAT % ModerationRules.clock_text(until))
		return ChatRules.Refusal.MUTED
	if reason == ChatRules.Refusal.NONE and not _rate.allow(peer_id, now):
		reason = ChatRules.Refusal.TOO_FAST
	if reason != ChatRules.Refusal.NONE:
		if reason != ChatRules.Refusal.EMPTY:
			room.deliver_system(peer_id, ChatRules.refusal_text(reason))
		return reason
	var shown := ChatRules.filter(cleaned, words)
	_remember(code, display_name, shown)
	for member in members:
		if member == peer_id or not blocked.call(peer_id, member):
			room.deliver_chat(member, peer_id, display_name, shown)
	return reason


## Checks a private message from `peer_id` like a room message (cleaning, length, mute, rate, filter): {text} to send,
## or {refusal} to tell the sender ("" for an empty message, which is dropped).
func screen(peer_id: int, text: String, now: float) -> Dictionary:
	var cleaned := ChatRules.clean(text)
	var reason := ChatRules.check(cleaned)
	if reason == ChatRules.Refusal.EMPTY:
		return {"refusal": ""}
	if reason != ChatRules.Refusal.NONE:
		return {"refusal": ChatRules.refusal_text(reason)}
	var until: int = muted_until.call(peer_id)
	if until > int(clock.call()):
		return {"refusal": ModerationRules.MUTED_FORMAT % ModerationRules.clock_text(until)}
	if not _rate.allow(peer_id, now):
		return {"refusal": ChatRules.refusal_text(ChatRules.Refusal.TOO_FAST)}
	return {"text": ChatRules.filter(cleaned, words)}


## A system line ("X đã vào phòng") to every member of room `code`.
func announce(code: String, members: Array[int], text: String) -> void:
	var room := lobby.room(code)
	for member in members:
		room.deliver_system(member, text)


## The latest lines said in room `code`, oldest first: [{at, name, text}].
func history(code: String) -> Array:
	return _history.get(code, []).duplicate(true)


func forget(peer_id: int) -> void:
	_rate.forget(peer_id)


## A room that closed takes its lines with it.
func forget_room(code: String) -> void:
	_history.erase(code)


func _remember(code: String, display_name: String, text: String) -> void:
	var lines: Array = _history.get(code, [])
	lines.append({"at": int(clock.call()), "name": display_name, "text": text})
	if lines.size() > ModerationRules.CONTEXT_LINES:
		lines.pop_front()
	_history[code] = lines
