class_name ServerFriends
extends RefCounted
## Friends on the server (G10, PD-058): the only writer of `friendships`. A logged-in player asks a member of its
## room by display name (names are not unique across the server, a room is small); the other accepts or declines;
## either may remove the friendship, and the asker may take a request back. FriendRules sets the limits (50 friends,
## 10 requests waiting each way); requests are rate-limited per account, and a player whose request was declined has
## to wait before asking the same player again. Every change sends the fresh list to both players if they are online. The list says where each
## friend is: offline, or online with its room ("UIT", or a private room without its code). A friend in the same
## room can be invited to play: into the match lobby the player sits in (ServerMatches, with the court), or, without
## a lobby, with a plain notice; both are rate-limited. Meeting invitations (PD-085) go to any room member: the
## player names a place (MeetRules), the member gets a card and answers; the inviter is told "coming" or "busy". No
## invitation crosses a block, and an answer counts only for an invitation still waiting. A private message (P1-4)
## goes to an online friend in any room, checked like room chat (ServerChat.screen); the sender gets its own copy.
## Nothing is stored.

const WHISPER_OFFLINE := "Bạn ấy không còn trực tuyến"
const WHISPER_NOT_FRIENDS := "Chỉ nhắn riêng được với bạn bè"

const PUBLIC_ROOM := "Phòng UIT"
const PRIVATE_ROOM := "Phòng riêng"

var net: NetFriends
var accounts: AccountStore
var login: ServerLogin
var matches: ServerMatches
## peer → room code; room code → members; peer → display name (NetServer).
var room_of: Callable
var members: Callable
var name_of: Callable
## Checks a private message like room chat (ServerChat.screen; NetServer sets it).
var screen: Callable = func(_peer: int, text: String, _now: float, _id: int) -> Dictionary: return {"text": text}
## What the peer already sent as message `id`, or "" (ServerChat.already_sent; NetServer sets it).
var already_sent: Callable = func(_peer: int, _id: int, _now: float) -> String: return ""
## Whether two accounts have a block between them, either way (PD-084; NetServer sets it).
var blocked: Callable = func(_a: int, _b: int) -> bool: return false
## Unix seconds, and seconds for the limits (tests replace them).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
var uptime: Callable = RemotePlayer.now
## One request every three seconds per account, three at once.
var _limit := RateLimit.new(1.0 / 3.0, 3.0)
## Invitations to play without a lobby: one every five seconds per account, two at once (as ServerMatches).
var _invites := RateLimit.new(0.2, 2.0)
## Meeting invitations: one every five seconds per account, two at once.
var _meets := RateLimit.new(0.2, 2.0)
## Invited peer → [inviter peer, uptime the invitation lapses].
var _meet_waiting: Dictionary[int, Array] = {}
## "<asker>|<asked>" → when the asked one declined; the asker waits, the one who declined may still ask.
var _declined: Dictionary[String, float] = {}


func _init(net_friends: NetFriends, store: AccountStore, server_login: ServerLogin, server_matches: ServerMatches,
		peer_room: Callable, room_members: Callable, peer_name: Callable) -> void:
	net = net_friends
	accounts = store
	login = server_login
	matches = server_matches
	room_of = peer_room
	members = room_members
	name_of = peer_name
	net.list_requested.connect(send_list)
	net.friend_requested.connect(request)
	net.answered.connect(answer)
	net.removal_requested.connect(remove)
	net.invite_requested.connect(invite)
	net.meet_requested.connect(meet)
	net.meet_replied.connect(meet_reply)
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
		friends.append({"id": int(row.player_id), "name": str(row.name), "online": peer != 0,
				"room": "" if code.is_empty() else (PUBLIC_ROOM if RoomRules.is_public(code) else PRIVATE_ROOM),
				"here": not code.is_empty() and code == room_of.call(peer_id),
				"peer": peer if not code.is_empty() and code == room_of.call(peer_id) else 0})
	net.send_friends(peer_id, {"friends": friends, "incoming": _named(accounts.requests_to(me)),
			"outgoing": _named(accounts.requests_from(me)), "blocked": _named(accounts.blocked_by(me))})


## The peer asks the member of its room called `display_name`.
func request(peer_id: int, display_name: String) -> void:
	var me := login.account_of(peer_id)
	if me == 0:
		net.send_refused(peer_id, FriendRules.Refusal.NOT_LOGGED_IN)
		return
	var target := _account_named(peer_id, display_name.strip_edges().to_lower())
	var reason := FriendRules.Refusal.UNKNOWN_PLAYER
	if target != 0 and bool(blocked.call(me, target)):
		reason = FriendRules.Refusal.BLOCKED
	elif target != 0:
		var row := accounts.friendship(me, target)
		reason = FriendRules.check_request(target == me, int(row.status) if not row.is_empty() else -1,
				accounts.friends_of(me).size(), accounts.friends_of(target).size(),
				accounts.requests_from(me).size(), accounts.requests_to(target).size())
		if reason == FriendRules.Refusal.NONE and float(uptime.call()) - _declined.get(_pair(me, target), -INF) < FriendRules.DECLINE_COOLDOWN:
			reason = FriendRules.Refusal.DECLINED_RECENTLY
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
	accounts.remove_friendship(me, other)
	_push(me)
	_push(other)


