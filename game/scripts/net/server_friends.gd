class_name ServerFriends
extends RefCounted
## Friends on the server (G10, PD-058): the only writer of `friendships`. A logged-in player asks a member of its
## room by display name (names are not unique across the server, a room is small); the other accepts or declines;
## either may remove the friendship, and the asker may take a request back. FriendRules sets the limits (50 friends,
## 10 requests waiting each way); requests are rate-limited per account, and a player whose request was declined has
## to wait before asking the same player again, as does one who took its request back (SEC-L4). Every change sends the fresh list to both players if they are online. The list says where each
## friend is: offline, or online with its room ("UIT", or a private room without its code). A private message
## (P1-4) goes to an online friend in any room, checked like room chat (ServerChat.screen); the sender gets its own
## copy. Nothing of it is written to the database: the latest lines of each pair stay in memory for a while, for a
## report (whispers_between, ModerationRules.WHISPER_LINES, SEC-L7). Invitations to meet are ServerMeets'.

const WHISPER_OFFLINE := "Bạn ấy không còn trực tuyến"
const WHISPER_NOT_FRIENDS := "Chỉ nhắn riêng được với bạn bè"

const PUBLIC_ROOM := "Phòng UIT"
const PRIVATE_ROOM := "Phòng riêng"

var net: NetFriends
var accounts: AccountStore
var login: ServerLogin
## peer → room code; room code → members; peer → display name (NetServer).
var room_of: Callable
var members: Callable
var name_of: Callable
## Checks a private message like room chat (ServerChat.screen; NetServer sets it).
var screen: Callable = func(_peer: int, text: String, _now: float, _id: int) -> Dictionary: return {"text": text}
## What the peer already sent as message `id`, or "" (ServerChat.already_sent; NetServer sets it).
var already_sent: Callable = func(_peer: int, _id: int, _now: float) -> String: return ""
## Whether the peer's chat rate allows a message now, spending nothing (ServerChat.can_send; NetServer sets it).
var can_send: Callable = func(_peer: int, _now: float) -> bool: return true
## Whether the peer may make one more database request now (NetServer's shared limit, SEC-M6; NetServer sets it).
var may_query: Callable = func(_peer: int) -> bool: return true
## Whether two accounts have a block between them, either way (PD-084; NetServer sets it).
var blocked: Callable = func(_a: int, _b: int) -> bool: return false
## Whether a peer's account is banned (OPS-02; NetServer sets it): it asks nobody to be friends. Its private messages are
## refused as muted (ServerChat.screen).
var banned: Callable = func(_peer: int) -> bool: return false
## Optional invitation status for the host picking a guest. Regular lists stay unchanged.
var busy_for_invite: Callable = func(_host: int, _peer: int) -> bool: return false
## Unix seconds, and seconds for the limits (tests replace them).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
var uptime: Callable = RemotePlayer.now
## One request every three seconds per account, three at once.
var _limit := RateLimit.new(1.0 / 3.0, 3.0)
## "<asker>|<asked>" → when the asked one declined; the asker waits, the one who declined may still ask.
var _declined: Dictionary[String, float] = {}
## "<asker>|<asked>" → when the asker took its request back (FriendRules.WITHDRAW_COOLDOWN).
var _withdrawn: Dictionary[String, float] = {}
## "<lower account>|<higher account>" → the pair's latest private messages, [{at, name, text}] (SEC-L7).
var _whispers: Dictionary[String, Array] = {}


func _init(net_friends: NetFriends, store: AccountStore, server_login: ServerLogin,
		peer_room: Callable, room_members: Callable, peer_name: Callable) -> void:
	net = net_friends
	accounts = store
	login = server_login
	room_of = peer_room
	members = room_members
	name_of = peer_name
	net.list_requested.connect(_on_list_requested)
	net.friend_requested.connect(request)
	net.answered.connect(answer)
	net.removal_requested.connect(remove)
	net.whisper_requested.connect(whisper)


## The peer's list: friends with where they are, and the requests in both directions.
func send_list(peer_id: int) -> void:
	var me := login.account_of(peer_id)
	if me == 0:
		return
	var friends: Array[Dictionary] = []
	for row in accounts.friends_of(me):
		var peer := login.peer_of(int(row.player_id))
		var code: String = room_of.call(peer) if peer != 0 else ""
		var friend := {"id": int(row.player_id), "name": str(row.name), "online": peer != 0,
				"room": "" if code.is_empty() else (PUBLIC_ROOM if RoomRules.is_public(code) else PRIVATE_ROOM),
				"here": not code.is_empty() and code == room_of.call(peer_id),
				"peer": peer if not code.is_empty() and code == room_of.call(peer_id) else 0}
		if peer != 0 and busy_for_invite.call(peer_id, peer):
			friend["busy"] = true
		friends.append(friend)
	net.send_friends(peer_id, {"friends": friends, "incoming": _named(accounts.requests_to(me)),
			"outgoing": _named(accounts.requests_from(me)), "blocked": _named(accounts.blocked_by(me))})


