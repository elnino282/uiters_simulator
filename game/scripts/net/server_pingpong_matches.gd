class_name ServerPingpongMatches
extends RefCounted
## PD-114. The table belongs to the host's room. Only its two peers receive state.
signal match_saved(match_id: int, players: Array)

const A = NetPingpong.Action
const GAME := "pingpong"
const MODE := "friend_1v1"
const EXPIRED := "Mã trận không còn hiệu lực"
const BUSY := "Bạn đang ở một trận khác"
const WAIT := 300
const VOTE := 60

class Table:
	var room: String
	var court: String
	var code: String
	var expires: int
	var peers: Array[int] = []
	var ids: Array[int] = []
	var names: Array[String] = []
	var looks: Array[String] = []
	var ready: Array[bool] = [false, false]
	var invitations: Dictionary[int, int] = {}
	var play: PingpongServerMatch
	var started: int
	var ended := false

var channel: NetPingpong
var login: ServerLogin
var accounts: AccountStore
var scores: ServerScores
var room_of: Callable
var name_of: Callable
var blocked: Callable
var banned: Callable
var occupied: Callable
var paused := false
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
var _limit := RateLimit.new(1.0, 8.0)
var _invites := RateLimit.new(0.25, 3.0)
var _tables: Array[Table] = []
var _codes: Dictionary[String, Table] = {}
var _by_peer: Dictionary[int, Table] = {}
var _round := 0
var _busy: Dictionary[int, bool] = {}
var _checked_at := 0


func _init(net: NetPingpong, auth: ServerLogin, store: AccountStore, places: ServerScores,
		room: Callable, display_name: Callable) -> void:
	channel = net
	login = auth
	accounts = store
	scores = places
	room_of = room
	name_of = display_name
	channel.requested.connect(request)
	channel.moved.connect(input)


func match_of(peer: int) -> Table:
	return _by_peer.get(peer)


## The client can opt out while playing locally. An occupied server seat always wins.
func is_busy(peer: int) -> bool:
	return _busy.has(peer) or match_of(peer) != null or occupied.call(peer)


func busy_for_invite(host: int, peer: int) -> bool:
	var t := match_of(host)
	return t != null and t.play == null and t.peers.size() == 1 and (str(room_of.call(peer)).is_empty() or is_busy(peer))


func playing() -> int:
	var count := 0
	for t in _tables:
		if t.play != null and not t.ended:
			count += 1
	return count


func _notice(peer: int, text: String) -> void:
	channel.deliver(peer, &"notice", {"text": text})


func request(peer: int, action: int, value: String, target: int) -> void:
	var account := login.account_of(peer)
	if account == 0 or str(room_of.call(peer)).is_empty():
		return
	if action == A.BUSY:
		if target == 0:
			_busy.erase(peer)
		elif not _busy.has(peer):
			_busy[peer] = true
			_withdraw_incoming(peer, "busy")
		return
	if action == A.DECLINE:
		var table: Table = _codes.get(value)
		if table != null and table.invitations.get(peer, 0) > int(clock.call()):
			_end_invite(table, peer, "declined")
		return
	if action == A.LEAVE:
		peer_left(peer, false)
		return
	if not _limit.allow(account, RemotePlayer.now()):
		_notice(peer, "Thao tác quá nhanh. Chờ một chút nhé.")
		return
	var t := match_of(peer)
	var now := int(clock.call())
	if t != null and (t.play == null or t.ended) and t.expires <= now:
		_close(t, EXPIRED)
		return
	if paused and action in [A.CREATE, A.JOIN, A.ACCEPT, A.START, A.REMATCH]:
		_notice(peer, "Máy chủ sắp bảo trì")
		return
	if action in [A.CREATE, A.JOIN, A.ACCEPT]:
		if t != null or occupied.call(peer) or _held(account):
			_notice(peer, BUSY)
		elif action == A.CREATE:
			_create(peer, value)
		else:
			_join(peer, value, action == A.ACCEPT)
		return
	if t == null:
		return
	var seat := t.peers.find(peer)
	if t.ended:
		if blocked.call(t.peers[0], t.peers[1]):
			_close(t, "Không thể đấu lại")
		elif action == A.REMATCH:
			t.ready[seat] = true
			if t.ready.all(func(on: bool) -> bool: return on):
				_start(t, 1 - t.play.game.first_server)
			else:
				_notice(peer, "Đã đề nghị đấu lại · Chờ đối thủ")
				_notice(t.peers[1 - seat], "Đối thủ muốn đấu lại")
		return
	if t.play != null:
		return
	if action == A.READY:
		t.ready[seat] = target == 1
	elif seat != 0:
		return
	elif action == A.CANCEL and value == t.code:
		_end_invite(t, login.peer_of(target), "cancelled")
		return
	elif action == A.INVITE and t.peers.size() == 1:
		_invite(t, target)
		return
	elif action == A.KICK and t.peers.size() == 2:
		_remove_guest(t, "Chủ trận đã mời bạn ra")
		_rotate(t)
	elif action == A.ROTATE:
		_rotate(t)
	elif action == A.START and t.peers.size() == 2 and t.ready[0] and t.ready[1]:
		if blocked.call(peer, t.peers[1]):
			_close(t, EXPIRED)
		else:
			_start(t, 0)
		return
	else:
		return
	_lobby(t)


