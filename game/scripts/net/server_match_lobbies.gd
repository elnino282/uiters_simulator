class_name ServerMatchLobbies
extends RefCounted
## PD-115. The table belongs to the host's room. Only seated peers receive state.
## A shared link lives as long as its table (PX-26): inviting a friend means leaving the tab, so a private table waits
## HOLD seconds, and a seat whose player hid the tab or lost the connection is held as long (`away`). The other seat may
## play the computer meanwhile; the player who returns gets the seat back on any connection of the account. An absent
## host's table does not keep the court from the others in the room. The link of a table that is gone still says whose it
## was, for REMEMBER seconds, so the friend can be asked again.
signal match_saved(match_id: int, players: Array, reward_game: String)

const A = NetMatchLobby.Action
const PLACES := {NetMatchLobby.FOOTBALL: NpcMatchScoreGame.FOOTBALL,
		NetMatchLobby.PP: PingpongScoreGame.GAME, NetMatchLobby.POOL: PoolScoreGame.GAME,
		NetMatchLobby.BADMINTON: BadmintonScoreGame.GAME, NetMatchLobby.BASKETBALL: ShootoutRules.GAME_ID}
const MODE := "friend_1v1"
const EXPIRED := "Mã trận không còn hiệu lực"
const BUSY := "Bạn đang ở một trận khác"
const WAIT := 300
## A private table waits this long for its players, counted again when one steps away.
const HOLD := 600
## How long, and for how many tables, the link of a table that is gone tells whose it was.
const REMEMBER := 86400
const REMEMBER_MAX := 200
const VOTE := 60

class Table:
	var game: String
	var ranked := false
	var local := false
	var round_id := 0
	var first := 0
	var pair: ServerCourtPair
	var fives: FivesServerMatch
	var room: String
	var court: String
	var code: String
	var expires: int
	var peers: Array[int] = []
	var ids: Array[int] = []
	var names: Array[String] = []
	var looks: Array[String] = []
	var ready: Array[bool] = [false, false]
	## Seats whose player hid the tab, or whose connection dropped (then its peer is 0).
	var away: Array[bool] = [false, false]
	var invitations: Dictionary[int, int] = {}
	var play: PingpongServerMatch
	var started: int
	var ended := false

var send_team: Callable
var channel: NetMatchLobby
var login: ServerLogin
var accounts: AccountStore
var scores: ServerScores
var room_of: Callable
var name_of: Callable
## (account_a, account_b) -> bool
var blocked: Callable
var banned: Callable
var occupied: Callable
var court_busy: Callable
var may_query: Callable
var paused := false
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
var _limit := RateLimit.new(1.0, 8.0)
var _invites := RateLimit.new(0.25, 3.0)
var _tables: Array[Table] = []
var _codes: Dictionary[String, Table] = {}
## Codes whose table is gone → {account, game, at}, the oldest first.
var _gone: Dictionary[String, Dictionary] = {}
var _by_peer: Dictionary[int, Table] = {}
var _round := 0
var _busy: Dictionary[int, bool] = {}
var _checked_at := 0