## The peer asks for its list (the list pushed after a change does not count against its limit).
func _on_list_requested(peer_id: int) -> void:
	if may_query.call(peer_id):
		send_list(peer_id)


## The peer asks the member of its room called `display_name`. Only a request that is saved spends the request rate; any
## request counts against the shared limit of database requests before the database is read (SEC-M6).
func request(peer_id: int, display_name: String) -> void:
	var me := login.account_of(peer_id)
	if me == 0:
		net.send_refused(peer_id, FriendRules.Refusal.NOT_LOGGED_IN)
		return
	var target := _account_named(peer_id, display_name.strip_edges().to_lower()) \
			if display_name.length() <= ServerLogin.NAME_RECEIVED_MAX else 0
	var reason := FriendRules.Refusal.UNKNOWN_PLAYER
	if target != 0 and not may_query.call(peer_id):
		reason = FriendRules.Refusal.TOO_FAST
	elif target != 0 and (bool(blocked.call(me, target)) or bool(banned.call(peer_id))):
		reason = FriendRules.Refusal.BLOCKED
	elif target != 0:
		var row := accounts.friendship(me, target)
		reason = FriendRules.check_request(target == me, int(row.status) if not row.is_empty() else -1,
				accounts.friends_of(me).size(), accounts.friends_of(target).size(),
				accounts.requests_from(me).size(), accounts.requests_to(target).size())
		if reason == FriendRules.Refusal.NONE and float(uptime.call()) - _declined.get(_pair(me, target), -INF) < FriendRules.DECLINE_COOLDOWN:
			reason = FriendRules.Refusal.DECLINED_RECENTLY
		if reason == FriendRules.Refusal.NONE and float(uptime.call()) - _withdrawn.get(_pair(me, target), -INF) < FriendRules.WITHDRAW_COOLDOWN:
			reason = FriendRules.Refusal.TOO_FAST
		if reason == FriendRules.Refusal.NONE and not _limit.allow(me, float(uptime.call())):
			reason = FriendRules.Refusal.TOO_FAST
		if reason == FriendRules.Refusal.NONE and not accounts.add_friend_request(me, target, int(clock.call())):
			reason = FriendRules.Refusal.ALREADY_ASKED
	if reason != FriendRules.Refusal.NONE:
		net.send_refused(peer_id, reason)
		return
	_push(me)
	_push(target)
	_tell(target, "asked", str(name_of.call(peer_id)))


## The peer accepts or declines the request of account `from`.
func answer(peer_id: int, from: int, accept: bool) -> void:
	var me := login.account_of(peer_id)
	var row := accounts.friendship(from, me) if me != 0 else {}
	if row.is_empty() or int(row.user_a) != from or int(row.status) != AccountStore.FRIEND_PENDING:
		net.send_refused(peer_id, FriendRules.Refusal.NO_REQUEST if me != 0 else FriendRules.Refusal.NOT_LOGGED_IN)
		return
	if accept:
		if accounts.friends_of(me).size() >= FriendRules.MAX_FRIENDS or accounts.friends_of(from).size() >= FriendRules.MAX_FRIENDS:
			net.send_refused(peer_id, FriendRules.Refusal.FULL)
			return
		accounts.accept_friend(from, me)
		_tell(from, "accepted", str(name_of.call(peer_id)))
	else:
		accounts.remove_friendship(from, me)
		var now := float(uptime.call())
		for pair: String in _declined.keys():
			if now - _declined[pair] >= FriendRules.DECLINE_COOLDOWN:
				_declined.erase(pair)
		_declined[_pair(from, me)] = now
	_push(me)
	_push(from)


## The peer removes a friend, or takes back the request it sent to `other`.
func remove(peer_id: int, other: int) -> void:
	var me := login.account_of(peer_id)
	var row := accounts.friendship(me, other) if me != 0 else {}
	# A request someone else sent is answered (answer), not removed.
	if row.is_empty() or (int(row.status) == AccountStore.FRIEND_PENDING and int(row.user_a) != me):
		net.send_refused(peer_id, FriendRules.Refusal.NO_REQUEST if me != 0 else FriendRules.Refusal.NOT_LOGGED_IN)
		return
	if int(row.status) == AccountStore.FRIEND_PENDING:
		var now := float(uptime.call())
		for pair: String in _withdrawn.keys():
			if now - _withdrawn[pair] >= FriendRules.WITHDRAW_COOLDOWN:
				_withdrawn.erase(pair)
		_withdrawn[_pair(me, other)] = now
	accounts.remove_friendship(me, other)
	_push(me)
	_push(other)