## A queued request on a replacement connection can precede its room-ready message.
func _held(account: int) -> bool:
	for t in _tables:
		if account in t.ids:
			return true
	return false


func _create(peer: int, court: String) -> void:
	var node := scores._node(peer)
	if node == null or not PingpongScoreGame.PLACES.is_at_level(StringName(court), node.level_id, node.net_position):
		_notice(peer, "Hãy tới bàn bóng bàn ở Tòa A tầng 2")
		return
	for other in _tables:
		if other.court == court and other.room == room_of.call(peer):
			_notice(peer, "Bàn đang có người chơi")
			return
	var t := Table.new()
	t.room = room_of.call(peer)
	t.court = court
	_tables.append(t)
	_rotate(t)
	_sit(t, peer)


func _join(peer: int, raw: String, invited: bool) -> void:
	var code := RoomRules.normalize_code(raw)
	var t: Table = _codes.get(code)
	var now := int(clock.call())
	if t == null or now >= t.expires or (invited and t.invitations.get(peer, 0) <= now):
		_notice(peer, EXPIRED)
	elif blocked.call(peer, t.peers[0]) or login.account_of(peer) in t.ids:
		_notice(peer, "Không thể vào trận này")
	elif t.peers.size() >= 2:
		_notice(peer, "Trận đã đủ hai người")
	else:
		_revoke(t)
		_sit(t, peer)


func _sit(t: Table, peer: int) -> void:
	t.peers.append(peer)
	t.ids.append(login.account_of(peer))
	t.names.append(name_of.call(peer))
	t.looks.append(login.avatar_of(peer))
	_by_peer[peer] = t
	_withdraw_incoming(peer, "busy")
	_lobby(t)


func _lobby(t: Table) -> void:
	for seat in t.peers.size():
		channel.deliver(t.peers[seat], &"lobby", {"seat": seat, "code": t.code, "court": t.court,
				"names": t.names, "ready": t.ready, "seconds": t.expires - int(clock.call())})


func _invite(t: Table, account: int) -> void:
	var host := t.peers[0]
	var peer := login.peer_of(account)
	if not _invites.allow(t.ids[0], RemotePlayer.now()) or peer == 0 or peer == host or banned.call(host) \
			or blocked.call(host, peer) or str(room_of.call(peer)).is_empty() \
			or int(accounts.friendship(t.ids[0], account).get("status", -1)) != AccountStore.FRIEND_ACCEPTED:
		_notice(host, "Chưa thể gửi lời mời")
		return
	if is_busy(peer):
		_status(t, peer, "busy")
		return
	if t.invitations.has(peer):
		_status(t, peer, "pending")
		return
	var now := int(clock.call())
	t.invitations[peer] = mini(now + 120, t.expires)
	channel.deliver(peer, &"invite", {"from": host, "name": t.names[0], "code": t.code, "seconds": t.invitations[peer] - now})
	_status(t, peer, "pending")


func _status(t: Table, peer: int, status: String) -> void:
	channel.deliver(t.peers[0], &"invite_status", {"code": t.code, "id": login.account_of(peer),
			"name": name_of.call(peer), "status": status})


func _end_invite(t: Table, peer: int, status: String) -> void:
	if not t.invitations.erase(peer):
		return
	_status(t, peer, status)
	if status != "offline":
		channel.deliver(peer, &"revoke", {"code": t.code})


func _withdraw_incoming(peer: int, status: String) -> void:
	for t in _tables:
		_end_invite(t, peer, status)


func _revoke(t: Table) -> void:
	for peer in t.invitations:
		channel.deliver(peer, &"revoke", {"code": t.code})
	t.invitations.clear()


func cut(a: int, b: int) -> void:
	var t := match_of(a)
	if t == null:
		return
	_end_invite(t, b, "cancelled")
	if b in t.peers and (t.play == null or t.ended):
		_close(t, EXPIRED)


func _rotate(t: Table) -> void:
	_revoke(t)
	var code := RoomRules.new_code(_codes)
	_codes.erase(t.code)
	_codes[code] = t
	t.code = code
	t.expires = int(clock.call()) + WAIT
	t.ready = [false, false]


