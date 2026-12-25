extends RefCounted
## Drives every minigame of a real NetServer with real clients, for the minigame_*_test suites: people log in, walk to a
## court, play a match against each other or send a round, all through the requests the game's own client sends. What a
## headless test cannot play for real is staged on the server's own match object and decided by the match itself (win).
## Clocks: `now` (Unix seconds) and `class_ms` belong to the test; the holds of dropped seats count server ticks, which
## elapse() runs without waiting.

const Rounds := preload("res://tests/support/minigame_rounds.gd")
const A = NetMatchLobby.Action
const MODE := &"friend_1v1"
## The two games of the shared lobby alone (PD-114, PD-123); the others also have the lobby of their own court.
const LOBBY_ONLY: Array[String] = ["football", "pingpong"]
## `game`: its ID in matches and ratings; `wire`: its NetMatch in the room; `courts`: [place, where a player stands];
## `hold`: how long the spec keeps the seat of a player who lost the connection (BASKETBALL.md 4.6, HEAD_FOOTBALL.md,
## BADMINTON.md, POOL.md, PINGPONG.md 1a).
const SPORTS := {
	"basketball": {"game": EloRules.GAME_ID, "wire": "match", "level": &"", "hold": 30,
			"courts": [[&"loc_basketball_court_1", Vector2(478, -1886)], [&"loc_basketball_court_2", Vector2(324, -2032)]]},
	"badminton": {"game": "badminton", "wire": "badminton", "level": &"", "hold": 30,
			"courts": [[&"loc_badminton_court_1", Vector2(-2081, -1992)], [&"loc_badminton_court_2", Vector2(-1984, -1850)]]},
	"pool": {"game": "pool", "wire": "pool", "level": &"level_toa_a_f2", "hold": 45,
			"courts": [[&"loc_pool_toa_a_1", Vector2(272, 604)], [&"loc_pool_toa_a_3", Vector2(464, 604)]]},
	"football": {"game": "football", "wire": "football", "level": &"", "hold": 30,
			"courts": [[&"loc_football_pitch", Vector2(118, -2268)]]},
	"pingpong": {"game": "pingpong", "wire": "", "level": &"level_toa_a_f2", "hold": 30,
			"courts": [[&"loc_pingpong_toa_a_1", Vector2(80, 121)], [&"loc_pingpong_toa_a_3", Vector2(80, 277)]]},
}


## A player and all its client was told about matches, over every connection it had.
class Person:
	var name: String
	var account: int
	var client: Dictionary
	## Of each match started or given back: its info, with the first snapshot under "snapshot".
	var starts: Array[Dictionary] = []
	var results: Array[Dictionary] = []
	## [the wire's name, the snapshot], newest last.
	var snapshots: Array[Array] = []
	## Tables of the shared lobby closed under it, and what it was refused.
	var closed: Array[String] = []
	var refused: Array = []
	## Answers to the rounds it sent.
	var rounds: Array[Dictionary] = []

	func net() -> NetClient:
		return client.net

	func peer() -> int:
		return net().api.get_unique_id() if net().api != null else 0

	func lobby() -> NetMatchLobby:
		return client.lobby.get_node("Matches")


## A match under way.
class Live:
	var sport: String
	var people: Array[Person]
	var room: String
	var court: StringName
	var rated: bool
	## ServerMatch, BadmintonServerMatch, PoolServerMatch, FootballServerMatch or PingpongServerMatch.
	var play: Variant
	## Its table when the shared lobby seated it.
	var table: ServerMatchLobbies.Table

	func is_over() -> bool:
		match sport:
			"football":
				return play.finished
			"pingpong":
				return play.cancelled or play.game.is_over()
		return play.phase == ServerMatch.Phase.ENDED


var suite: SceneTreeTest
var server: NetServer
var now: int
var class_ms := 1000
var _relay := 1000.0
var _clients: Array = []