## The peer sends `text` to its friend `other` as its message `id`. A message sent again after its answer was lost
## (PD-097) is confirmed again, not delivered twice.
## A text too long, or over the chat rate, is refused before the database is read (SEC-H1, SEC-M6).
func whisper(peer_id: int, other: int, text: String, id: int) -> void:
	var me := login.account_of(peer_id)
	var now := float(uptime.call())
	if text.length() > ServerChat.RECEIVED_MAX:
		net.send_whisper(peer_id, NetFriends.WHISPER_REFUSED, other, "", ChatRules.refusal_text(ChatRules.Refusal.TOO_LONG), id)
		return
	if me != 0 and str(already_sent.call(peer_id, id, now)).is_empty() and not can_send.call(peer_id, now):
		net.send_whisper(peer_id, NetFriends.WHISPER_REFUSED, other, "", ChatRules.refusal_text(ChatRules.Refusal.TOO_FAST), id)
		return
	var row := accounts.friendship(me, other) if me != 0 else {}
	var target := login.peer_of(other)
	if row.is_empty() or int(row.status) != AccountStore.FRIEND_ACCEPTED or bool(blocked.call(me, other)):
		net.send_whisper(peer_id, NetFriends.WHISPER_REFUSED, other, "", WHISPER_NOT_FRIENDS, id)
		return
	var sent: String = already_sent.call(peer_id, id, now)
	if not sent.is_empty():
		net.send_whisper(peer_id, NetFriends.WHISPER_OUT, other, _name_of_account(other), sent, id)
		return
	if target == 0:
		net.send_whisper(peer_id, NetFriends.WHISPER_REFUSED, other, "", WHISPER_OFFLINE, id)
		return
	var checked: Dictionary = screen.call(peer_id, text, now, id)
	if checked.has("refusal"):
		net.send_whisper(peer_id, NetFriends.WHISPER_REFUSED, other, "", str(checked.refusal), id)
		return
	_remember_whisper(me, other, str(name_of.call(peer_id)), str(checked.get("said", checked.text)))
	net.send_whisper(target, NetFriends.WHISPER_IN, me, str(name_of.call(peer_id)), str(checked.text), 0)
	net.send_whisper(peer_id, NetFriends.WHISPER_OUT, other, str(name_of.call(target)), str(checked.text), id)


## The latest private messages between two accounts, either way, oldest first: [{at, name, text}] with `text` as it
## was said (before the word filter). Empty when they sent none in the last ModerationRules.WHISPER_KEEP_SECONDS.
func whispers_between(a: int, b: int) -> Array:
	var lines: Array = _whispers.get(_couple(a, b), [])
	if lines.is_empty() or int(clock.call()) - int(lines[-1].at) > ModerationRules.WHISPER_KEEP_SECONDS:
		return []
	return lines.duplicate(true)


func _remember_whisper(from: int, to: int, display_name: String, text: String) -> void:
	var now := int(clock.call())
	# Pairs that have been quiet for longer than the keeping time leave, so memory follows the conversations going on.
	for key: String in _whispers.keys():
		if now - int(_whispers[key][-1].at) > ModerationRules.WHISPER_KEEP_SECONDS:
			_whispers.erase(key)
	var lines: Array = _whispers.get(_couple(from, to), [])
	lines.append({"at": now, "name": display_name, "text": text})
	if lines.size() > ModerationRules.WHISPER_LINES:
		lines.pop_front()
	_whispers[_couple(from, to)] = lines


## A player came online, changed room or went offline: its friends who are online get their lists again.
func presence_changed(account_id: int) -> void:
	for row in accounts.friends_of(account_id):
		_push(int(row.player_id))


## The account of the member of the peer's room with that name (lower case); another member before the peer itself.
func _account_named(peer_id: int, wanted: String) -> int:
	var found := 0
	var code: String = room_of.call(peer_id)
	if code.is_empty() or wanted.is_empty():
		return 0
	for member: int in members.call(code):
		if str(name_of.call(member)).to_lower() == wanted and (found == 0 or member != peer_id):
			found = login.account_of(member)
			if member != peer_id:
				break
	return found


## The name an online account goes by, or "".
func _name_of_account(account_id: int) -> String:
	var peer := login.peer_of(account_id)
	return str(name_of.call(peer)) if peer != 0 else ""


## Sends the account its list again if it is online.
func push(account_id: int) -> void:
	_push(account_id)


func _push(account_id: int) -> void:
	var peer := login.peer_of(account_id)
	if peer != 0:
		send_list(peer)


func _tell(account_id: int, kind: String, display_name: String) -> void:
	var peer := login.peer_of(account_id)
	if peer != 0:
		net.send_event(peer, kind, display_name)


static func _named(rows: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row in rows:
		out.append({"id": int(row.player_id), "name": str(row.name)})
	return out


static func _pair(asker: int, asked: int) -> String:
	return "%d|%d" % [asker, asked]


## The same key for two accounts whichever comes first.
static func _couple(a: int, b: int) -> String:
	return _pair(mini(a, b), maxi(a, b))