func _start(t: Table, first: int) -> void:
	_revoke(t)
	_codes.erase(t.code)
	t.code = ""
	_round += 1
	t.play = PingpongServerMatch.new(_round, first)
	t.started = int(clock.call())
	t.ended = false
	t.ready = [false, false]
	_begin(t, false)


func _begin(t: Table, resumed: bool) -> void:
	for i in 2:
		if t.peers[i] != 0:
			channel.deliver(t.peers[i], &"start", {"seat": i, "court": t.court, "names": t.names, "looks": t.looks,
					"resumed": resumed, "snapshot": t.play.snapshot(i)})


func input(peer: int, id: int, seq: int, tick_no: int, paddle: int) -> void:
	var t := match_of(peer)
	if t != null and t.play != null and t.play.round_id == id and not t.ended:
		t.play.input(t.peers.find(peer), seq, tick_no, paddle)


func tick() -> void:
	if _tables.is_empty():
		return
	var now := int(clock.call())
	var check_invitations := _checked_at != now
	_checked_at = now
	for t: Table in _tables.duplicate():
		if t.play == null or t.ended:
			if t.expires <= now:
				_close(t, "Đã hết thời gian đấu lại" if t.ended else EXPIRED)
			elif check_invitations:
				for peer: int in t.invitations.keys():
					if t.invitations[peer] <= now:
						_end_invite(t, peer, "expired")
					elif is_busy(peer):
						_end_invite(t, peer, "busy")
			continue
		t.play.step()
		if t.play.cancelled:
			_close(t, "")
		elif t.play.game.is_over():
			_finish(t)
		elif t.play.snapshot_due:
			for i in 2:
				if t.peers[i] != 0:
					channel.deliver(t.peers[i], &"snapshot", t.play.snapshot(i))


func peer_left(peer: int, dropped: bool) -> void:
	_busy.erase(peer)
	_withdraw_incoming(peer, "offline")
	var t := match_of(peer)
	if t == null:
		return
	if t.ended or (t.play == null and peer == t.peers[0]):
		_by_peer.erase(peer)
		t.peers[t.peers.find(peer)] = 0
		_close(t, "Đối thủ đã rời bàn")
	elif t.play == null:
		_remove_guest(t, "")
		_lobby(t)
	else:
		var seat := t.peers.find(peer)
		_by_peer.erase(peer)
		t.peers[seat] = 0
		if dropped:
			t.play.drop(seat)
		else:
			t.play.forfeit(seat, "Đối thủ đã rời trận")
			_finish(t)


func member_ready(peer: int, account: int) -> void:
	for t in _tables:
		var seat := t.ids.find(account)
		if seat >= 0 and t.play != null and not t.ended and t.peers[seat] == 0:
			t.peers[seat] = peer
			_by_peer[peer] = t
			t.play.resume(seat)
			_begin(t, true)
			return


func _remove_guest(t: Table, reason: String) -> void:
	var guest: int = t.peers.pop_back()
	_by_peer.erase(guest)
	t.ids.pop_back()
	t.names.pop_back()
	t.looks.pop_back()
	t.ready = [false, false]
	if not reason.is_empty():
		channel.deliver(guest, &"closed", {"text": reason})


func _close(t: Table, reason: String) -> void:
	_revoke(t)
	_codes.erase(t.code)
	_tables.erase(t)
	for peer in t.peers:
		if peer != 0:
			_by_peer.erase(peer)
			if not reason.is_empty():
				channel.deliver(peer, &"closed", {"text": reason})


func _finish(t: Table) -> void:
	t.ended = true
	t.expires = int(clock.call()) + VOTE
	var game := t.play.game
	var rows: Array[Dictionary] = []
	var players: Array = []
	for i in 2:
		var won := i == game.winner
		rows.append({"player_id": t.ids[i], "team": i, "seat": i, "left": t.peers[i] == 0,
				"rating_before": 0, "rating_after": 0, "won": won})
		players.append({"peer_id": t.peers[i], "account_id": t.ids[i], "won": won})
	var saved := accounts.record_match({"game": GAME, "mode": MODE, "room": t.room, "court": t.court,
			"score_a": game.score[0], "score_b": game.score[1], "winner": game.winner, "rated": false,
			"started_at": t.started, "ended_at": int(clock.call())}, rows)
	var rematch: bool = not t.peers.has(0) and not blocked.call(t.peers[0], t.peers[1])
	for i in 2:
		if t.peers[i] != 0:
			channel.deliver(t.peers[i], &"end", {"winner": game.winner, "score": game.score, "stats": game.stats,
					"saved": saved > 0, "rematch": rematch, "reason": t.play.ending, "seconds": game.tick / 60.0})
	if saved > 0:
		match_saved.emit(saved, players)
	if not rematch:
		_close(t, "")
