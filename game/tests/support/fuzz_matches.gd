class_name FuzzMatches
extends RefCounted
## The match state machines for fuzz_rules_test.gd. Each function plays one match: a real match client on a link that
## loses messages in seat 0, made-up messages in seat 1, players who leave, drop out and come back; then nobody does
## anything more and the match has to end by itself. "" when every rule held, else what went wrong.

## Per tick: the chance that seat 1 sends something, that a player's connection changes, and that a message is lost.
## Strokes of a table-tennis rally that will not end (TB-17): people reach a tenth of it.
const ENDLESS_RALLY := 60
const SEND := 0.35
const JOLT := 0.004
const LOST := 0.15


## The two players of a match as the server sees them. A new connection gets a new peer id, as in the game.
class Players:
	extends RefCounted
	var gen: FuzzGen
	## Seat → its peer id, 0 while it is away.
	var peers: Array[int] = [11, 12]
	var ids: Array[int] = [1, 2]
	var next := 20
	var ended := 0
	var cancelled := 0
	## Peer → the last payloads it was sent, kind → arguments.
	var told: Dictionary = {}
	var log: Array = []
	var last_score: Array = [0, 0]

	func _init(from: FuzzGen) -> void:
		gen = from
		gen.input = log

	func send(peer: int, kind: StringName, payload: Array) -> void:
		var box: Dictionary = told.get_or_add(peer, {})
		(box.get_or_add(kind, []) as Array).append(payload)

	## The messages of `kind` that reached `peer` since the last call.
	func take(peer: int, kind: StringName) -> Array:
		var box: Dictionary = told.get(peer, {})
		var got: Array = box.get(kind, [])
		box.erase(kind)
		return got.filter(func(_payload: Array) -> bool: return kind == &"started" or not gen.chance(LOST))

	## Now and then a player leaves, drops out or comes back. `rejoin` may refuse.
	func jolt(tick: int, leave: Callable, drop: Callable, rejoin: Callable) -> void:
		if not gen.chance(JOLT):
			return
		var seat := gen.below(2)
		if peers[seat] == 0:
			log.append([tick, "back", seat])
			if rejoin.call(next, ids[seat]):
				peers[seat] = next
			next += 1
		elif gen.chance(0.08):
			log.append([tick, "leave", seat])
			leave.call(peers[seat])
			peers[seat] = 0
		else:
			log.append([tick, "drop", seat])
			drop.call(peers[seat])
			peers[seat] = 0

	## The rules of every score: whole, never less than before.
	func score_problem(score: Array) -> String:
		for side in 2:
			if int(score[side]) < int(last_score[side]):
				return "the score goes back"
		last_score = score.duplicate()
		return ""


static func _inside(at: Vector2, area: Rect2) -> bool:
	return at.is_finite() and area.has_point(at)


## Runs `tick` with `act` for a random while, then without it, until the match ends, at most `limit` ticks; `problem`
## looks at the state after every tick. Afterwards nothing may happen any more. `give_up` runs halfway to the limit (a
## basketball match nobody scores in plays overtimes for as long as its players stay).
static func _play(players: Players, limit: int, act: Callable, tick: Callable, problem: Callable, give_up := Callable()) -> String:
	var busy := players.gen.rng.randi_range(100, 1200)
	for now in busy + limit:
		if now < busy:
			act.call(now)
		elif now == busy + limit / 2 and give_up.is_valid():
			give_up.call()
		tick.call()
		var wrong: String = problem.call()
		if not wrong.is_empty():
			return "%s [tick %d]" % [wrong, now]
		if players.ended + players.cancelled > 0:
			break
	if players.ended + players.cancelled != 1:
		return "the match ended %d times" % (players.ended + players.cancelled)
	for now in 30:
		act.call(now)
		tick.call()
	return "" if players.ended + players.cancelled == 1 else "the match ended again"


