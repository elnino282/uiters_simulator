class_name ServerMeets
extends RefCounted
## Meeting invitations on the server (PD-085, PD-098), split from ServerFriends. A player asks a member of its room to
## come to a place (MeetRules). Every invitation has its own id, the two players, the place and an end: it waits
## WAIT_SECONDS for an answer, at most MAX_WAITING wait for one player, and several never replace each other; only
## asking the same player again replaces the earlier one. Both players are told each state (MeetRules.State), so the
## invited player's guidance starts only once the server took the acceptance. An accepted invitation is kept while the
## invited player walks, so the inviter leaving the room ends the walk. No invitation crosses a block, and a block
## ends those between the two. Nothing is stored.

## An accepted invitation outlives the client's guidance by this much, for its last answer.
const ACCEPTED_SLACK := 10.0


class Meet:
	var id: int
	var from: int
	var to: int
	var from_name: String
	var to_name: String
	var spot: String
	var until: float
	var accepted: bool = false


var net: NetFriends
var login: ServerLogin
## peer → room code; peer → display name (NetServer).
var room_of: Callable
var name_of: Callable
## Whether two accounts have a block between them, either way (PD-084; NetServer sets it).
var blocked: Callable = func(_a: int, _b: int) -> bool: return false
## Whether a peer's account is banned (OPS-02; NetServer sets it): it invites nobody.
var banned: Callable = func(_peer: int) -> bool: return false
## Seconds (tests replace it).
var uptime: Callable = RemotePlayer.now
## One invitation every five seconds per account, two at once.
var _limit := RateLimit.new(0.2, 2.0)
var _meets: Dictionary[int, Meet] = {}
var _next_id: int = 1


func _init(net_friends: NetFriends, server_login: ServerLogin, peer_room: Callable, peer_name: Callable) -> void:
	net = net_friends
	login = server_login
	room_of = peer_room
	name_of = peer_name
	net.meet_requested.connect(ask)
	net.meet_answered.connect(answer)


## The peer asks the member `target` of its room to come to `spot`.
func ask(peer_id: int, target: int, spot: String) -> void:
	var me := login.account_of(peer_id)
	var other := login.account_of(target)
	var code: String = room_of.call(peer_id)
	var earlier: Array[Meet] = []
	var waiting := 0
	for meet: Meet in _meets.values():
		if meet.to == target and meet.from == peer_id:
			earlier.append(meet)
		elif meet.to == target and not meet.accepted:
			waiting += 1
	var reason := FriendRules.Refusal.NONE
	if me == 0 or other == 0 or target == peer_id or code.is_empty() or room_of.call(target) != code \
			or not MeetRules.is_spot(spot):
		reason = FriendRules.Refusal.NOT_HERE
	elif bool(blocked.call(me, other)) or bool(banned.call(peer_id)):
		reason = FriendRules.Refusal.BLOCKED
	elif waiting >= MeetRules.MAX_WAITING:
		reason = FriendRules.Refusal.THEIR_PENDING_FULL
	elif not _limit.allow(me, float(uptime.call())):
		reason = FriendRules.Refusal.TOO_FAST
	if reason != FriendRules.Refusal.NONE:
		net.send_meet(peer_id, {"id": 0, "state": MeetRules.State.REFUSED, "mine": true, "peer": target, "spot": spot,
				"reason": reason})
		return
	for meet in earlier:
		_end(meet, MeetRules.State.REPLACED)
	var meet := Meet.new()
	meet.id = _next_id
	_next_id += 1
	meet.from = peer_id
	meet.to = target
	meet.from_name = str(name_of.call(peer_id))
	meet.to_name = str(name_of.call(target))
	meet.spot = spot
	meet.until = float(uptime.call()) + MeetRules.WAIT_SECONDS
	_meets[meet.id] = meet
	_tell(meet, MeetRules.State.WAITING)


## The invited peer answers invitation `id` (MeetRules.Answer).
func answer(peer_id: int, id: int, how: int) -> void:
	tick()
	var meet: Meet = _meets.get(id)
	if meet == null or meet.to != peer_id:
		if how == MeetRules.Answer.YES:
			net.send_meet(peer_id, {"id": id, "state": MeetRules.State.GONE, "mine": false})
		return
	if meet.accepted:
		if how == MeetRules.Answer.STOP or how == MeetRules.Answer.ARRIVED:
			_meets.erase(id)
			_tell_inviter(meet, MeetRules.State.STOPPED if how == MeetRules.Answer.STOP else MeetRules.State.ARRIVED)
	elif how == MeetRules.Answer.NO:
		_end(meet, MeetRules.State.DECLINED)
	elif how == MeetRules.Answer.YES:
		# One walk at a time: another inviter the player was walking to is told.
		for other: Meet in _meets.values():
			if other.to == peer_id and other.accepted:
				_meets.erase(other.id)
				_tell_inviter(other, MeetRules.State.STOPPED)
		meet.accepted = true
		meet.until = float(uptime.call()) + MeetRules.GUIDE_SECONDS + ACCEPTED_SLACK
		_tell(meet, MeetRules.State.ACCEPTED)


## Ends what ran out: an invitation nobody answered (both are told), or an accepted one whose walk is long over.
func tick() -> void:
	if _meets.is_empty():
		return
	var now := float(uptime.call())
	for meet: Meet in _meets.values():
		if now < meet.until:
			continue
		if meet.accepted:
			_meets.erase(meet.id)
		else:
			_end(meet, MeetRules.State.EXPIRED)


## The peer left its room (or the server): its invitations end, and the other player of each is told why.
func left(peer_id: int) -> void:
	for meet: Meet in _meets.values():
		if meet.from == peer_id:
			_meets.erase(meet.id)
			_tell_invited(meet, MeetRules.State.LEFT)
		elif meet.to == peer_id:
			_meets.erase(meet.id)
			_tell_inviter(meet, MeetRules.State.LEFT)


## A block between the players of two peers (PD-084): their invitations end, on both sides.
func cut(peer_a: int, peer_b: int) -> void:
	for meet: Meet in _meets.values():
		if (meet.from == peer_a and meet.to == peer_b) or (meet.from == peer_b and meet.to == peer_a):
			_end(meet, MeetRules.State.REVOKED)


## Tells the peer that any match invitation it has from `inviter` (ServerMatches) ended with a block.
func revoke_match(peer_id: int, inviter: int) -> void:
	net.send_meet(peer_id, {"id": 0, "state": MeetRules.State.REVOKED, "mine": false, "peer": inviter})


func _end(meet: Meet, state: MeetRules.State) -> void:
	_meets.erase(meet.id)
	_tell(meet, state)


func _tell(meet: Meet, state: MeetRules.State) -> void:
	_tell_inviter(meet, state)
	_tell_invited(meet, state)


func _tell_inviter(meet: Meet, state: MeetRules.State) -> void:
	_send(meet.from, meet, state, true, meet.to, meet.to_name)


func _tell_invited(meet: Meet, state: MeetRules.State) -> void:
	_send(meet.to, meet, state, false, meet.from, meet.from_name)


func _send(peer_id: int, meet: Meet, state: MeetRules.State, mine: bool, other: int, other_name: String) -> void:
	net.send_meet(peer_id, {"id": meet.id, "state": state, "mine": mine, "peer": other, "name": other_name,
			"spot": meet.spot, "left": maxf(meet.until - float(uptime.call()), 0.0)})