func _init(net: NetMatchLobby, auth: ServerLogin, store: AccountStore, places: ServerScores,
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
	return t != null and not t.local and t.round_id == 0 and t.peers.size() < t.ready.size() and (str(room_of.call(peer)).is_empty() or is_busy(peer))


func playing() -> int:
	var count := 0
	for t in _tables:
		if t.round_id != 0 and not t.ended:
			count += 1
	return count


func _notice(peer: int, text: String) -> void:
	channel.deliver(peer, &"notice", {"text": text})


func request(peer: int, action: int, value: String, target: int, game: String) -> void:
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
	if t != null and (t.round_id == 0 or t.ended) and t.expires <= now:
		_close(t, EXPIRED)
		return
	if action == A.BOARD:
		if may_query.call(peer):
			channel.deliver(peer, &"board", ServerRatings.board(accounts, account, game).merged({"game": game}))
		else:
			_notice(peer, "Chờ một chút rồi thử lại")
		return
	if paused and action in [A.CREATE, A.LOCAL, A.RANKED, A.JOIN, A.ACCEPT, A.START, A.REMATCH]:
		_notice(peer, "Máy chủ sắp bảo trì")
		return
	if action in [A.CREATE, A.LOCAL, A.RANKED, A.JOIN, A.ACCEPT]:
		if t != null and action == A.JOIN and not t.code.is_empty() and RoomRules.normalize_code(value) == t.code:
			_lobby(t)  # the link of the table it sits at
		elif t != null or occupied.call(peer) or held(account):
			_notice(peer, BUSY)
		elif action in [A.CREATE, A.LOCAL, A.RANKED]:
			_open(peer, game, value, action, action == A.CREATE and game == NetMatchLobby.FOOTBALL and target == FivesRules.SEATS)
		else:
			_join(peer, value, action == A.ACCEPT)
		return
	if t == null or t.fives != null:
		return
	var seat := t.peers.find(peer)
	if t.ended:
		if blocked.call(t.ids[0], t.ids[1]):
			_close(t, "Không thể đấu lại")
		elif action == A.REMATCH:
			t.ready[seat] = true
			if t.ready.all(func(on: bool) -> bool: return on):
				_start(t, 1 - t.first)
			else:
				_notice(peer, "Đã đề nghị đấu lại · Chờ đối thủ")
				_notice(t.peers[1 - seat], "Đối thủ muốn đấu lại")
		return
	if t.round_id != 0:
		return
	if action == A.READY:
		t.ready[seat] = target == 1
	elif action == A.AWAY:
		if t.local:
			return
		_step_away(t, seat, target == 1)
	elif seat != 0:
		return
	elif t.local and action != A.START:
		return
	elif action == A.CANCEL and value == t.code:
		_end_invite(t, login.peer_of(target), "cancelled")
		return
	elif action == A.INVITE and t.peers.size() < t.ready.size():
		_invite(t, target)
		return
	elif action == A.START and t.ready.size() == FivesRules.SEATS:
		if t.peers.size() == FivesRules.SEATS and true not in t.away and false not in t.ready:
			for i in t.ids.size():
				for j in i:
					if blocked.call(t.ids[i], t.ids[j]):
						_close(t, "Không thể ghép đội")
						return
			_start(t, 0)
		return
	elif action == A.KICK and t.ready.size() == 2 and t.peers.size() == 2:
		_remove_guest(t, "Chủ trận đã mời bạn ra")
		_rotate(t)
	elif action == A.ROTATE:
		_rotate(t)
	elif action == A.START and t.peers.size() == 2 and t.ready[1] and not t.away[1] and (t.ready[0] or not t.local):
		# In a private game the host's Bắt đầu is also its Sẵn sàng.
		if blocked.call(t.ids[0], t.ids[1]):
			_close(t, EXPIRED)
		else:
			_start(t, 0)
		return
	else:
		return
	_lobby(t)


## A queued request on a replacement connection can precede its room-ready message.
func held(account: int) -> bool:
	for t in _tables:
		if account in t.ids:
			return true
	return false


## The table that has the court; one waiting for an absent host leaves it to the others.
func at(game: String, room: String, court: String) -> Table:
	for t in _tables:
		if t.room == room and t.court == court and t.game == game and not (t.round_id == 0 and t.away[0]):
			return t
	return null


func _near(peer: int, game: String, court: String) -> bool:
	var node := scores._node(peer)
	return node != null and scores.games[PLACES[game]].is_at(node, court)


func _open(peer: int, game: String, court: String, action: int, team: bool) -> void:
	if not _near(peer, game, court):
		_notice(peer, "Hãy tới đúng sân hoặc bàn để chơi")
		return
	# Basketball's existing court flow already runs its ranked games.
	var ranked := action == A.RANKED
	var local := action != A.CREATE
	if ranked and game == NetMatchLobby.BASKETBALL:
		_notice(peer, "Chọn đấu tại sân bóng rổ để tính Elo")
		return
	var room: String = room_of.call(peer)
	var t := at(game, room, court)
	var now := int(clock.call())
	if t != null and (t.ended or t.round_id == 0) and t.expires <= now:
		_close(t, EXPIRED)
		t = null
	if t != null or court_busy.call(game, room, court):
		if t != null and t.fives == null and local and t.local and t.ranked == ranked and t.round_id == 0 and t.peers.size() == 1 \
				and not blocked.call(login.account_of(peer), t.ids[0]):
			_sit(t, peer)
		else:
			_notice(peer, "Sân hoặc bàn này đang bận")
		return
	t = Table.new()
	t.game = game
	if team:
		t.ready.resize(FivesRules.SEATS)
		t.away.resize(FivesRules.SEATS)
	t.ranked = ranked
	t.local = local
	t.room = room
	t.court = court
	_tables.append(t)
	if local:
		t.expires = now + WAIT
	else:
		_rotate(t)
	_sit(t, peer)


func _join(peer: int, raw: String, invited: bool) -> void:
	var code := RoomRules.normalize_code(raw)
	var t: Table = _codes.get(code)
	var now := int(clock.call())
	if t != null and now >= t.expires:
		_close(t, EXPIRED)
		t = null
	if t == null and _tell_gone(peer, code):
		return
	if t == null or (invited and t.invitations.get(peer, 0) <= now):
		_notice(peer, EXPIRED)
	elif t.ids.any(func(id: int) -> bool: return blocked.call(login.account_of(peer), id)) or login.account_of(peer) in t.ids:
		_notice(peer, "Không thể vào trận này")
	elif t.peers.size() >= t.ready.size():
		_notice(peer, "Trận đã đủ bốn người" if t.ready.size() == 4 else "Trận đã đủ hai người")
	else:
		if t.peers.size() + 1 == t.ready.size():
			_revoke(t)
		else:
			t.invitations.erase(peer)
		_sit(t, peer)


func _sit(t: Table, peer: int) -> void:
	t.peers.append(peer)
	t.ids.append(login.account_of(peer))
	t.names.append(name_of.call(peer))
	t.looks.append(login.avatar_of(peer))
	_by_peer[peer] = t
	if not t.local and (t.peers.size() > 1 or t.ready.size() == 4):
		t.ready[t.peers.size() - 1] = true  # asked to play by coming in; at the court both say so themselves
	_withdraw_incoming(peer, "busy")
	_lobby(t)


## A seat's player hid the tab or lost the connection (`on`), or is back. The first absence starts the HOLD anew.
func _step_away(t: Table, seat: int, on: bool) -> void:
	if on and not t.away[seat]:
		t.expires = int(clock.call()) + HOLD
	t.away[seat] = on


## A link whose table is gone: tells whose it was, unless one of the two blocked the other. False for an unknown code.
func _tell_gone(peer: int, code: String) -> bool:
	var gone: Dictionary = _gone.get(code, {})
	if gone.is_empty() or int(gone.at) + REMEMBER <= int(clock.call()):
		return false
	var account := login.account_of(peer)
	var host := accounts.player(gone.account)
	if host.is_empty() or account == int(gone.account) or blocked.call(account, gone.account):
		return false
	channel.deliver(peer, &"gone", {"name": host.name, "game": gone.game})
	return true


func _remember(t: Table) -> void:
	if t.code.is_empty():
		return
	_gone.erase(t.code)
	_gone[t.code] = {"account": t.ids[0], "game": t.game, "at": int(clock.call())}
	if _gone.size() > REMEMBER_MAX:
		_gone.erase(_gone.keys()[0])


## `back`: the peer that got its held seat back, whose client opens the lobby page for it.
func _lobby(t: Table, back: int = 0) -> void:
	if t.fives != null:
		t.fives.lobby(t.ready, t.expires - int(clock.call()))
		return
	for seat in t.peers.size():
		if t.peers[seat] == 0:
			continue
		channel.deliver(t.peers[seat], &"lobby", {"game": t.game, "local": t.local, "rated": t.ranked,
				"seat": seat, "code": t.code, "court": t.court,
				"names": t.names, "ready": t.ready, "away": t.away, "resumed": back != 0 and t.peers[seat] == back,
				"seconds": t.expires - int(clock.call())})


func _invite(t: Table, account: int) -> void:
	var host := t.peers[0]
	var peer := login.peer_of(account)
	if not _invites.allow(t.ids[0], RemotePlayer.now()) or peer == 0 or peer == host or banned.call(host) \
			or blocked.call(t.ids[0], account) or str(room_of.call(peer)).is_empty() \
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
	channel.deliver(peer, &"invite", {"game": t.game, "from": host, "name": t.names[0], "code": t.code, "seconds": t.invitations[peer] - now})
	_status(t, peer, "pending")


func _status(t: Table, peer: int, status: String) -> void:
	if t.peers[0] == 0:
		return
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
	if b in t.peers and (t.round_id == 0 or t.ended):
		_close(t, EXPIRED)


func _rotate(t: Table) -> void:
	_revoke(t)
	var code := RoomRules.new_code(_codes)
	_codes.erase(t.code)
	_codes[code] = t
	t.code = code
	t.expires = int(clock.call()) + HOLD
	if t.ready.size() == 2:
		t.ready = [false, t.peers.size() == 2]


func _start(t: Table, first: int) -> void:
	if t.local:
		for peer in t.peers:
			if room_of.call(peer) != t.room or not _near(peer, t.game, t.court):
				_close(t, "Cả hai cần có mặt tại sân hoặc bàn")
				return
	_revoke(t)
	_codes.erase(t.code)
	_remember(t)
	t.code = ""
	_round += 1
	t.round_id = _round
	if t.ready.size() == FivesRules.SEATS:
		t.fives = FivesServerMatch.new(send_team, t.peers, t.names)
		t.fives.start(t.round_id)
		return
	t.first = first
	t.started = int(clock.call())
	t.ended = false
	t.ready = [false, false]
	if t.game == NetMatchLobby.PP:
		t.play = PingpongServerMatch.new(_round, first)
		for seat in 2:
			_begin(t, seat, false)
	else:
		t.pair = ServerCourtPair.new(scores.lobby, room_of, t.game, t.ranked)
		t.pair.finished.connect(_court_finished.bind(t.round_id))
		t.pair.start(t.room, t.court, t.peers, t.ids, t.names, t.looks, t.first, t.round_id)


func _begin(t: Table, seat: int, resumed: bool) -> void:
	if t.peers[seat] != 0:
		channel.deliver(t.peers[seat], &"start", {"seat": seat, "court": t.court, "names": t.names, "looks": t.looks,
				"resumed": resumed, "snapshot": t.play.snapshot(seat)})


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
		if t.round_id == 0 or t.ended:
			if t.expires <= now:
				_close(t, "Đã hết thời gian đấu lại" if t.ended else EXPIRED)
			elif check_invitations and not t.local:
				for peer: int in t.invitations.keys():
					if t.invitations[peer] <= now:
						_end_invite(t, peer, "expired")
					elif is_busy(peer):
						_end_invite(t, peer, "busy")
			continue
		if t.fives != null:
			if t.fives.tick():
				_close(t, "Hết thời gian kết nối lại" if t.peers.has(0) else "")
			continue
		if t.pair != null:
			t.pair.tick()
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
	if not t.local and t.ready.size() == FivesRules.SEATS and t.round_id == 0 and not dropped:
		var index := t.peers.find(peer)
		if index == 0:
			_close(t, "Chủ phòng đã rời trận")
			return
		_by_peer.erase(peer)
		t.peers.remove_at(index)
		t.names.remove_at(index)
		t.ids.remove_at(index)
		t.looks.remove_at(index)
		t.ready.remove_at(index)
		t.ready.append(false)
		t.away.remove_at(index)
		t.away.append(false)
		_lobby(t)
		return
	if t.fives != null:
		var index := t.peers.find(peer)
		_by_peer.erase(peer)
		if t.round_id == 0:
			t.peers.remove_at(index)
			t.names.remove_at(index)
			t.ids.remove_at(index)
			t.looks.remove_at(index)
			t.ready.fill(false)
			if t.peers.is_empty():
				_close(t, "")
			else:
				_lobby(t)
		else:
			t.peers[index] = 0
			if not dropped or t.peers.all(func(p: int) -> bool: return p == 0):
				_close(t, "Có người đã rời trận")
		return
	if t.round_id == 0 and dropped and not t.local:
		_by_peer.erase(peer)
		var held := t.peers.find(peer)
		t.peers[held] = 0
		t.ready[held] = false
		_step_away(t, held, true)
		_lobby(t)
	elif t.ended or (t.round_id == 0 and peer == t.peers[0]):
		_by_peer.erase(peer)
		t.peers[t.peers.find(peer)] = 0
		_close(t, "Đối thủ đã rời bàn")
	elif t.round_id == 0:
		_remove_guest(t, "")
		_lobby(t)
	else:
		var seat := t.peers.find(peer)
		_by_peer.erase(peer)
		t.peers[seat] = 0
		if t.pair != null:
			t.pair.depart(peer, dropped)
		elif dropped:
			t.play.drop(seat)
		else:
			t.play.forfeit(seat, "Đối thủ đã rời trận")
			_finish(t)


func member_ready(peer: int, account: int) -> void:
	for t in _tables:
		var seat := t.ids.find(account)
		if seat >= 0 and not t.ended and t.peers[seat] == 0:
			if t.round_id == 0 and t.expires <= int(clock.call()):
				_close(t, EXPIRED)
				return
			if t.local and t.fives != null and room_of.call(peer) != t.room:
				_close(t, "Có người đã đổi phòng")
				return
			t.peers[seat] = peer
			_by_peer[peer] = t
			if t.fives != null:
				t.fives.resume(seat)
				return
			if t.round_id == 0:
				t.away[seat] = false
				t.ready[seat] = seat == 1 or t.ready.size() == 4
				_lobby(t, peer)
				return
			if t.pair != null:
				if not t.pair.rejoin(peer, account):
					t.peers[seat] = 0
					_by_peer.erase(peer)
				return
			t.play.resume(seat)
			_begin(t, seat, true)
			return


func _remove_guest(t: Table, reason: String) -> void:
	var guest: int = t.peers.pop_back()
	_by_peer.erase(guest)
	t.ids.pop_back()
	t.names.pop_back()
	t.looks.pop_back()
	t.ready = [false, false]
	t.away[1] = false
	if not reason.is_empty():
		channel.deliver(guest, &"closed", {"text": reason})


func _close(t: Table, reason: String) -> void:
	_revoke(t)
	_codes.erase(t.code)
	_remember(t)
	_tables.erase(t)
	if t.fives != null:
		t.fives.finish(reason)
		reason = ""
	for peer in t.peers:
		if peer != 0:
			_by_peer.erase(peer)
			if not reason.is_empty():
				channel.deliver(peer, &"closed", {"text": reason})


func court_input(peer: int, seq: int, tick_no: int, packed: PackedInt32Array, game: String) -> void:
	var t := match_of(peer)
	if t != null and t.game == game and t.fives != null:
		t.fives.input(peer, seq, tick_no, packed)
	elif t != null and t.game == game and t.pair != null and not t.ended:
		t.pair.input(peer, seq, tick_no, packed)


func court_leave(peer: int, game: String) -> void:
	var t := match_of(peer)
	if t != null and t.game == game and (t.pair != null or t.fives != null):
		peer_left(peer, false)


func _court_finished(result: Dictionary, id: int) -> void:
	for t in _tables:
		if t.round_id == id and not t.ended:
			if result.get("cancelled", false):
				_close(t, "Trận đã hủy")
			else:
				_save(t, result)
			return


func _finish(t: Table) -> void:
	var game := t.play.game
	_save(t, {"winner": game.winner, "score": game.score, "stats": game.stats,
			"reason": t.play.ending, "ticks": game.tick})


func _save(t: Table, result: Dictionary) -> void:
	t.ended = true
	var now := int(clock.call())
	t.expires = now + VOTE
	var players: Array[Dictionary] = []
	var rewards: Array = []
	for i in 2:
		var won := i == int(result.winner)
		players.append({"account_id": t.ids[i], "team": i, "seat": i, "left": not won and t.peers[i] == 0})
		rewards.append({"peer_id": t.peers[i], "account_id": t.ids[i], "won": won})
	var saved := ServerRatings.save(accounts, t.game, {"mode": MODE, "room": t.room, "court": t.court,
			"score": result.score, "winner": result.winner, "rated": t.ranked, "players": players}, t.started, now)
	var rematch: bool = not t.peers.has(0) and not blocked.call(t.ids[0], t.ids[1])
	# Only public result fields cross the wire. Never send the room code or account ids.
	var common := {"winner": result.winner, "score": result.score, "stats": result.stats, "mode": MODE,
			"saved": saved.id > 0, "rematch": rematch, "paired": true, "rated": t.ranked, "seconds": result.ticks / 60.0}
	for field: String in ["reason", "ending", "groups", "longest_rally", "forfeit"]:
		if result.has(field):
			common[field] = result[field]
	for i in 2:
		var peer := t.peers[i]
		if peer == 0:
			continue
		var data := common.merged({"my_team": i})
		if saved.id > 0 and t.ranked:
			var account := t.ids[i]
			data.merge({"elo_before": saved.before[account], "elo_after": saved.after[account],
					"board": ServerRatings.board(accounts, account, t.game).board})
		if t.pair != null:
			t.pair.deliver(peer, &"ended", [data])
		else:
			channel.deliver(peer, &"end", data)
	if saved.id > 0:
		match_saved.emit(saved.id, rewards, t.game if t.game == NetMatchLobby.BASKETBALL else PLACES[t.game])
	if not rematch:
		_close(t, "")


## The same-court football button has no private code, rating or rematch vote.
func open_fives(peer: int, court: String, mode: String, room: String, wire: NetMatch) -> void:
	if room_of.call(peer) != room:
		return
	var account := login.account_of(peer)
	if account == 0 or not _limit.allow(account, RemotePlayer.now()):
		return
	if (mode != FivesRules.MODE and not FivesRules.COOP.has(mode)) or paused or held(account) or occupied.call(peer):
		wire.deliver(peer, &"refused", [ServerMatches.Refusal.BUSY])
		return
	if not _near(peer, NetMatchLobby.FOOTBALL, court):
		wire.deliver(peer, &"refused", [ServerMatches.Refusal.NOT_AT_COURT])
		return
	var t := at(NetMatchLobby.FOOTBALL, room, court)
	if t == null:
		t = Table.new()
		t.game = NetMatchLobby.FOOTBALL
		t.local = true
		t.court = court
		t.room = room
		var level: StringName = FivesRules.COOP.get(mode, &"")
		t.fives = FivesServerMatch.new(wire.deliver, t.peers, t.names, level)
		t.ready.resize(t.fives.game.humans)
		t.expires = int(clock.call()) + WAIT
		_tables.append(t)
	elif t.fives == null or (mode == FivesRules.MODE) != t.fives.game.difficulty.is_empty():
		wire.deliver(peer, &"refused", [ServerMatches.Refusal.BUSY])
		return
	elif t.peers.size() >= t.fives.game.humans:
		wire.deliver(peer, &"refused", [ServerMatches.Refusal.FULL])
		return
	for other in t.ids:
		if blocked.call(account, other):
			wire.deliver(peer, &"refused", [ServerMatches.Refusal.BUSY])
			return
	_sit(t, peer)


func ready_fives(peer: int, on: bool, room: String) -> void:
	var t := match_of(peer)
	if t == null or not t.local or t.fives == null or t.round_id != 0 or t.room != room:
		return
	var seat := t.peers.find(peer)
	if t.ready[seat] == on or not _limit.allow(t.ids[seat], RemotePlayer.now()):
		return
	if paused or t.expires <= int(clock.call()):
		_close(t, "Trận chưa thể bắt đầu")
		return
	t.ready[seat] = on
	if t.peers.size() < t.fives.game.humans or false in t.ready:
		_lobby(t)
		return
	for i in t.peers.size():
		var member := t.peers[i]
		if room_of.call(member) != room or not _near(member, t.game, t.court):
			_close(t, "Mọi người cần ở sân bóng đá")
			return
		for j in i:
			if blocked.call(t.ids[i], t.ids[j]):
				_close(t, "Không thể ghép đội")
				return
	_round += 1
	t.round_id = _round
	t.fives.start(_round)