## A server whose clocks are the test's, starting at `at`. `db_path`: "" keeps the accounts in memory.
func _init(tests: SceneTreeTest, at: int, db_path: String = "") -> void:
	suite = tests
	now = at
	server = NetTestSupport.start_server(suite) if db_path.is_empty() else _server_on(db_path)
	var clock := func() -> int: return now
	for part: Object in [server.scores, server.daily, server.drl, server.match_hub.basketball, server.match_hub.badminton,
			server.match_hub.pool, server.match_hub.lobbies]:
		part.set(&"clock", clock)
	server.classroom.clock = func() -> int: return class_ms
	server.piano.clock = func() -> float: return _relay
	# The suites ask faster than a person: these limits have tests of their own.
	server.classroom._limit = RateLimit.new(100000.0, 100000.0)
	server.piano_duet._limit = RateLimit.new(100000.0, 100000.0)
	server.match_hub.lobbies._limit = RateLimit.new(100000.0, 100000.0)
	server._join_limit = RateLimit.new(100000.0, 100000.0)


## NetTestSupport.start_server with its accounts in a file, so that they outlive it.
func _server_on(db_path: String) -> NetServer:
	var node := (load(NetTestSupport.SERVER_SCENE) as PackedScene).instantiate() as NetServer
	node.start_on_ready = false
	node.dev_login = true
	node.db_path = db_path
	suite.root.add_child(node)
	var probe := TCPServer.new()
	var error := ERR_ALREADY_IN_USE
	for attempt in 5:  # another worker can take the port between the two
		probe.listen(0, "127.0.0.1")
		node.port = probe.get_local_port()
		probe.stop()
		error = node.start()
		if error != ERR_ALREADY_IN_USE:
			break
	suite.check(error == OK, "A server opens on its own database file")
	return node


func close() -> void:
	NetTestSupport.cleanup(server, _clients.filter(func(client: Dictionary) -> bool: return is_instance_valid(client.holder)))
	_clients.clear()