static func basketball(gen: FuzzGen) -> String:
	var params: MatchParams = preload("res://data/minigames/basketball/match.tres").duplicate()
	params.match_seconds = gen.rng.randi_range(3, 15)
	params.overtime_seconds = 3
	var players := Players.new(gen)
	var game := ServerMatch.new(params, &"friend_1v1", "UIT", "loc_basketball_court_1", players.send)
	game.rng_seed = gen.below(1000)
	game.ended.connect(func(_result: Dictionary) -> void: players.ended += 1)
	for seat in 2:
		game.join(players.peers[seat], players.ids[seat], "P%d" % seat)
		game.set_ready(players.peers[seat], true)
	if not game.start(players.peers[0]):
		return "the match does not start"
	var client: Array = [null]
	var floor_area := Rect2(params.min_x() - 40.0, -2000.0, params.max_x() - params.min_x() + 80.0, 4000.0)
	return _play(players, 60 * 80, func(now: int) -> void:
		for payload in players.take(players.peers[0], &"started"):
			client[0] = MatchClient.new(params, int(payload[0].team_size), int(payload[0].seat), int(payload[0].tick), payload[1])
			client[0].send_input = func(first: int, view: int, packed: PackedInt32Array) -> void: game.input(players.peers[0], first, view, packed)
		if client[0] != null:
			for payload in players.take(players.peers[0], &"event"):
				client[0].on_event(payload[0], payload[1], payload[2], payload[3])
			for payload in players.take(players.peers[0], &"snapshot"):
				client[0].on_snapshot(payload[0], payload[1], payload[2])
			client[0].advance(Intent.make(Vector2(gen.rng.randf_range(-1, 1), 0), gen.below(128)))
		if gen.chance(SEND):
			game.input(players.peers[1], gen.whole() + now, gen.whole() + now, gen.ints(9))
		players.jolt(now, game.leave, game.peer_left, game.rejoin), game.tick, func() -> String:
			for athlete in game.sim.athletes:
				if not _inside(athlete.pos, floor_area) or not athlete.vel.is_finite() or not is_finite(athlete.z) or athlete.z < -0.01:
					return "an athlete leaves the floor (%s, %s)" % [athlete.pos, athlete.z]
			if not game.sim.ball_world().is_finite() or absf(game.sim.ball_world().x) > 5000.0:
				return "the ball is gone (%s)" % game.sim.ball_world()
			return players.score_problem(Array(game.sim.rules.score)), func() -> void:
				for peer in players.peers:
					if peer != 0:
						game.peer_left(peer))


static func badminton(gen: FuzzGen) -> String:
	var params: BadmintonParams = BadmintonMatch.PARAMS.duplicate()
	params.points_to_win = 3
	params.points_cap = 5
	var players := Players.new(gen)
	var game := BadmintonServerMatch.new(params, &"friend_1v1", "UIT", "loc_badminton_court_1", players.send)
	game.rng_seed = gen.below(1000)
	game.ended.connect(func(_result: Dictionary) -> void: players.ended += 1)
	game.cancelled.connect(func() -> void: players.cancelled += 1)
	for seat in 2:
		game.join(players.peers[seat], players.ids[seat], "P%d" % seat)
		game.set_ready(players.peers[seat], true)
	if not game.start(players.peers[0]):
		return "the match does not start"
	var client: Array = [null]
	return _play(players, 60 * 200, func(now: int) -> void:
		for payload in players.take(players.peers[0], &"started"):
			client[0] = BadmintonMatchClient.new(params, int(payload[0].seat), int(payload[0].tick), payload[1])
			client[0].send_input = func(first: int, view: int, packed: PackedInt32Array) -> void: game.input(players.peers[0], first, packed, view)
		if client[0] != null:
			for payload in players.take(players.peers[0], &"event"):
				client[0].on_event.callv(payload)
			for payload in players.take(players.peers[0], &"snapshot"):
				client[0].on_snapshot(payload[0], payload[1], payload[2])
			client[0].advance(gen.below(32))
		if gen.chance(SEND):
			game.input(players.peers[1], gen.whole() + now, gen.ints(9), gen.whole() + now)
		players.jolt(now, game.leave, game.peer_left, game.rejoin), game.tick, func() -> String:
			for player in game.sim.players:
				if not _inside(player.feet, Rect2(BadmintonMatch.EDGE - 1, -400, BadmintonMatch.WIDTH - 2 * BadmintonMatch.EDGE + 2, 400 + BadmintonMatch.FLOOR + 1)):
					return "a player leaves the court (%s)" % player.feet
			if not game.sim.shuttle.is_finite() or not game.sim.velocity.is_finite() or absf(game.sim.shuttle.x) > 3000.0:
				return "the shuttle is gone (%s)" % game.sim.shuttle
			return players.score_problem(Array(game.sim.score)))