## The peer invites the friend `other`, who must be in the same room, to play: from a match lobby the friend gets
## the lobby's invitation (court and kind); otherwise a "play" notice with the peer's name.
func invite(peer_id: int, other: int) -> void:
	var me := login.account_of(peer_id)
	var row := accounts.friendship(me, other) if me != 0 else {}
	var target := login.peer_of(other)
	var code: String = room_of.call(peer_id)
	if row.is_empty() or int(row.status) != AccountStore.FRIEND_ACCEPTED or target == 0 or code.is_empty() \
			or room_of.call(target) != code:
		net.send_refused(peer_id, FriendRules.Refusal.NOT_HERE)
		return
	var lobby := matches.match_of(peer_id)
	if lobby != null and lobby.phase == ServerMatch.Phase.LOBBY:
		matches.invite(peer_id, target, code)
	elif _invites.allow(me, float(uptime.call())):
		net.send_event(target, "play", str(name_of.call(peer_id)))
	else:
		net.send_refused(peer_id, FriendRules.Refusal.TOO_FAST)


## The peer asks the member `target` of its room to come to `spot`.
func meet(peer_id: int, target: int, spot: String) -> void:
	var me := login.account_of(peer_id)
	var other := login.account_of(target)
	var code: String = room_of.call(peer_id)
	if me == 0 or other == 0 or target == peer_id or code.is_empty() or room_of.call(target) != code \
			or not MeetRules.is_spot(spot):
		net.send_refused(peer_id, FriendRules.Refusal.NOT_HERE)
		return
	if bool(blocked.call(me, other)):
		net.send_refused(peer_id, FriendRules.Refusal.BLOCKED)
		return
	if not _meets.allow(me, float(uptime.call())):
		net.send_refused(peer_id, FriendRules.Refusal.TOO_FAST)
		return
	_meet_waiting[target] = [peer_id, float(uptime.call()) + MeetRules.ANSWER_SECONDS + 5.0]
	net.send_meet(target, peer_id, str(name_of.call(peer_id)), spot)


## The peer answers the meeting invitation `inviter` sent it.
func meet_reply(peer_id: int, inviter: int, accept: bool) -> void:
	var waiting: Array = _meet_waiting.get(peer_id, [])
	if waiting.is_empty() or int(waiting[0]) != inviter or float(uptime.call()) > float(waiting[1]):
		return
	_meet_waiting.erase(peer_id)
	if room_of.call(inviter) == room_of.call(peer_id):
		net.send_event(inviter, "coming" if accept else "busy", str(name_of.call(peer_id)))


## The peer sends `text` to its friend `other` as its message `id`. A message sent again after its answer was lost
## (PD-097) is confirmed again, not delivered twice.
func whisper(peer_id: int, other: int, text: String, id: int) -> void:
	var me := login.account_of(peer_id)
	var row := accounts.friendship(me, other) if me != 0 else {}
	var target := login.peer_of(other)
	if row.is_empty() or int(row.status) != AccountStore.FRIEND_ACCEPTED or bool(blocked.call(me, other)):
		net.send_whisper(peer_id, NetFriends.WHISPER_REFUSED, other, "", WHISPER_NOT_FRIENDS, id)
		return
	var sent: String = already_sent.call(peer_id, id, float(uptime.call()))
	if not sent.is_empty():
		net.send_whisper(peer_id, NetFriends.WHISPER_OUT, other, _name_of_account(other), sent, id)
		return
	if target == 0:
		net.send_whisper(peer_id, NetFriends.WHISPER_REFUSED, other, "", WHISPER_OFFLINE, id)
		return
	var checked: Dictionary = screen.call(peer_id, text, float(uptime.call()), id)
	if checked.has("refusal"):
		net.send_whisper(peer_id, NetFriends.WHISPER_REFUSED, other, "", str(checked.refusal), id)
		return
	net.send_whisper(target, NetFriends.WHISPER_IN, me, str(name_of.call(peer_id)), str(checked.text), 0)
	net.send_whisper(peer_id, NetFriends.WHISPER_OUT, other, str(name_of.call(target)), str(checked.text), id)


## A peer that left has no invitation waiting.
func forget(peer_id: int) -> void:
	_meet_waiting.erase(peer_id)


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