func until(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(suite, condition)


# --- people ---

## A new player, logged in and in room `code` ("" makes a private room).
func enter(display_name: String, code: String = RoomRules.PUBLIC_CODE) -> Person:
	var person := Person.new()
	person.name = display_name
	suite.check(await connect_again(person, code), "%s is in the room" % display_name)
	return person


## Logs `person` in on a new connection (the old one may still be there: a second device) and joins the room.
func connect_again(person: Person, code: String = RoomRules.PUBLIC_CODE) -> bool:
	if not await log_in(person):
		return false
	var net := person.net()
	person.account = server.login.account_of(person.peer())
	net.room_joined.connect(func(_code: String) -> void: _listen(person, net.room))
	person.lobby().received.connect(_on_lobby.bind(person))
	net.round_result.connect(func(answer: Dictionary) -> void: person.rounds.append(answer))
	if code.is_empty():
		net.create_room(person.name, false)
	else:
		net.join(person.name, code)
	return await until(func() -> bool: return net.room != null and node_of(person) != null)


## Đổi phòng: `person` goes on in a new private room, or back in room `code`.
func change_room(person: Person, code: String = "") -> bool:
	var net := person.net()
	var from := server.room_of(person.peer())
	# A position sent to a private room that closes under it is a script error of the server (TB-16, which
	# minigame_exits_test shows on purpose), so none is sent on the way.
	net.set_process(false)
	if code.is_empty():
		net.create_room(person.name, false)
	else:
		net.join(person.name, code)
	var changed := await until(func() -> bool:
		var to := server.room_of(person.peer())
		return to != from and net.room != null and net.room_code == to and node_of(person) != null)
	net.set_process(true)
	return changed


## Waits until the server has let go of `peer`, however it went.
func gone(peer: int) -> bool:
	return await until(func() -> bool: return server.room_of(peer).is_empty() and not server.login.is_logged_in(peer))


func log_in(person: Person) -> bool:
	person.client = NetTestSupport.make_client(suite, "Client%d" % _clients.size())
	_clients.append(person.client)
	var net := person.net()
	net.connect_to(NetTestSupport.url(server))
	return await until(net.is_online) and await NetTestSupport.login(suite, person.client, person.name)


## The connection of `person` ends, as when the network fails: the server hears of it.
func drop(person: Person) -> bool:
	var peer := person.peer()
	person.net().disconnect_from_server()
	return await gone(peer)


## An admin bans `person` for an hour: the server's next check ends its connection.
func ban(person: Person) -> bool:
	var peer := person.peer()
	server.accounts.set_banned_until(person.account, int(Time.get_unix_time_from_system()) + 3600)
	server.moderation._next_ban_check = 0.0
	return await gone(peer)


func node_of(person: Person) -> RemotePlayer:
	var room := server.lobby.room(server.room_of(person.peer()))
	return room.player_node(person.peer()) if room != null else null


## Puts `person` at `at` of `level` ("" is the campus), as through a door and a walk.
func go(person: Person, level: StringName, at: Vector2) -> void:
	var player := person.client.player as Node2D
	if node_of(person).level_id != level:
		if level != &"":
			player.position = (load("res://data/net/shared_levels.tres") as SharedLevels).entry(level)
		person.net().set_level(level)
		await until(func() -> bool: return node_of(person).level_id == level)
	player.position = at
	await suite.ticks(3)  # what the client sent from where it was before is in
	suite.check(await NetTestSupport.walk_on_server(suite, server, person.peer(), at, level, person.net().room_code),
			"%s stands at the place" % person.name)


func go_to_court(person: Person, sport: String, index: int = 0) -> void:
	await go(person, SPORTS[sport].level, SPORTS[sport].courts[index][1])


func _listen(person: Person, room: NetRoom) -> void:
	for wire: String in ["match", "badminton", "pool", "football"]:
		var node := room.get(wire) as NetMatch
		node.started.connect(func(info: Dictionary, bytes: PackedByteArray) -> void:
			person.starts.append(info.merged({"wire": wire, "snapshot": bytes})))
		node.snapshot_received.connect(func(_ack: int, _tick: int, bytes: PackedByteArray) -> void:
			person.snapshots.append([wire, bytes]))
		node.ended.connect(func(result: Dictionary) -> void: person.results.append(result.merged({"wire": wire})))
		node.refused.connect(func(reason: int) -> void: person.refused.append(reason))


func _on_lobby(kind: StringName, data: Dictionary, person: Person) -> void:
	match kind:
		&"start":
			person.starts.append(data.merged({"wire": ""}))
		&"snapshot":
			person.snapshots.append(["", data])
		&"end":
			person.results.append(data.merged({"wire": ""}))
		&"closed":
			person.closed.append(str(data.text))
		&"notice":
			person.refused.append(str(data.text))


# --- matches between people ---

## `host` and `guest` start a match the way `how` says: "court" (the lobby of the court), "local", "ranked" or
## "private" (the shared lobby). Null, with a failed check, when it did not start.
func start(sport: String, host: Person, guest: Person, how: String = "court", index: int = 0) -> Live:
	var live := Live.new()
	live.sport = sport
	live.people = [host, guest]
	live.room = server.room_of(host.peer())
	live.court = SPORTS[sport].courts[index][0]
	live.rated = how == "ranked" or (how == "court" and sport == "basketball")
	var told := [host.starts.size(), guest.starts.size()]
	var ready := await _seat_at_court(live) if how == "court" else await _seat_in_lobby(live, how)
	var started := ready and await until(func() -> bool: return host.starts.size() > told[0] and guest.starts.size() > told[1])
	suite.check(started, "%s (%s): %s and %s start a match%s" % [sport, how, host.name, guest.name,
			"" if started else " (refused: %s %s)" % [host.refused, guest.refused]])
	if not started:
		return null
	if live.table != null:
		live.play = live.table.play if sport == "pingpong" else live.table.pair.simulation
	for seat in 2:
		var info := live.people[seat].starts.back() as Dictionary
		suite.check(int(info.seat) == seat and Array(info.names) == [host.name, guest.name] and str(info.court) == String(live.court),
				"%s: %s has seat %d of the match with both names" % [sport, live.people[seat].name, seat])
	return live


func _registry(sport: String) -> Variant:
	return server.match_hub.get(sport)


func wire(person: Person, sport: String) -> NetMatch:
	return person.net().room.get(SPORTS[sport].wire)


func _seat_at_court(live: Live) -> bool:
	var host := wire(live.people[0], live.sport)
	var guest := wire(live.people[1], live.sport)
	var found := func() -> Variant: return _registry(live.sport).match_at(live.room, live.court)
	host.open(live.court, MODE)
	if not await until(func() -> bool: return found.call() != null):
		return false
	live.play = found.call()
	guest.open(live.court, MODE)
	if not await until(func() -> bool: return live.play.people().size() == 2):
		return false
	host.set_ready(true)
	guest.set_ready(true)
	if not await until(live.play.can_start):
		return false
	host.start()
	return true


func _seat_in_lobby(live: Live, how: String) -> bool:
	var host := live.people[0].lobby()
	var guest := live.people[1].lobby()
	var lobbies := server.match_hub.lobbies
	var game: String = SPORTS[live.sport].game
	var action: A = {"local": A.LOCAL, "ranked": A.RANKED, "private": A.CREATE}[how]
	host.request(action, live.court, 0, game)
	if not await until(func() -> bool: return lobbies.match_of(live.people[0].peer()) != null):
		return false
	live.table = lobbies.match_of(live.people[0].peer())
	if how == "private":
		guest.request(A.JOIN, live.table.code, 0, game)
	else:
		guest.request(action, live.court, 0, game)
	if not await until(func() -> bool: return live.table.peers.size() == 2):
		return false
	host.request(A.READY, "", 1, game)
	guest.request(A.READY, "", 1, game)
	if not await until(func() -> bool: return not live.table.ready.has(false)):
		return false
	host.request(A.START, "", 0, game)
	return true


## Rời trận, as the game's screen sends it.
func leave_match(live: Live, person: Person) -> void:
	if live.sport == "pingpong":
		person.lobby().request(A.LEAVE)
	else:
		wire(person, live.sport).leave()


## Both leave the result's page (a table of the shared lobby waits there for a rematch).
func leave_result(live: Live) -> void:
	if live.table != null:
		for person in live.people:
			person.lobby().request(A.LEAVE)
		await until(func() -> bool: return not server.match_hub.lobbies._tables.has(live.table))


## Brings the match to its last moment with `seat` about to win; the match decides it by its own rules. `loser` points
## stay on the other side.
##   basketball: a last basket after the clock ran out · badminton: the shuttle falls in the other half at match point ·
##   football: the ball crosses the goal line in the last tick · table tennis: the other serves too late at match point ·
##   pool: the player's client strikes the 8, straight in front of a pocket
func win(live: Live, seat: int, loser: int = 0) -> void:
	await until(func() -> bool: return _in_play(live))
	var play: Variant = live.play
	match live.sport:
		"basketball":
			play.sim.rules.score[seat] = 9
			play.sim.rules.score[1 - seat] = loser
			play.sim.rules.ticks_left = 0
			play.sim._score(seat, 2, seat)
		"badminton":
			play.sim.score[seat] = 10
			play.sim.score[1 - seat] = loser
			play.sim.put_in_play(Vector2(450 if seat == 0 else 190, 300), Vector2(0, 100), seat)
		"football":
			play.sim.score[seat] = loser
			play.sim.score[1 - seat] = loser
			play.sim.ticks_left = 1
			play.sim.ball = Vector2(FootballMatch.LINE - FootballMatch.BALL + 1, 254)
			play.sim.velocity = Vector2(-500, 0)
			if seat == 0:
				play.sim.ball.x = FootballMatch.WIDTH - play.sim.ball.x
				play.sim.velocity.x = 500
		"pingpong":
			play.game.score[seat] = 10
			play.game.score[1 - seat] = loser
			play.game.server = 1 - seat
			play.remaining = 1
		"pool":
			await _pot_the_eight(live, seat)


## The countdown at the start (or after a return) is over: the staging may begin.
func _in_play(live: Live) -> bool:
	match live.sport:
		"basketball":
			return true
		"badminton":
			live.play.sim.countdown_left = mini(live.play.sim.countdown_left, 1)
			live.play.resume_left = 0
			return live.play.sim.phase != BadmintonMatch.Phase.COUNTDOWN
		"football":
			live.play.resume_left = 0
			live.play.sim.kickoff_ticks = mini(live.play.sim.kickoff_ticks, 1)
			return live.play.sim.phase == FootballMatch.Phase.LIVE
		"pingpong":
			live.play.countdown = 0
			return true
	return live.play.game.phase == PoolMatch.Phase.AIM


func _pot_the_eight(live: Live, seat: int) -> void:
	var game := live.play.game as PoolMatch
	var into: Vector2 = game.sim.table.pocket_axes[5]
	var eight: Vector2 = game.sim.table.pocket_mouths[5] - into * 30.0
	game.groups = PackedInt32Array([PoolRules.Group.SOLIDS, PoolRules.Group.STRIPES])
	for ball in range(1, PoolSim.BALLS):
		game.sim.potted[ball] = int(ball != PoolSim.EIGHT)
	game.sim.pos[PoolSim.EIGHT] = eight
	game.sim.pos[PoolSim.CUE] = eight - into * 24.0
	game.turn = seat
	game.breaking = false
	game.in_hand = false
	var shot := PoolWire.shoot(int(live.play.seats[seat].seq) + 1, game.shot_no, PoolShot.make(into, 0.35, Vector2.ZERO))
	# The wire may lose it, so it is sent until the server has taken it, as the game's client does.
	var taken := game.shot_no
	await until(func() -> bool:
		wire(live.people[seat], live.sport).send_input(1, 0, shot)
		return game.shot_no > taken or live.is_over())


## Runs `seconds` of the server's match time now, a few ticks a frame so that the sockets keep up.
func elapse(seconds: float) -> void:
	var left := roundi(seconds * 60.0)
	while left > 0:
		for step in mini(left, 60):
			server.match_hub.tick()
		left -= 60
		await suite.process_frame


## What the server still keeps for these players: nothing may stay once they are out of every game.
func leftovers(people: Array[Person]) -> PackedStringArray:
	var out := PackedStringArray()
	var hub := server.match_hub
	for person in people:
		var peer := person.peer()
		for sport: String in ["basketball", "badminton", "pool"]:
			if _registry(sport)._of_peer.has(peer) or _registry(sport).playing_account(person.account):
				out.append("%s is still at a %s court" % [person.name, sport])
		if hub.lobbies.match_of(peer) != null or hub.lobbies.held(person.account):
			out.append("%s still has a seat at a table" % person.name)
		if hub.lobbies.is_busy(peer):
			out.append("%s is still busy" % person.name)
		if server.piano.is_playing(peer) or server.piano_duet._partners.has(peer) or server.piano_duet.is_waiting(peer):
			out.append("%s is still at the piano" % person.name)
		if server.classroom._held.has(person.account):
			out.append("a chair is still held for %s" % person.name)
		for classroom: ClassSession in server.classroom._sessions.values():
			if classroom.seat_of(peer) >= 0:
				out.append("%s still sits in the classroom" % person.name)
	return out


# --- what was saved ---

func last_id(table: String) -> int:
	return int(server.accounts._select("SELECT COALESCE(MAX(id), 0) AS id FROM " + table)[0].id)


## The matches saved after match `since`, each with its players' rows by seat under "players".
func matches_after(since: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Dictionary in server.accounts._select("SELECT * FROM matches WHERE id > ? ORDER BY id", [since]):
		row["players"] = server.accounts._select("SELECT * FROM match_players WHERE match_id = ? ORDER BY seat", [row.id])
		out.append(row)
	return out


func scores_after(since: int) -> Array:
	return server.accounts._select("SELECT * FROM scores WHERE id > ? ORDER BY id", [since])


## The ĐRL `account` was given after ledger row `since`: [[source, ref, amount], …].
func paid_after(since: int, account: int) -> Array:
	return server.accounts._select("SELECT source, ref, amount FROM drl_events WHERE id > ? AND player_id = ? ORDER BY id",
			[since, account]).map(func(row: Dictionary) -> Array: return [row.source, row.ref, row.amount])


# --- rounds a client plays itself (minigame_rounds.gd) ---

## `person` goes to the place of `game` and opens a round there; true once the server has it.
func open_round(person: Person, game: String) -> bool:
	var row: Dictionary = Rounds.ROUNDS[game]
	await go(person, row.level, row.at)
	person.net().open_round(game, row.place, row.variant)
	return await until(func() -> bool: return server.scores.open_place(person.peer(), game, row.variant) == String(row.place))


## The open round is played for as long as one takes (on the test's clock), the piano's with its notes sent.
func play_round(person: Person, game: String, good: bool) -> void:
	now += 65
	if game != PianoRules.GAME_ID:
		return
	var notes := PianoChart.load_song(Rounds.SONG).notes(&"easy")
	var hits := Rounds.piano_hits(good)
	for index in hits:
		person.net().send_piano_note(notes[index].x, notes[index].z)
		if (index + 1) % NetRoom.PIANO_BATCH_NOTES == 0 or index == hits - 1:
			_relay += 1.0
			await suite.ticks(8)  # NetClient sends what it holds a few times a second


## Sends the round's summary and waits for the answer.
func finish_round(person: Person, game: String, summary: Dictionary) -> Dictionary:
	var told := person.rounds.size()
	person.net().finish_round(game, summary)
	await until(func() -> bool: return person.rounds.size() > told)
	return person.rounds.back() if person.rounds.size() > told else {}
