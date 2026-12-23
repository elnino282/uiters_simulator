class_name ServerChat
extends RefCounted
## The server's side of chat (G2c, PD-047), kept out of NetServer: checks each message with ChatRules, limits how
## fast each player sends (a RateLimit bucket per player), filters blocked words and sends the result to the members
## of the sender's room only (the sender included). A refused message gets a system line back to its sender alone.
## Moderation (PD-084): a muted player is told until when; two players with a block between them never get each
## other's messages; each room keeps its latest lines for the reports made in it, as they were said (cleaned but not
## word-filtered, SEC-L7: the owner has to read the words the filter hid). A private message to a friend
## (P1-4, ServerFriends) goes through the same checks (screen), the same rate and the same filter.
## Confirmed sending (PD-097): a client numbers its messages. The sender's own copy, or a refusal, carries that number
## back; a message sent again with a number the server already took is only confirmed again, never said twice.
## Abuse (SEC-H1, SEC-M6): a text longer than RECEIVED_MAX is refused before any cleaning, and the rate is looked at
## before the cleaning too (spent only by an accepted message). The rate belongs to the account, not the connection or
## the room: leaving, joining again or connecting again gives no new allowance.
## Greetings (PX-27): a room line that says ChatRules.greeting_to(a member's name) greets that member. It is a line like
## any other (rate, mute, filter, block); the first one of the day (Vietnam time) from one account to another is
## remembered, in memory only, and told to the member greeted (`greeted`). Nothing is remembered across a block.

## How many of an account's taken messages are remembered, and for how long (seconds), to recognise one sent again.
const SENT_KEPT := 20
const SENT_SECONDS := 120.0
## Longer texts are refused as too long before any work on them (SEC-H1): cleaning a 60 000-character line took the
## server about 350 ms. Four times the longest message, so a message that cleaning would shorten still gets through.
const RECEIVED_MAX := ChatRules.MAX_LENGTH * 4

var lobby: NetLobby
var words: PackedStringArray
## Whether there is a block between two peers (either way). ServerModeration sets it.
var blocked: Callable = func(_a: int, _b: int) -> bool: return false
## Until when (Unix seconds) a peer may not chat; 0 for none. ServerModeration sets it.
var muted_until: Callable = func(_peer: int) -> int: return 0
## Unix seconds (tests replace it).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## Each account's sending rate (account_of); only accepted messages spend from it.
var _rate := RateLimit.new(ChatRules.RATE_PER_SECOND, ChatRules.BURST)
## The account behind a peer, for the numbers of sent messages: they outlive a lost connection. NetServer sets it.
var account_of: Callable = func(peer: int) -> int: return peer
## Account → its latest taken messages, [[id, text, server time]] (at most SENT_KEPT, for SENT_SECONDS).
var _sent: Dictionary[int, Array] = {}
## Room code → its latest lines, [{at, name, text}] (at most ModerationRules.CONTEXT_LINES).
var _history: Dictionary[String, Array] = {}
## The display name of a peer. NetServer sets it.
var name_of: Callable = func(_peer: int) -> String: return ""
## Called with (peer, member) for the first greeting of the day between their accounts. NetServer sets it.
var greeted: Callable = func(_peer: int, _member: int) -> void: pass
## Who greeted whom on day _greeting_day: Vector2i(from account, to account).
var _greetings: Dictionary[Vector2i, bool] = {}
var _greeting_day: int = 0


func _init(chat_lobby: NetLobby, blocked_words: PackedStringArray) -> void:
	lobby = chat_lobby
	words = blocked_words


## Message `id` of `peer_id` in room `code`, received at server time `now`.
func submit(code: String, members: Array[int], peer_id: int, display_name: String, text: String, now: float, id: int = 0) -> ChatRules.Refusal:
	var room := lobby.room(code)
	if text.length() > RECEIVED_MAX:
		room.deliver_refusal(peer_id, id, ChatRules.refusal_text(ChatRules.Refusal.TOO_LONG))
		return ChatRules.Refusal.TOO_LONG
	var sent := already_sent(peer_id, id, now)
	if not sent.is_empty():
		room.deliver_chat(peer_id, peer_id, display_name, sent, id)
		return ChatRules.Refusal.NONE
	if not can_send(peer_id, now):
		room.deliver_refusal(peer_id, id, ChatRules.refusal_text(ChatRules.Refusal.TOO_FAST))
		return ChatRules.Refusal.TOO_FAST
	var cleaned := ChatRules.clean(text)
	var reason := ChatRules.check(cleaned)
	var until: int = muted_until.call(peer_id)
	if reason == ChatRules.Refusal.NONE and until > int(clock.call()):
		room.deliver_refusal(peer_id, id, ModerationRules.MUTED_FORMAT % ModerationRules.clock_text(until))
		return ChatRules.Refusal.MUTED
	if reason == ChatRules.Refusal.NONE and not _rate.allow(account_of.call(peer_id), now):
		reason = ChatRules.Refusal.TOO_FAST
	if reason != ChatRules.Refusal.NONE:
		room.deliver_refusal(peer_id, id, ChatRules.refusal_text(reason))
		return reason
	var shown := ChatRules.filter(cleaned, words)
	_remember(code, display_name, cleaned)
	_remember_sent(peer_id, id, shown, now)
	for member in members:
		if member == peer_id or not blocked.call(peer_id, member):
			room.deliver_chat(member, peer_id, display_name, shown, id if member == peer_id else 0)
	for member in members:
		if member != peer_id and cleaned == ChatRules.greeting_to(name_of.call(member)):
			_greet(peer_id, member)
	return reason