static func football(gen: FuzzGen) -> String:
	var players := Players.new(gen)
	var game := FootballServerMatch.new(7, players.send)
	game.ended.connect(func(_result: Dictionary) -> void: players.ended += 1)
	game.cancelled.connect(func() -> void: players.cancelled += 1)
	game.sim.ticks_left = gen.rng.randi_range(120, 1200)
	game.start("loc_head_football_court_1", players.peers, players.ids, ["A", "B"] as Array[String], ["", ""] as Array[String])
	var client: Array = [null]
	return _play(players, 60 * 90, func(now: int) -> void:
		for payload in players.take(players.peers[0], &"started"):
			client[0] = FootballMatchClient.new(payload[0], payload[1])
			client[0].send_input = func(seq: int, view: int, packed: PackedInt32Array) -> void: game.input(players.peers[0], seq, view, packed)
		if client[0] != null:
			for payload in players.take(players.peers[0], &"snapshot"):
				client[0].on_snapshot(payload[0], payload[1], payload[2])
			client[0].step(gen.below(32))
		if gen.chance(SEND):
			game.input(players.peers[1], gen.whole() + now, now - gen.below(5), PackedInt32Array([7, gen.whole()]) if gen.chance(0.8) else gen.ints(4))
		players.jolt(now, game.leave, game.peer_left, game.rejoin), game.tick, func() -> String:
			for player in game.sim.players:
				if not _inside(player.feet, Rect2(-1, -200, FootballMatch.WIDTH + 2, 201 + FootballMatch.FLOOR)) or not player.velocity.is_finite():
					return "a player leaves the pitch (%s)" % player.feet
			if not _inside(game.sim.ball, Rect2(-1, FootballMatch.CEILING - 1, FootballMatch.WIDTH + 2, FootballMatch.FLOOR - FootballMatch.CEILING + 2)):
				return "the ball leaves the pitch (%s)" % game.sim.ball
			return players.score_problem(Array(game.sim.score)))


static func pool(gen: FuzzGen) -> String:
	var params: PoolParams = PoolMatch.PARAMS.duplicate()
	params.shot_clock_ticks = 90
	params.hold_ticks = 200
	params.hold_total_ticks = 500
	var players := Players.new(gen)
	var game := PoolServerMatch.new(params, &"friend_1v1", "UIT", "loc_pool_toa_a_1", players.send)
	game.rack_seed = gen.below(1000)
	game.breaker = gen.below(2)
	game.ended.connect(func(_result: Dictionary) -> void: players.ended += 1)
	game.cancelled.connect(func() -> void: players.cancelled += 1)
	for seat in 2:
		game.join(players.peers[seat], players.ids[seat], "P%d" % seat)
		game.set_ready(players.peers[seat], true)
	if not game.start(players.peers[0]):
		return "the game does not start"
	var client: Array = [null]
	var table := Rect2(-40, -40, game.game.table.width + 80, game.game.table.height + 80)
	var seq := [0]
	return _play(players, 60 * 120, func(_now: int) -> void:
		for payload in players.take(players.peers[0], &"started"):
			client[0] = PoolMatchClient.new(int(payload[0].seat), int(payload[0].tick), payload[1], int(payload[0].seq))
			client[0].send_input = func(_first: int, _view: int, packed: PackedInt32Array) -> void: game.input(players.peers[0], packed)
		if client[0] != null:
			for payload in players.take(players.peers[0], &"event"):
				client[0].on_event(payload[0], payload[1], payload[2], payload[3])
			for payload in players.take(players.peers[0], &"snapshot"):
				client[0].on_snapshot(payload[0], payload[1], payload[2])
			if gen.chance(0.05):
				client[0].aim(gen.whole())
			if gen.chance(0.05):
				client[0].place(gen.point().clampf(-1e5, 1e5) if gen.chance(0.3) else Vector2(gen.rng.randf_range(0, table.end.x), gen.rng.randf_range(0, table.end.y)))
			if gen.chance(0.05):
				client[0].shoot(PoolShot.from_numbers(gen.whole() * 97, gen.whole(), gen.whole(), gen.whole()))
			client[0].advance()
		if gen.chance(SEND * 0.3):
			seq[0] += gen.below(3)
			var record := PackedInt32Array([gen.below(5), seq[0], game.game.shot_no, gen.whole() * 97, gen.whole(), gen.whole(), gen.whole()])
			game.input(players.peers[1], record if gen.chance(0.8) else gen.ints(43))
		players.jolt(_now, game.leave, game.peer_left, game.rejoin), game.tick, func() -> String:
			for ball in PoolSim.BALLS:
				if game.game.sim.potted[ball] == 0 and not _inside(game.game.sim.pos[ball], table) or not game.game.sim.vel[ball].is_finite():
					return "ball %d leaves the table (%s)" % [ball, game.game.sim.pos[ball]]
			return "")


