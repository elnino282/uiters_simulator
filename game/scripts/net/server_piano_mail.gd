class_name ServerPianoMail
extends RefCounted
## The melody mailbox on the server (PD-096): the only writer of `piano_letters`. A player sends a short melody
## (PianoLetter: numbers only) to an accepted friend, online or not; the friend hears it at the piano and may answer. Not
## across a block (PD-084), rate-limited per account, at most MAX_UNHEARD waiting per recipient, dropped after two weeks.
## An online friend is told at once, and everyone once per connection when they enter their first room.
## SEC-M6: sending a letter, asking for the letters and marking one heard count against NetServer's shared limit of
## database requests (may_query) before the database is read; only a letter that is saved spends the letter rate.

var net: NetFriends
var accounts: AccountStore
var login: ServerLogin
## peer → display name (NetServer).
var name_of: Callable
## Whether two accounts have a block between them, either way (PD-084; NetServer sets it).
var blocked: Callable = func(_a: int, _b: int) -> bool: return false
## Unix seconds, and seconds for the limits (tests replace them).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
var uptime: Callable = RemotePlayer.now
## Whether the peer may make one more database request now (NetServer's shared limit; NetServer sets it).
var may_query: Callable = func(_peer: int) -> bool: return true
## One letter every ten seconds per account, three at once.
var _limit := RateLimit.new(0.1, 3.0)
## Peers already told what waits for them.
var _told: Dictionary[int, bool] = {}


func _init(net_friends: NetFriends, store: AccountStore, server_login: ServerLogin, peer_name: Callable) -> void:
	net = net_friends
	accounts = store
	login = server_login
	name_of = peer_name
	net.letters_requested.connect(func(peer_id: int) -> void:
		if may_query.call(peer_id):
			send_letters(peer_id))
	net.letter_requested.connect(send)
	net.letter_heard.connect(func(peer_id: int, letter_id: int) -> void:
		if may_query.call(peer_id):
			hear(peer_id, letter_id))


## The peer sends `notes` to the account `to`, in answer to the letter `reply_to` (0: none).
func send(peer_id: int, to: int, notes: PackedInt32Array, reply_to: int) -> void:
	var me := login.account_of(peer_id)
	var reason := _check(peer_id, me, to, notes)
	if reason == PianoLetter.Refusal.NONE:
		var answered := accounts.letter(reply_to)
		if answered.is_empty() or int(answered.to_account) != me or int(answered.from_account) != to:
			reply_to = 0
		accounts.add_letter(me, to, JSON.stringify(Array(notes)), reply_to, int(clock.call()))
		var friend := login.peer_of(to)
		if friend != 0:
			net.send_event(friend, "letter", str(name_of.call(peer_id)))
	net.send_letter_result(peer_id, reason)


## The letters to the peer, newest first.
func send_letters(peer_id: int) -> void:
	var me := login.account_of(peer_id)
	if me == 0:
		return
	var now := int(clock.call())
	var out: Array[Dictionary] = []
	for row in accounts.letters_to(me, now - PianoLetter.LIFE_SECONDS):
		out.append({"id": int(row.id), "from": int(row.from_account), "name": str(row.name),
				"notes": JSON.parse_string(str(row.notes_json)), "reply": int(row.reply_to) != 0,
				"age": maxi(now - int(row.created_at), 0), "heard": int(row.heard) != 0})
	net.send_letters(peer_id, out)


func hear(peer_id: int, letter_id: int) -> void:
	var me := login.account_of(peer_id)
	if me != 0:
		accounts.hear_letter(letter_id, me)


## The peer entered a room: the first time, it is told what waits for it.
func on_room_ready(peer_id: int) -> void:
	var me := login.account_of(peer_id)
	if me == 0 or _told.has(peer_id):
		return
	_told[peer_id] = true
	var waiting := accounts.letters_to(me, int(clock.call()) - PianoLetter.LIFE_SECONDS).filter(
			func(row: Dictionary) -> bool: return int(row.heard) == 0)
	if waiting.size() == 1:
		net.send_event(peer_id, "letter", str(waiting[0].name))
	elif not waiting.is_empty():
		net.send_event(peer_id, "letters", str(waiting.size()))


func forget(peer_id: int) -> void:
	_told.erase(peer_id)


func _check(peer_id: int, me: int, to: int, notes: PackedInt32Array) -> PianoLetter.Refusal:
	if me == 0:
		return PianoLetter.Refusal.NOT_LOGGED_IN
	if not PianoLetter.is_valid(notes):
		return PianoLetter.Refusal.BAD
	if not may_query.call(peer_id):
		return PianoLetter.Refusal.TOO_FAST
	var row := accounts.friendship(me, to)
	if row.is_empty() or int(row.status) != AccountStore.FRIEND_ACCEPTED or bool(blocked.call(me, to)):
		return PianoLetter.Refusal.NOT_FRIENDS
	accounts.drop_letters_before(int(clock.call()) - PianoLetter.LIFE_SECONDS)
	if accounts.unheard_letters(to) >= PianoLetter.MAX_UNHEARD:
		return PianoLetter.Refusal.FULL
	if not _limit.allow(me, float(uptime.call())):
		return PianoLetter.Refusal.TOO_FAST
	return PianoLetter.Refusal.NONE