## Where today's greeting between two peers stands, as `peer_id` sees it.
func greeting(peer_id: int, other: int) -> ChatRules.Greeting:
	if bool(blocked.call(peer_id, other)):
		return ChatRules.Greeting.CLOSED
	_start_greeting_day()
	var pair := Vector2i(account_of.call(peer_id), account_of.call(other))
	var said := _greetings.has(pair)
	if _greetings.has(Vector2i(pair.y, pair.x)):
		return ChatRules.Greeting.MET if said else ChatRules.Greeting.HEARD
	return ChatRules.Greeting.SAID if said else ChatRules.Greeting.OPEN


func _greet(peer_id: int, member: int) -> void:
	if greeting(peer_id, member) in [ChatRules.Greeting.OPEN, ChatRules.Greeting.HEARD]:
		_greetings[Vector2i(account_of.call(peer_id), account_of.call(member))] = true
		greeted.call(peer_id, member)


## Yesterday's greetings are forgotten.
func _start_greeting_day() -> void:
	var today := DailyRules.day_of(int(clock.call()))
	if today != _greeting_day:
		_greeting_day = today
		_greetings.clear()


## Checks a private message from `peer_id` like a room message (cleaning, length, mute, rate, filter): {text} to send
## and {said}, the cleaned text before the word filter (kept for a report, SEC-L7), or {refusal} to tell the sender
## ("" for an empty message). What passes counts as sent: the caller delivers it.
func screen(peer_id: int, text: String, now: float, id: int = 0) -> Dictionary:
	if text.length() > RECEIVED_MAX:
		return {"refusal": ChatRules.refusal_text(ChatRules.Refusal.TOO_LONG)}
	if not can_send(peer_id, now):
		return {"refusal": ChatRules.refusal_text(ChatRules.Refusal.TOO_FAST)}
	var cleaned := ChatRules.clean(text)
	var reason := ChatRules.check(cleaned)
	if reason == ChatRules.Refusal.EMPTY:
		return {"refusal": ""}
	if reason != ChatRules.Refusal.NONE:
		return {"refusal": ChatRules.refusal_text(reason)}
	var until: int = muted_until.call(peer_id)
	if until > int(clock.call()):
		return {"refusal": ModerationRules.MUTED_FORMAT % ModerationRules.clock_text(until)}
	if not _rate.allow(account_of.call(peer_id), now):
		return {"refusal": ChatRules.refusal_text(ChatRules.Refusal.TOO_FAST)}
	var shown := ChatRules.filter(cleaned, words)
	_remember_sent(peer_id, id, shown, now)
	return {"text": shown, "said": cleaned}


## Whether the peer's account may send a message at `now` (its rate); spends nothing.
func can_send(peer_id: int, now: float) -> bool:
	return _rate.has_token(account_of.call(peer_id), now)


## The text the peer's account already sent as message `id`, or "" (always "" for id 0: an unnumbered message).
func already_sent(peer_id: int, id: int, now: float) -> String:
	if id != 0:
		for entry: Array in _sent.get(account_of.call(peer_id), []):
			if int(entry[0]) == id and now - float(entry[2]) <= SENT_SECONDS:
				return str(entry[1])
	return ""


## A system line ("X đã vào phòng") to every member of room `code`.
func announce(code: String, members: Array[int], text: String) -> void:
	var room := lobby.room(code)
	for member in members:
		room.deliver_system(member, text)


## The latest lines said in room `code`, oldest first: [{at, name, text}], `text` before the word filter.
func history(code: String) -> Array:
	return _history.get(code, []).duplicate(true)


## A room that closed takes its lines with it.
func forget_room(code: String) -> void:
	_history.erase(code)


func _remember_sent(peer_id: int, id: int, text: String, now: float) -> void:
	if id == 0:
		return
	# Accounts whose last message is old leave, so the list stays as long as the people who are talking.
	for account: int in _sent.keys():
		if now - float(_sent[account][-1][2]) > SENT_SECONDS:
			_sent.erase(account)
	var account: int = account_of.call(peer_id)
	var entries: Array = _sent.get(account, [])
	entries.append([id, text, now])
	if entries.size() > SENT_KEPT:
		entries.pop_front()
	_sent[account] = entries


func _remember(code: String, display_name: String, text: String) -> void:
	var lines: Array = _history.get(code, [])
	lines.append({"at": int(clock.call()), "name": display_name, "text": text})
	if lines.size() > ModerationRules.CONTEXT_LINES:
		lines.pop_front()
	_history[code] = lines