static func pingpong(gen: FuzzGen) -> String:
	var players := Players.new(gen)
	var play := PingpongServerMatch.new(3, gen.below(2))
	var clients: Array = [PingpongMatchClient.new(0, play.snapshot(0))]
	clients[0].send_input = func(_id: int, seq: int, tick: int, paddle: int) -> void:
		if not gen.chance(LOST):
			play.input(0, seq, tick, paddle)
	var hand := [0.0, 1.0]
	return _play(players, 60 * 300, func(now: int) -> void:
		hand[0] = clampf(hand[0] + gen.rng.randf_range(-0.12, 0.12), -1.2, 1.2)
		hand[1] = clampf(hand[1] + gen.rng.randf_range(-0.2, 0.2), 0.0, 2.2)
		if players.peers[0] != 0:
			clients[0].advance(PingpongInput.pack(hand[0], hand[1]))
		if gen.chance(SEND):
			play.input(1, gen.whole() + now, play.game.tick - gen.below(3) if gen.chance(0.8) else gen.whole(),
					PingpongInput.pack(-hand[0], hand[1], gen.chance(0.1)) if gen.chance(0.8) else gen.whole())
		players.jolt(now, func(peer: int) -> void: play.forfeit(players.peers.find(peer), "x"), func(peer: int) -> void: play.drop(players.peers.find(peer)),
				func(_peer: int, account: int) -> bool:
					if play.game.is_over() or play.cancelled:
						return false
					play.resume(account - 1)
					if account == 1:
						var before: Callable = clients[0].send_input
						clients[0] = PingpongMatchClient.new(0, play.snapshot(0))
						clients[0].send_input = before
					return true), func() -> void:
			play.step()
			if play.snapshot_due and players.peers[0] != 0 and not gen.chance(LOST):
				clients[0].snapshot(play.snapshot(0))
			players.ended = int(play.game.is_over())
			players.cancelled = int(play.cancelled), func() -> String:
			var ball := play.game.sim.position
			if not ball.is_finite() or ball.length() > 60.0:
				return "the ball is gone (%s)" % ball
			for paddle in play.game.paddles:
				if not paddle.position.is_finite() or absf(paddle.position.x) > 3.0:
					return "a paddle is gone (%s)" % paddle.position
			return players.score_problem(play.game.score), func() -> void:
				# TB-17: nobody moves any more, and the ball may still go from paddle to paddle. Any other match has to end by itself.
				if play.game.rules.strokes > ENDLESS_RALLY:
					play.forfeit(0, "x"))


## A lesson of the classroom with five people pressing anything, standing up and dropping out.
static func lesson(gen: FuzzGen, bank: QuestionBank) -> String:
	var states := {}
	var log: Array = []
	gen.input = log
	var room: Array[int] = [1, 2, 3, 4, 5]
	var session := ClassSession.new(ClassParams.new(), bank, func(peer: int, kind: StringName, data: Dictionary) -> void:
		if kind == &"state":
			states[peer] = data, func() -> Array: return room, gen.below(1000))
	var results := [0]
	var runs := {}
	session.on_result = func(_peer: int, _result: Dictionary) -> Dictionary:
		results[0] += 1
		return {"saved": true}
	session.friends = func(a: int, b: int) -> bool: return (a + b) % 2 == 1
	var now := 0
	for step in 300:
		now += gen.pick([0, 50, 500, 3000, 15000])
		var at := gen.below(room.size())
		var peer := room[at]
		var kind := gen.below(12)
		match kind:
			0, 1:
				var seat := gen.whole() if gen.chance(0.2) else gen.below(36)
				log.append([now, "sit", peer, seat])
				session.sit(peer, "P%d" % peer, seat, now)
			2:
				if gen.chance(0.3):
					log.append([now, "stand", peer])
					session.stand(peer, now)
			3:
				if session.hold(peer):
					log.append([now, "drop", peer])
					if gen.chance(0.7):
						room[at] = 10 + step
						session.take_back(peer, room[at], now + 10)
					else:
						session.stand(peer, now + 10)
					now += 10
			4:
				session.tick(now)
			_:
				var question := session.current_question()
				var action := gen.below(ClassRules.Action.size() + 1)
				var value: int = question.answer if question != null and gen.chance(0.6) else (gen.pick(room) if gen.chance(0.3) else gen.whole())
				var run := session.run_id if gen.chance(0.95) else gen.whole()
				if gen.chance(0.4):
					action = ClassRules.Action.LOCK
					peer = session.host if session.host != 0 else peer
				log.append([now, "act", peer, action, value])
				session.act(peer, run, session.number, action, value, now)
		if session.number < 0 or session.number > 15 or session.run_id < 0:
			return "a question out of range"
		if session.host != 0 and session.seat_of(session.host) < 0:
			return "the contestant has no seat"
		if session.phase == ClassSession.Phase.RESULT:
			runs[session.run_id] = true
		for reader: int in states:
			if session.phase == ClassSession.Phase.QUESTION and states[reader].get("answer") != null:
				return "the answer is told before the reveal"
		states.clear()
	return "" if results[0] >= runs.size() else "a lesson ended without a result"


## Friends' tables (ServerMatchLobbies) of six accounts in one room, on stand-ins for the network, the login and the
## places; the matches behind them are the real ones.
class Lobbies:
	extends Node

	class Channel:
		extends NetMatchLobby
		var sent: Array = []

		func deliver(peer: int, kind: StringName, data: Dictionary) -> void:
			if peer != 0:
				sent.append([peer, kind, data])

	## Five-a-side speaks through the football wire of the room. Peer 0 would be everybody there.
	class TeamWire:
		extends NetMatch
		var astray := false
		var starts := 0

		func deliver(peer_id: int, kind: StringName, _payload: Array) -> void:
			astray = astray or peer_id == 0
			starts += int(kind == &"started")

	class Login:
		extends ServerLogin
		var by_peer: Dictionary[int, int] = {}

		func account_of(peer_id: int) -> int:
			return by_peer.get(peer_id, 0)

		func peer_of(account_id: int) -> int:
			for peer in by_peer:
				if by_peer[peer] == account_id:
					return peer
			return 0

		func avatar_of(_peer_id: int) -> String:
			return ""

	class Place:
		extends ScoreGame

		func is_at(_node: RemotePlayer, place: String) -> bool:
			return place == "loc_1" or place == "loc_2"

	class Places:
		extends ServerScores
		var somebody := RemotePlayer.new()

		func _node(_peer_id: int) -> RemotePlayer:
			return somebody

	const GAMES: Array[String] = [NetMatchLobby.PP, NetMatchLobby.POOL, NetMatchLobby.FOOTBALL, NetMatchLobby.BADMINTON, NetMatchLobby.BASKETBALL]

	var _lobby := NetLobby.new()
	var _channel := Channel.new()
	var _team := TeamWire.new()
	## Five-a-side matches that began in all cases: a run that never starts one has not tried them.
	var team_starts: int:
		get: return _team.starts
	var _store := AccountStore.new()
	var _accounts: Array[int] = []

	func _init() -> void:
		add_child(_lobby)
		add_child(_channel)
		add_child(_team)
		_store.open(AccountStore.MEMORY)
		for index in 6:
			_accounts.append(int(_store.find_or_create("sub%d" % index, "P%d" % index).id))
		_store.add_friend_request(_accounts[0], _accounts[1], 1)
		_store.accept_friend(_accounts[0], _accounts[1])

	func run(gen: FuzzGen) -> String:
		var login := Login.new(_lobby, _store, null, false, "")
		var room_of := func(peer: int) -> String: return "UIT" if login.by_peer.has(peer) else ""
		var places := Places.new(_lobby, _store, login, null, room_of, func(_code: String) -> Array: return login.by_peer.keys())
		for game: String in ServerMatchLobbies.PLACES.values():
			places.games[game] = Place.new()
		var tables := ServerMatchLobbies.new(_channel, login, _store, places, room_of, func(peer: int) -> String: return "P%d" % peer)
		_channel.requested.disconnect(tables.request)
		_channel.moved.disconnect(tables.input)
		var blocks := {}
		tables.blocked = func(a: int, b: int) -> bool: return blocks.has([mini(a, b), maxi(a, b)])
		tables.banned = func(_peer: int) -> bool: return false
		tables.occupied = func(_peer: int) -> bool: return false
		tables.court_busy = func(_game: String, _room: String, _court: String) -> bool: return false
		tables.may_query = func(_peer: int) -> bool: return true
		tables.send_team = _team.deliver
		var now := [1000000 + gen.below(1000)]
		tables.clock = func() -> int: return now[0]
		tables._limit = RateLimit.new(1000.0, 100000.0)
		tables._invites = RateLimit.new(1000.0, 100000.0)
		var saved := {}
		var twice := [false]
		tables.match_saved.connect(func(id: int, _players: Array, _reward: String) -> void:
			twice[0] = twice[0] or saved.has(id)
			saved[id] = true)
		var log: Array = []
		gen.input = log
		var next := 100
		var codes := PackedStringArray([""])
		for account in _accounts:
			login.by_peer[next] = account
			next += 1
		for step in 400:
			_channel.sent.clear()
			var peers := login.by_peer.keys()
			var peer: int = gen.pick(peers)
			var table := tables.match_of(peer)
			match gen.below(15):
				0:
					now[0] += gen.pick([1, 5, 130, 700])
				1:
					var account := login.account_of(peer)
					var dropped := gen.chance(0.8)
					log.append(["left", peer, dropped])
					tables.peer_left(peer, dropped)
					login.by_peer.erase(peer)
					login.by_peer[next] = account
					log.append(["back", next, account])
					tables.member_ready(next, account)
					next += 1
				2:
					for index in gen.pick([1, 60, 700]):
						tables.tick()
				3:
					if gen.chance(0.1):
						var pair: Array = [gen.pick(_accounts), gen.pick(_accounts)]
						pair.sort()
						blocks[pair] = true
						log.append(["block", pair])
						tables.cut(login.peer_of(pair[0]), login.peer_of(pair[1]))
						tables.cut(login.peer_of(pair[1]), login.peer_of(pair[0]))
				4:
					var game: String = gen.pick(GAMES)
					tables.court_input(peer, gen.whole(), gen.whole(), gen.ints(9), table.game if table != null else game)
					tables.input(peer, table.round_id if table != null else gen.whole(), gen.whole(), gen.whole(), gen.whole())
					if gen.chance(0.05):
						log.append(["court leave", peer, game])
						tables.court_leave(peer, game)
				5:
					var mode: String = gen.pick([FivesRules.MODE, FivesRules.MODE, "coop_easy", "coop_hard", gen.text(8)])
					log.append(["open team", peer, mode])
					tables.open_fives(peer, "loc_1", mode, "UIT", _team)
				6:
					# Everybody at one team table says ready, which starts it when all its seats are taken.
					for member: int in (table.peers.duplicate() if table != null and gen.chance(0.7) else [peer]):
						log.append(["ready team", member])
						tables.ready_fives(member, gen.chance(0.9), "UIT")
				7:
					# Everybody without a table tries one that is open: more people than it has seats.
					if not tables._codes.is_empty():
						var code: String = gen.pick(tables._codes.keys())
						for guest: int in peers:
							if tables.match_of(guest) == null:
								log.append(["ask", guest, NetMatchLobby.Action.JOIN, code, 0, ""])
								tables.request(guest, NetMatchLobby.Action.JOIN, code, 0, "")
				_:
					var action := gen.below(NetMatchLobby.Action.size() + 1)
					if table != null and gen.chance(0.4):
						action = gen.pick([NetMatchLobby.Action.READY, NetMatchLobby.Action.START, NetMatchLobby.Action.REMATCH])
					var value: String = gen.pick(codes) if gen.chance(0.6) else gen.pick(["loc_1", "loc_2", gen.text(8)])
					if action in [NetMatchLobby.Action.CREATE, NetMatchLobby.Action.LOCAL, NetMatchLobby.Action.RANKED]:
						value = gen.pick(["loc_1", "loc_2"])
					var target: int = gen.pick([0, 1, 1, FivesRules.SEATS, gen.pick(_accounts), gen.whole()])
					var game: String = table.game if table != null else gen.pick(GAMES)
					log.append(["ask", peer, action, value, target, game])
					tables.request(peer, action, value, target, game)
			for message: Array in _channel.sent:
				if not str(message[2].get("code", "")).is_empty():
					codes.append(message[2].code)
			if _team.astray:
				return "a team message goes to peer 0, which is everybody"
			var problem := _problem(tables, login)
			if not problem.is_empty():
				return problem
		if twice[0]:
			return "a match is saved twice"
		# Everyone goes; every table closes in the end.
		for peer: int in login.by_peer.keys():
			tables.peer_left(peer, true)
			login.by_peer.erase(peer)
		for index in 40:
			now[0] += 700
			for tick in 200:
				tables.tick()
			if tables._tables.is_empty():
				break
		places.somebody.free()
		return "" if tables._tables.is_empty() and tables._by_peer.is_empty() and tables._codes.is_empty() else "a table nobody sits at stays"

	static func _problem(tables: ServerMatchLobbies, login: Login) -> String:
		var seen := {}
		for table in tables._tables:
			# A 2v2 at football has four seats, from a private code or at the court; every other table has two.
			var seats := 4 if table.ready.size() == FivesRules.SEATS and table.game == NetMatchLobby.FOOTBALL else 2
			if table.peers.size() != table.ids.size() or table.names.size() != table.peers.size() \
					or table.looks.size() != table.peers.size() or table.peers.size() > seats or table.ready.size() != seats:
				return "a table's seats do not agree"
			if table.fives != null and table.round_id != 0 and table.peers.size() != table.fives.game.humans:
				return "a team match runs with an empty seat"
			if table.peers.is_empty():
				return "a table without a seat"
			for seat in table.peers.size():
				if seen.has(table.ids[seat]):
					return "an account sits at two tables"
				seen[table.ids[seat]] = true
				var peer := table.peers[seat]
				if peer != 0 and (tables.match_of(peer) != table or login.account_of(peer) != table.ids[seat]):
					return "a seat belongs to somebody else"
		for peer in tables._by_peer:
			if peer == 0 or not tables._tables.has(tables._by_peer[peer]) or not tables._by_peer[peer].peers.has(peer):
				return "a player is held at a table that is gone"
		for code in tables._codes:
			if tables._codes[code].code != code:
				return "a code leads to another table"
		return ""
