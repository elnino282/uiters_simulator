extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/fuzz_server_test.gd
##   more or other rounds: ... -- --rounds 200 --seed 7   every request as it is sent: -- --trace
## What a modified client may send, with a real NetServer and real clients. First the requests that once broke the server,
## one by one: `_room_ready("")` from a peer in no room, joining the room the peer is alone in, a login on a connection
## that was taken over, summaries whose fields have the wrong type, quest events with made-up ids, stored progress of the
## wrong shape, a look whose lanyard is no bool, Song tấu requests for songs nobody can share and a Google token that is
## no JSON. Then seeded rounds of requests in any order: valid ones, valid ones with a field changed, and nonsense, from
## peers that are not logged in, in no room or in a room. The requests are emitted on the server's own signals, and the
## clock and the match ticks are the test's, so a seed repeats the kinds and the
## order of the requests; room codes, peer ids and network timing still differ between runs.
## A script error fails the round that caused it, named by its seed and its last requests; so does a member whose room or
## name is gone, a room over its size, or anything the server still holds for a peer that left.

const ROUNDS := 8
const SEED := 20261225
const REQUESTS := 220
## Requests between two waits for the clients' answers.
const BATCH := 20
const NAMES: Array[String] = ["Khach A", "Khach B", "Khach C", "Khach D"]
const MAX_PLAYERS := 3
const PIANO := &"loc_piano_toa_a"
const PIANO_AT := Vector2(664, 512)
const LEVEL_A := &"level_toa_a"
const LEVEL_POOL := &"level_toa_a_f2"
const SONG := &"song_ode_to_joy_v2"
const KEY := "song_ode_to_joy_v2:hard"
const PIANO_PARAMS: PianoParams = preload("res://data/minigames/piano/piano.tres")
const SHOOTOUT: ShootoutParams = preload("res://data/minigames/basketball/shootout.tres")
const COURT := &"loc_basketball_court_1"
const LEVELS: Array[StringName] = [&"", &"", LEVEL_A, LEVEL_POOL, &"level_toa_c_classroom", &"private", &"level_nowhere"]
const TEXTS: Array[String] = ["", " ", "a", "Khach A", "khach b", "UIT", "UIT2", "uit", "K7F2QA", "null", "../..", "%s %d",
		"Chào Khach B!", "\u200b\u0007", "🙂🙂", "-1", "1e999", "{}", "[]", "x:y:z"]
const NUMBERS: Array[int] = [0, 1, -1, 2, 3, 5, 17, 255, 1000, -1000, 2147483647, -2147483648, 9223372036854775807]


## Collects the errors printed while it is added.
class PrintedErrors extends Logger:
	var script_errors: Array[String] = []
	var errors: int = 0

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
			error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			script_errors.append("%s:%d %s: %s%s" % [file.get_file(), line, function, code, rationale])
		elif error_type == ERROR_TYPE_ERROR:
			errors += 1


var printed := PrintedErrors.new()
var rng := RandomNumberGenerator.new()
var server: NetServer
var clients: Array[Dictionary] = []
## The clocks of the server: seconds, and Unix seconds.
var uptime := [1000.0]
var unix := [1_800_000_000]
## The requests of the round, the newest last.
var trail: Array[String] = []
var trace: bool = false
## Peers whose client has not answered the last wait yet (_settle).
var _awaited: Dictionary[int, bool] = {}
## Peers whose answer to the last wait reached the server.
var _heard: Dictionary[int, bool] = {}
var _throws: Dictionary = {}


func run_tests() -> void:
	# The rounds say "ready" for a client that has not even heard yet that it joined. When it was in that room before, the
	# players then arrive in the frame in which its old room, of the same name, is still being freed, and its engine puts them
	# there. A real client says "ready" once the new room is there (NetLobby._joined), so the old one is gone by the answer.
	for told: String in ["ERR_INVALID_DATA (scene_replication_interface.cpp:649)", "ERR_ALREADY_IN_USE (scene_replication_interface.cpp:625)",
			"Ignoring delta for non-authority or invalid synchronizer. (scene_replication_interface.cpp:781)",
			"Condition \"!node\" is true. Continuing. (scene_replication_interface.cpp:85)"]:
		allow_error(told, "a client of this suite whose ready the server had before the client joined")
	OS.add_logger(printed)
	var args := OS.get_cmdline_user_args()
	trace = args.has("--trace")
	_throws = ShootoutThrows.summary_of(SHOOTOUT, [ShootoutRules.Grade.SWISH, ShootoutRules.Grade.MISS, ShootoutRules.Grade.SWISH])
	_start()
	await _test_known()
	await _stop()
	var first := _argument(args, "--seed", SEED)
	for index in _argument(args, "--rounds", ROUNDS):
		_start()  # a round starts with a new server, so that its seed alone repeats it
		await _round(first + index)
		await _stop()
	OS.remove_logger(printed)


func _argument(args: PackedStringArray, flag: String, fallback: int) -> int:
	var at := args.find(flag)
	return args[at + 1].to_int() if at >= 0 and at + 1 < args.size() else fallback


func _start() -> void:
	server = NetTestSupport.start_server(self, MAX_PLAYERS)
	uptime[0] = 1000.0
	unix[0] = 1_800_000_000
	server.uptime = func() -> float: return uptime[0]
	server.empty_room_grace = 0.5
	server.google_keys.fetch_enabled = false
	server.scores.clock = func() -> int: return unix[0]
	server.scores.uptime = server.uptime
	server.match_hub.lobbies.clock = server.scores.clock
	server.meets.uptime = server.uptime
	server.piano.clock = server.uptime
	server.piano_duet.clock = server.uptime
	server.classroom.clock = func() -> int: return int(uptime[0] * 1000.0)
	server.classroom.rng.seed = SEED
	(server.scores.games[ShootoutRules.GAME_ID] as ShootoutScoreGame).log_line = func(_line: String) -> void: pass
	# The rounds tick these themselves (_run_ticks).
	for tick: Callable in [server.match_hub.tick, server.classroom.tick, server.meets.tick]:
		physics_frame.disconnect(tick)
	for index in NAMES.size():
		var client := NetTestSupport.make_client(self, "Fuzz%d" % index)
		var net := client.net as NetClient
		net.set_process(false)  # only the requests below
		(client.lobby as NetLobby).pong_received.connect(func() -> void:
			if net.api != null and _awaited.has(net.api.get_unique_id()):
				_awaited.erase(net.api.get_unique_id())
				(client.lobby as NetLobby).send_ping())
		clients.append(client)
	server.lobby.ping_received.connect(func(peer: int) -> void: _heard[peer] = true)


func _stop() -> void:
	NetTestSupport.cleanup(server, clients)
	clients.clear()
	await ticks(2)


# --- requests that once broke the server ---

func _test_known() -> void:
	await _connect_all()
	var a := _id(0)
	_quietly("_room_ready(\"\") before the login", func() -> void: server.lobby.room_ready.emit(a, ""))
	for index in NAMES.size():
		server.lobby.login_requested.emit(_id(index), NetLobby.LOGIN_DEV, NAMES[index])
	check_eq(server.login.logged_in_peers().size(), NAMES.size(), "Everybody logs in")
	_quietly("and after it, in no room", func() -> void: server.lobby.room_ready.emit(a, ""))
	_test_google_token()
	_test_lanyard()
	await _join(0, RoomRules.PUBLIC_CODE)
	_test_piano_summary(a)
	_test_npc_seconds(a)
	_test_shootout_summary(a)
	_test_quest_ids(a)
	_test_duet_songs(a)
	await _test_stored_progress()
	await _test_rejoin()
	await _test_taken_over()


## Runs `action`: no script error may come of it.
func _quietly(what: String, action: Callable) -> void:
	var before := printed.script_errors.size()
	action.call()
	check(printed.script_errors.size() == before, "%s: no script error (%s)" % [what, ", ".join(printed.script_errors.slice(before))])


func _test_lanyard() -> void:
	var catalog: AvatarCatalog = load("res://data/avatar/avatar_catalog.tres")
	for worn: Variant in [1, "yes", [], {}, null]:
		var data: Dictionary = JSON.parse_string(AvatarLook.new().to_json())
		data["lanyard"] = worn
		_quietly("A look whose lanyard is %s" % var_to_str(worn), func() -> void:
			var look := AvatarLook.from_json(JSON.stringify(data), catalog, true)
			check(look != null and not look.lanyard, "is read, without a lanyard"))


func _test_google_token() -> void:
	var text := GoogleIdToken.base64url_encode("not json".to_utf8_buffer())
	var token := "%s.%s.%s" % [text, GoogleIdToken.base64url_encode("{}".to_utf8_buffer()), text]
	var before := printed.errors
	check_eq(GoogleIdToken.key_id(token), "", "A token whose header is no JSON has no key")
	check_eq(GoogleIdToken.verify(token, {}, "client", 0.0, "nonce").reason, GoogleIdToken.Reason.MALFORMED, "and is malformed")
	check_eq(printed.errors - before, 0, "without an engine error in the server's log")


## Opens a round for the peer where it stands, and lets its time pass; the piano's round has heard every note.
func _play(peer: int, game: String, place: StringName, variant: String) -> void:
	server.scores.open_round(peer, game, String(place), variant)
	var round_open := server.scores._round_of(peer)
	if round_open.is_empty():
		return
	unix[0] += server.scores.games[game].min_seconds(variant) + 5
	if game == PianoRules.GAME_ID:
		var notes := PackedInt32Array()
		for note: Vector3i in PianoChart.load_song(SONG).notes(&"hard"):
			notes.append_array([note.x, note.z])
		round_open["notes"] = notes


## Puts the peer's figure somewhere, as if it had walked there.
func _stand(peer: int, level: StringName, at: Vector2) -> void:
	var node := _node(peer)
	if node != null and not node.on_bench:
		node.level_id = level
		node.net_position = at


func _test_piano_summary(peer: int) -> void:
	_stand(peer, LEVEL_A, PIANO_AT)
	var answers: Array = []
	var on_saved := func(who: int) -> void: answers.append(who)
	server.scores.round_saved.connect(on_saved)
	for wrong: Variant in [[], {}, null]:
		_play(peer, PianoRules.GAME_ID, PIANO, KEY)
		var summary := _piano_summary().merged({"winner": wrong, "my_team": wrong})
		_quietly("A piano summary whose winner is %s" % str(wrong), func() -> void:
			server.lobby.round_finish_requested.emit(peer, PianoRules.GAME_ID, JSON.stringify(summary)))
	check_eq(answers, [peer, peer, peer], "A saved round is always told to the daily challenges and the ĐRL")
	for wrong: Variant in [[], null, "1"]:
		_play(peer, PianoRules.GAME_ID, PIANO, KEY)
		_quietly("A piano summary whose accuracy is %s" % str(wrong), func() -> void:
			server.lobby.round_finish_requested.emit(peer, PianoRules.GAME_ID, JSON.stringify(_piano_summary().merged({"accuracy": wrong}, true))))
	check_eq(answers.size(), 3, "and is refused")
	server.scores.round_saved.disconnect(on_saved)


func _test_npc_seconds(peer: int) -> void:
	var game := NpcMatchScoreGame.BASKETBALL
	_stand(peer, &"", _centre(game, COURT))
	for row: Array in [["[]", 0], ["{}", 0], ["null", 0], ["1e999", ServerScores.MAX_ROUND_SECONDS], ["-5", 0], ["93.7", 93]]:
		_play(peer, game, COURT, "normal")
		var json := JSON.stringify(_npc_summary(21, 15)).replace("\"seconds\":90", "\"seconds\":" + str(row[0]))
		_quietly("A match against the computer that lasted %s seconds" % row[0], func() -> void:
			server.lobby.round_finish_requested.emit(peer, game, json))
		var kept := server.accounts.last_detail(server.login.account_of(peer), game, "normal")
		check(int(kept.get("seconds", -1)) == int(row[1]) and int(kept.get("against", -1)) == 15 and kept.get("stats", {}).get("shots") == 12.0,
				"is saved with its statistics (%s)" % kept)


func _test_shootout_summary(peer: int) -> void:
	_stand(peer, &"", _centre(ShootoutRules.GAME_ID, COURT))
	var game := server.scores.games[ShootoutRules.GAME_ID] as ShootoutScoreGame
	var lines: Array[String] = []
	var quiet := game.log_line
	game.log_line = func(line: String) -> void: lines.append(line)
	_play(peer, ShootoutRules.GAME_ID, COURT, "")
	_quietly("A Ném bóng summary whose makes are a list", func() -> void:
		server.lobby.round_finish_requested.emit(peer, ShootoutRules.GAME_ID, JSON.stringify(_throws.merged({"makes": []}, true))))
	game.log_line = quiet
	check(lines.size() == 1 and lines[0].contains("(makes)"), "is logged as differing from the replay (%s)" % [lines])
	check_eq(server.accounts.best_score(server.login.account_of(peer), ShootoutRules.GAME_ID, 0), int(_throws.points), "and saved as the replay counts it")


func _test_quest_ids(peer: int) -> void:
	var state := server.progress.state_of(peer)
	state.event_counts.clear()
	for index in 100:
		for kind: StringName in ServerProgress.EVENT_KINDS:
			server.lobby.quest_event_reported.emit(peer, String(kind), "made_up_%d" % index)
	var kept := 0
	for counts: Dictionary in state.event_counts.values():
		kept += counts.size()
	check_eq(kept, 0, "Quest events with made-up ids are not remembered")
	_stand(peer, &"", ServerProgress.SPOTS[&"npc_gate_guard"][1])
	server.lobby.quest_event_reported.emit(peer, "talked_to", "npc_gate_guard")
	check_eq(state.step_of(ServerProgress.FIRST_QUEST), 1, "The guard's talk still counts")


func _test_duet_songs(peer: int) -> void:
	_stand(peer, LEVEL_A, PIANO_AT)
	var room := server.lobby.room(server.room_of(peer))
	for index in int(ServerPianoDuet.BURST):
		check(server.piano_duet._limit.has_token(peer, uptime[0]), "Song tấu request %d may be looked at" % (index + 1))
		room.piano_duet_asked.emit(peer, PianoDuet.Ask.OPEN, "song_ode_to_joy_v2:bogus")
	check(not server.piano_duet._limit.has_token(peer, uptime[0]), "Requests for songs nobody can share spend the limit too: their charts are not read forever")
	server.piano_duet._limit.forget(peer)


## Progress in the database that is not as this version writes it: the good parts are kept.
func _test_stored_progress() -> void:
	var peer := _id(3)
	var account := server.login.account_of(peer)
	var steps := '"quest_status":{"quest_orientation_day":%s},"quest_step":{"quest_orientation_day":%s}'
	for row: Array in [['{"items":["item_student_card"],"flags":null,"visited":7,%s}' % (steps % ["1", "1"]), 1],
			['{"items":["item_student_card"],"flags":{},"visited":"x",%s}' % (steps % ["1", "[]"]), 0],
			['{"items":["item_student_card"],"flags":[],"visited":[null],%s}' % (steps % ["1", "99"]), 99]]:
		server.accounts.set_progress(account, row[0])
		_quietly("Stored progress %s" % row[0], func() -> void: server.progress.load_player(peer))
		var state := server.progress.state_of(peer)
		check(state.items == ([&"item_student_card"] as Array[StringName]) and state.step_of(ServerProgress.FIRST_QUEST) == row[1],
				"keeps its items and its step %d (%s, %d)" % [row[1], state.items, state.step_of(ServerProgress.FIRST_QUEST)])
	var tracker: QuestTracker = server.progress._players[peer][2]
	_quietly("A quest whose step is past its end", func() -> void:
		check(not tracker.record_event(QuestTracker.TALKED_TO, &"npc_gate_guard") and tracker.dialogue_for(&"npc_gate_guard") == null
				and tracker.active_objective() == null, "asks for nothing"))
	server.accounts.set_progress(account, '{"items":null}')
	_quietly("Stored items that are no list", func() -> void: server.progress.load_player(peer))
	server.accounts.set_progress(account, "")
	server.progress.load_player(peer)
	await _settle()


## Joining the private room (or the overflow room) the peer is alone in keeps the room, and spawns the peer again.
func _test_rejoin() -> void:
	var peer := _id(0)
	var net := clients[0].net as NetClient
	var joins := record(net.room_joined)
	server.lobby.join_requested.emit(peer, "An", "", true, false)
	await _settle()
	var code := server.room_of(peer)
	check(RoomRules.is_private_code(code) and joins.size() == 1, "A is alone in a private room")
	var node := _node(peer)
	await _rejoin(0, code, code, node)
	check(server.lobby.room(code) != null and server.members(code) == ([peer] as Array[int]), "The room is still there, with A in it")
	server.max_players = 1
	await _join(1, RoomRules.PUBLIC_CODE)
	await _join(2, RoomRules.PUBLIC_CODE)
	check(server.room_of(_id(1)) == "UIT" and server.room_of(_id(2)) == "UIT2", "UIT is full: C is alone in UIT2")
	await _rejoin(2, RoomRules.PUBLIC_CODE, "UIT2", _node(_id(2)))
	server.max_players = MAX_PLAYERS
	_notice_ends()
	net.disconnect_from_server()
	check(await _until(func() -> bool: return not server.api.get_peers().has(peer)), "A's connection ends")
	check(server.room_of(peer).is_empty() and not server._names.has(peer), "and nothing of A is left in the room")
	await _connect_all()


func _rejoin(index: int, code: String, expected: String, before: RemotePlayer) -> void:
	var peer := _id(index)
	_quietly("Joining %s again" % expected, func() -> void:
		server.lobby.join_requested.emit(peer, "An%d" % index, code, false, false))
	await _settle()
	check_eq(server.room_of(peer), expected, "The peer is in %s" % expected)
	check(_node(peer) != null and _node(peer) != before, "with a new figure")


func _test_taken_over() -> void:
	var old := _id(1)
	var new := _id(0)
	server.lobby.login_requested.emit(new, NetLobby.LOGIN_DEV, NAMES[1])
	check(server.login.is_logged_in(new) and server._taken_over.has(old), "A logs in to B's account: B's connection is taken over")
	server.lobby.login_requested.emit(old, NetLobby.LOGIN_DEV, NAMES[1])
	check(not server.login.is_logged_in(old) and server.login.is_logged_in(new), "B cannot log in again on the connection being closed")
	server.lobby.join_requested.emit(old, "Binh", RoomRules.PUBLIC_CODE, false, false)
	check(await _until(func() -> bool: return not server.api.get_peers().has(old)), "which ends")
	check(server.room_of(old).is_empty() and not server._names.has(old) and not server.login.is_logged_in(old) and server._taken_over.is_empty(),
			"and leaves nothing behind")


# --- seeded rounds ---

func _round(round_seed: int) -> void:
	rng.seed = round_seed
	seed(round_seed)
	trail.clear()
	var errors := printed.script_errors.size()
	var broken := ""
	await _connect_all()
	# Loose limits: the rates have their own suites, and here they would only stop most requests at the door.
	server._join_limit = _loose()
	server._join_tries = _loose()
	server._login_limit = _loose()
	server._query_limit = _loose()
	server.chat._rate = _loose()
	server.friends._limit = _loose()
	server.meets._limit = _loose()
	server.piano._limit = _loose()
	server.piano_duet._limit = _loose()
	server.scores._board_limit = _loose()
	server.classroom._limit = _loose()
	server.match_hub.lobbies._limit = _loose()
	server.match_hub.lobbies._invites = _loose()
	for number in REQUESTS:
		if number % BATCH == 0 or _closing():
			await _settle()
			await _connect_all()
			broken = _broken(true)
		if not broken.is_empty() or printed.script_errors.size() > errors:
			break
		_request()
		broken = _broken(false)
	await _settle()
	for client in clients:
		(client.net as NetClient).disconnect_from_server()
	_notice_ends()
	await _until(func() -> bool: return server.api.get_peers().is_empty())
	await ticks(1)
	if broken.is_empty():
		broken = _left_behind()
	var new_errors := printed.script_errors.slice(errors)
	check(broken.is_empty() and new_errors.is_empty(), "Round of seed %d: %s %s; the last requests:\n\t%s"
			% [round_seed, broken, new_errors, "\n\t".join(trail.slice(-8))])


## The end of a client is now and then not seen on its socket; the heartbeat finds it (HEARTBEAT_INTERVAL, 30 s).
func _notice_ends() -> void:
	for peer in server.api.get_peers():
		(server.api.multiplayer_peer as WebSocketMultiplayerPeer).get_peer(peer).heartbeat_interval = 0.2


## Whether the server is closing a connection: the client is not there to answer any more.
func _closing() -> bool:
	return Array(server.api.get_peers()).any(func(peer: int) -> bool: return not _is_open(peer))


func _is_open(peer: int) -> bool:
	return (server.api.multiplayer_peer as WebSocketMultiplayerPeer).get_peer(peer).get_ready_state() == WebSocketPeer.STATE_OPEN


func _loose() -> RateLimit:
	return RateLimit.new(1e6, 1e6)


## What is wrong with the server's members now, or "". `settled`: the closed connections are gone.
func _broken(settled: bool) -> String:
	var sizes := {}
	for peer in server._room_of:
		var code := server._room_of[peer]
		sizes[code] = int(sizes.get(code, 0)) + 1
		if server.lobby.room(code) == null:
			return "member %d is in room %s, which is gone" % [peer, code]
		if not server._names.has(peer):
			return "member %d of %s has no name" % [peer, code]
		if sizes[code] > MAX_PLAYERS:
			return "%s has more than %d members" % [code, MAX_PLAYERS]
		if not server.login.is_logged_in(peer):
			return "member %d of %s is not logged in" % [peer, code]
	if settled:
		for peer in server.login.logged_in_peers():
			if not server.api.get_peers().has(peer):
				return "%d is logged in without a connection" % peer
	return ""


## What the server still holds once everybody has left, or "".
func _left_behind() -> String:
	var hub := server.match_hub
	var held := {"_room_of": server._room_of, "_names": server._names, "_taken_over": server._taken_over, "_last_seen": server._last_seen,
			"_unplaced": server._unplaced, "_arriving": server._arriving, "_stamps": server._stamps, "_move_budget": server._move_budget,
			"_campus_position": server._campus_position, "_connected_at": server._connected_at, "_login_refusals": server._login_refusals,
			"accounts": server.login._account_of, "logins": server.login._pending, "nonces": server.login._nonce_of, "quiet": hub._quiet,
			"progress": server.progress._players, "boards": server.scores._boards_sent, "piano": server.piano._sessions,
			"applause": server.piano._applause, "guests": server.piano._guests, "duets": server.piano_duet._waiting,
			"partners": server.piano_duet._partners, "seats": hub.lobbies._by_peer, "busy": hub.lobbies._busy}
	for part: String in held:
		if not held[part].is_empty():
			return "%s still holds %s" % [part, held[part]]
	return ""


func _connect_all() -> void:
	for client in clients:
		var net := client.net as NetClient
		if not net.is_online() or not server.api.get_peers().has(net.api.get_unique_id()):
			net.connect_to(NetTestSupport.url(server))
	for client in clients:
		var net := client.net as NetClient
		if not await _until(func() -> bool: return net.is_online() and server.api.get_peers().has(net.api.get_unique_id())):
			check(false, "A client connects")


## Waits until every client has read what the server sent and the server has read the answers (a joined client says
## that its room is ready), and until the connections being closed are gone.
func _settle() -> void:
	_heard.clear()
	_awaited.clear()
	var open: Array[int] = []
	for index in clients.size():
		var peer := _id(index)
		if peer != 0 and server.api.get_peers().has(peer) and _is_open(peer) and not server._taken_over.has(peer):
			open.append(peer)
			_awaited[peer] = true
			server.lobby.send_pong(peer)
	await _until(func() -> bool:
		return open.all(func(peer: int) -> bool: return _heard.has(peer) or not server.api.get_peers().has(peer)))
	await _until(func() -> bool: return server._taken_over.is_empty() and not _closing())


func _until(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)


## The peer of client `index`, or 0 while it has no connection.
func _id(index: int) -> int:
	var net := clients[index].net as NetClient
	return net.api.get_unique_id() if net.is_online() else 0


func _node(peer: int) -> RemotePlayer:
	var room := server.lobby.room(server.room_of(peer)) if not server.room_of(peer).is_empty() else null
	return room.player_node(peer) if room != null else null


func _join(index: int, code: String) -> void:
	server.lobby.join_requested.emit(_id(index), "An%d" % index, code, false, false)
	await _settle()


## The middle of place `place` of `game`.
func _centre(game: String, place: StringName) -> Vector2:
	return _areas(game).areas[place].get_center()


func _areas(game: String) -> CourtAreas:
	var rules := server.scores.games[game]
	if rules is ShootoutScoreGame:
		return (rules as ShootoutScoreGame).courts
	return (rules as PianoScoreGame).places if rules is PianoScoreGame else (rules as NpcMatchScoreGame)._places


# --- one request ---

func _request() -> void:
	var peer := _id(rng.randi_range(0, clients.size() - 1))
	if peer == 0:
		return
	if not server.login.is_logged_in(peer) and rng.randf() < 0.6:
		_send("login", server.lobby.login_requested, [peer, NetLobby.LOGIN_DEV, NAMES[_index_of(peer)]])
		return
	if server.room_of(peer).is_empty() and rng.randf() < 0.5:
		_send("join", server.lobby.join_requested, [peer, "An%d" % _index_of(peer), _pick(["UIT", "UIT", "", _some_code()]), false, false])
		_send("ready", server.lobby.room_ready, [peer, server.room_of(peer)])
		return
	match rng.randi_range(0, 15):
		0:
			_request_room(peer)
		1:
			_request_login(peer)
		2:
			_request_account(peer)
		3:
			_request_quest(peer)
		4, 5:
			_request_move(peer)
		6, 7:
			_request_round(peer)
		8:
			_request_chat(peer)
		9:
			_request_piano(peer)
		10:
			_request_class(peer)
		11, 12:
			_request_match(peer)
		13:
			_request_table(peer)
		14:
			_request_friends(peer)
		15:
			_run_ticks()


## Emits a server signal, as the RPC of a client does.
func _send(what: String, sig: Signal, arguments: Array) -> void:
	trail.append("%s %s" % [what, str(arguments).left(400)])
	if trace:
		print(trail[-1])
	sig.emit.callv(arguments)


func _request_room(peer: int) -> void:
	if rng.randf() < 0.3:
		_send("ready", server.lobby.room_ready, [peer, _pick([server.room_of(peer), "", _some_code(), _text()])])
		return
	var own := server.room_of(peer)
	_send("join", server.lobby.join_requested, [peer, _pick(["An%d" % _index_of(peer), "An0", _text()]),
			_pick([own, own, "UIT", _some_code(), _text()]), rng.randf() < 0.25, rng.randf() < 0.5])
	if rng.randf() < 0.7:
		_send("ready", server.lobby.room_ready, [peer, server.room_of(peer)])


func _request_login(peer: int) -> void:
	match rng.randi_range(0, 5):
		0:  # the account of somebody else, who may ask for something on the connection being closed
			var name := NAMES[rng.randi_range(0, NAMES.size() - 1)]
			if server.login.is_logged_in(peer):
				_send("logout", server.lobby.logout_requested, [peer])
				_send("login", server.lobby.login_requested, [peer, NetLobby.LOGIN_DEV, name])
			else:
				_send("login", server.lobby.login_requested, [peer, NetLobby.LOGIN_DEV, name])
				for old: int in server._taken_over:
					_send("login", server.lobby.login_requested, [old, NetLobby.LOGIN_DEV, name])
					_send("join", server.lobby.join_requested, [old, "An", "UIT", false, false])
		1:
			var token := "%s.%s.%s" % [_part(), _part(), _part()]
			_send("login", server.lobby.login_requested, [peer, NetLobby.LOGIN_GOOGLE, token])
		2:
			_send("login", server.lobby.login_requested, [peer, _pick([NetLobby.LOGIN_SESSION, NetLobby.LOGIN_DEV, _text()]), _text()])
		3:
			if server.login.is_logged_in(peer):
				var bad := JSON.stringify(_mutate(JSON.parse_string(server.progress.state_of(peer).to_progress_json())))
				trail.append("stored progress %s" % bad)
				server.accounts.set_progress(server.login.account_of(peer), bad)
				server.progress.load_player(peer)
		_:
			_send("rooms", server.lobby.rooms_requested, [peer])


## A part of a token: base64url of an object, or of text that is none.
func _part() -> String:
	var claims := {"alg": "RS256", "kid": "k1", "iss": "accounts.google.com", "sub": "1"}
	return GoogleIdToken.base64url_encode((JSON.stringify(_mutate(claims)) if rng.randf() < 0.7 else "not json").to_utf8_buffer())


func _request_account(peer: int) -> void:
	var look := JSON.stringify(_mutate(JSON.parse_string(AvatarLook.new().to_json())))
	match rng.randi_range(0, 19):
		0:
			_send("logout", server.lobby.logout_requested, [peer])
			_request_late(peer)
		1:
			_send("logout everywhere", server.lobby.logout_everywhere_requested, [peer])
			_request_late(peer)
		2:
			_send("delete account", server.lobby.account_deletion_requested, [peer])
			_request_late(peer)
		3, 4, 5, 6, 7, 8, 9:
			_send("profile", server.lobby.profile_save_requested, [peer, _pick(["An%d" % _index_of(peer), _text()]), _pick(["major_se", _text()]),
					_pick([AvatarLook.new().to_json(), look, _text()])])
		10, 11, 12, 13:
			_send("card", server.lobby.profile_requested, [peer, _somebody()])
		14, 15:
			_send("check-in", server.lobby.checkin_reported, [peer])
		16, 17:
			_send("discord", _pick([server.lobby.discord_link_requested, server.lobby.discord_cancel_requested, server.lobby.discord_unlink_requested]), [peer])
		_:
			_send("discord", _pick([server.lobby.discord_visibility_requested, server.lobby.discord_roles_requested]), [peer, rng.randf() < 0.5])


## What was on its way when the server closed the connection.
func _request_late(peer: int) -> void:
	match rng.randi_range(0, 5):
		0:
			_request_room(peer)
		1:
			_request_quest(peer)
		2:
			_request_round(peer)
		3:
			_request_friends(peer)
		4:
			_send("login", server.lobby.login_requested, [peer, NetLobby.LOGIN_DEV, NAMES[0]])


func _request_quest(peer: int) -> void:
	var id := _pick([String(_pick(ServerProgress.SPOTS.keys())), String(_pick(QuickTravel.TARGETS.keys())), "item_uit_shirt", _text()]) as String
	var kind := _pick(["talked_to", "talked_to", "visited", "photographed", "equipped", "played", NetLobby.TRAVEL, _text()]) as String
	if ServerProgress.SPOTS.has(StringName(id)) and rng.randf() < 0.7:
		_place(peer, ServerProgress.SPOTS[StringName(id)][0], ServerProgress.SPOTS[StringName(id)][1])
	if rng.randf() < 0.2:
		kind = NetLobby.MEASURE
		id = JSON.stringify(_mutate({"load": 1200, "link": "room", "fps": 60, "ping": 40, "ping95": 90}))
	_send("quest event", server.lobby.quest_event_reported, [peer, kind, id])


## Puts the peer's figure somewhere (_stand); the trail says so.
func _place(peer: int, level: StringName, at: Vector2) -> void:
	trail.append("%d stands in '%s' at %s" % [peer, level, at])
	_stand(peer, level, at)


func _request_move(peer: int) -> void:
	var room := _room_for(peer)
	var node := _node(peer)
	if room == null:
		return
	match rng.randi_range(0, 3):
		0:
			_send("level", room.level_submitted, [peer, _pick(LEVELS)])
		1:
			var anchor := _pick(NetServer.BENCHES.anchors.keys()) as String
			var level := anchor.get_slice("/", 0)
			_place(peer, &"" if level == "campus" else StringName(level), NetServer.BENCHES.anchors[anchor])
			_send("bench", room.bench_submitted, [peer, _pick([anchor + ".0", anchor + ".1", anchor, "", _text()]), _pick([1, 1, 2, _number()])])
		_:
			var from := node.net_position if node != null else Vector2.ZERO
			_send("position", room.position_submitted, [peer, _pick([from + Vector2(rng.randf_range(-9, 9), 3), Vector2(NAN, 0), Vector2(INF, -INF),
					Vector2(1e30, 5), Vector2(_number(), _number())]), _pick([uptime[0], NAN, -1.0, 1e300])])


func _request_round(peer: int) -> void:
	var game := _pick(server.scores.games.keys()) as String
	if game == ClassRules.GAME_ID or rng.randf() < 0.1:
		_send("open round", server.lobby.round_open_requested, [peer, _pick([game, _text()]), _text(), _text()])
		_send("finish round", server.lobby.round_finish_requested, [peer, game, _text()])
		_send("board", server.lobby.board_requested, [peer, game, _text(), _pick([ClassRules.VARIANT, _text()])])
		return
	var areas := _areas(game)
	var place := PIANO if game == PianoRules.GAME_ID else _pick(areas.areas.keys()) as StringName
	var level: StringName = (areas as PianoPlaces).levels.get(place, &"") if areas is PianoPlaces else &""
	var variant := ""
	var summary := {}
	match game:
		PianoRules.GAME_ID:
			variant = KEY
			summary = _piano_summary()
		ShootoutRules.GAME_ID:
			summary = _throws
		_:
			variant = _pick(Array(NpcMatchScoreGame.LEVELS))
			summary = _npc_summary(11, 5) if game in [BadmintonScoreGame.GAME, PingpongScoreGame.GAME] else _npc_summary(8, 5)
			summary.difficulty = variant
	if rng.randf() < 0.9:
		_place(peer, level, areas.areas[place].get_center())
	trail.append("%d plays %s %s" % [peer, game, variant])
	_play(peer, game, place, variant)
	if rng.randf() < 0.8:
		summary = _mutate(summary)
	var json := JSON.stringify(summary)
	_send("finish round", server.lobby.round_finish_requested, [peer, game, _pick([json, json, json, json.left(-1), _text()])])
	if rng.randf() < 0.3:
		_send("finish round", server.lobby.round_finish_requested, [peer, game, json])
	_send("board", server.lobby.board_requested, [peer, game, String(place), variant])


func _piano_summary() -> Dictionary:
	var total := PianoChart.load_song(SONG).note_count(&"hard")
	return {"total": total, "perfect": total, "good": 0, "miss": 0, "stray": 0, "max_combo": total,
			"score": PianoRules.best_score(total, 0, PIANO_PARAMS), "accuracy": PianoRules.accuracy(total, 0, total, 0, PIANO_PARAMS),
			"song": String(SONG), "difficulty": "hard"}


func _npc_summary(mine: int, theirs: int) -> Dictionary:
	return {"score": [mine, theirs], "my_team": 0, "winner": 0, "difficulty": "normal", "seconds": 90, "stats": {"shots": 12},
			"opponent_stats": {"shots": 9}}


func _request_chat(peer: int) -> void:
	var room := _room_for(peer)
	if room != null:
		_send("chat", room.chat_submitted, [peer, _text(), _pick([0, 1, 2, _number()])])


func _request_piano(peer: int) -> void:
	var room := _room_for(peer)
	if room == null:
		return
	if rng.randf() < 0.7:
		_place(peer, LEVEL_A, PIANO_AT)
	var key := _pick([KEY, KEY, "song_ode_to_joy_v2:easy", "song_ode_to_joy_v2:bogus", _text()]) as String
	match rng.randi_range(0, 5):
		0:
			_send("open round", server.lobby.round_open_requested, [peer, PianoRules.GAME_ID, String(PIANO), key])
			_send("piano", room.piano_session_submitted, [peer, true, _number(), key])
		1:
			_send("piano", room.piano_session_submitted, [peer, rng.randf() < 0.5, _number(), key])
		2:
			_send("notes", room.piano_notes_submitted, [peer, _integers(rng.randi_range(0, 40))])
		3:
			_send("clap", room.piano_clap_submitted, [peer, _somebody()])
		_:
			_send("duet", room.piano_duet_asked, [peer, rng.randi_range(-1, 4), key])


func _request_class(peer: int) -> void:
	var room := _room_for(peer)
	if room == null:
		return
	var places := ServerClassroom.PLACES
	var seat := rng.randi_range(0, 3)
	if rng.randf() < 0.8:
		_place(peer, places.level_id, places.seats[seat])
	_send("sit", room.classroom.sit_requested, [peer, _pick([seat, seat, seat, _number()])])
	var session: ClassSession = server.classroom.session(server.room_of(peer))
	for index in rng.randi_range(0, 6):
		var state := {"run": 0, "number": 0}
		if session != null:
			state = {"run": session.run_id, "number": session.number}
		_send("class", room.classroom.action_requested, [peer, _pick([state.run, state.run, _number()]), _pick([state.number, state.number, _number()]),
				_pick([ClassRules.Action.JOIN, ClassRules.Action.LOCK, rng.randi_range(-1, 10)]), _pick([rng.randi_range(-1, 4), _number()])])
		_pass(rng.randf_range(0.0, 20.0))
		server.classroom.tick()
	if rng.randf() < 0.3:
		_send("stand", _pick([room.classroom.stand_requested, room.classroom.state_requested]), [peer])


func _request_match(peer: int) -> void:
	var room := _room_for(peer)
	if room == null:
		return
	var game := _pick(["match", "badminton", "pool", "football"]) as String
	var wire := room.get(game) as NetMatch
	var areas := _areas({"match": ShootoutRules.GAME_ID, "badminton": BadmintonScoreGame.GAME, "pool": PoolScoreGame.GAME,
			"football": NpcMatchScoreGame.FOOTBALL}[game])
	var court := areas.areas.keys()[0] as StringName
	if rng.randf() < 0.4:
		# Members open the same court and start. A room here is too small for a 2v2 at the court: only _request_table
		# starts one, by its code.
		var mode := "friend_1v1"
		if game == "football":
			mode = String(_pick([FivesRules.MODE] + FivesRules.COOP.keys()))
		for member in server.members(server.room_of(peer)).slice(0, FivesRules.SEATS if mode == String(FivesRules.MODE) else 2):
			_place(member, LEVEL_POOL if game == "pool" else &"", areas.areas[court].get_center())
			_send(game + " open", wire.open_requested, [member, String(court), mode])
			_send(game + " team", wire.team_requested, [member, rng.randi_range(0, 1)])
			_send(game + " ready", wire.ready_requested, [member, true])
		for member in server.members(server.room_of(peer)):
			_send(game + " start", wire.start_requested, [member])
	for index in rng.randi_range(1, 5):
		match rng.randi_range(0, 11):
			0:
				_send(game + " open", wire.open_requested, [peer, _pick([String(court), _text()]), _pick(["friend_1v1", "ranked_1v1", "team_2v2", "friend_2v2", "coop_hard", _text()])])
			1:
				_send(game + " team", wire.team_requested, [peer, _number()])
			2:
				_send(game + " ready", wire.ready_requested, [peer, rng.randf() < 0.7])
			3:
				_send(game + " start", wire.start_requested, [peer])
			4:
				_send(game + " leave", wire.leave_requested, [peer])
			5:
				_send(game + " watch", wire.spectate_requested, [peer, _pick([String(court), _text()]), rng.randf() < 0.7])
			6:
				_send(game + " invite", wire.invite_requested, [peer, _somebody()])
			7:
				_send(game + " rating", wire.rating_requested, [peer])
			_:
				_send(game + " input", wire.input_received, [peer, _pick([index, index + 1, _number()]), _pick([0, 1, _number()]), _integers(rng.randi_range(0, 24))])
	_run_ticks()


func _request_table(peer: int) -> void:
	var wire := server.lobby.get_node("Matches") as NetMatchLobby
	var game := _pick(NetMatchLobby.NAMES.keys()) as String
	var areas := _areas(ServerMatchLobbies.PLACES[game])
	var court := areas.areas.keys()[0] as StringName
	var lobbies := server.match_hub.lobbies
	if rng.randf() < 0.6 and lobbies.match_of(peer) == null:
		_place(peer, LEVEL_POOL if game in [NetMatchLobby.POOL, NetMatchLobby.PP] else &"", areas.areas[court].get_center())
		_send("table", wire.requested, [peer, NetMatchLobby.Action.CREATE, String(court), _pick([0, FivesRules.SEATS]), game])
		var table := lobbies.match_of(peer)
		var other := _somebody()
		if table != null and other != peer:
			# A five-a-side table (football, four seats) needs everybody.
			for guest: int in (server.login.logged_in_peers() if table.ready.size() == FivesRules.SEATS else [other]):
				if guest != peer:
					_send("table", wire.requested, [guest, NetMatchLobby.Action.JOIN, table.code, 0, game])
			_send("table", wire.requested, [peer, NetMatchLobby.Action.START, "", 0, game])
	for index in rng.randi_range(1, 5):
		var seat := lobbies.match_of(peer)
		var round_id := seat.round_id if seat != null else 0
		var code := seat.code if seat != null else ""
		_send("table", wire.requested, [peer, rng.randi_range(-1, NetMatchLobby.Action.size()), _pick([String(court), code, _text()]),
				_pick([0, 1, _somebody(), server.login.account_of(_somebody()), _number()]), game])
		_send("paddle", wire.moved, [peer, _pick([round_id, _number()]), _pick([index, _number()]), _pick([index, _number()]), _number()])
	_run_ticks()


func _request_friends(peer: int) -> void:
	var net := server.lobby.get_node("Friends") as NetFriends
	var other := _somebody()
	var account: int = _pick([server.login.account_of(other), server.login.account_of(other), _number()])
	match rng.randi_range(0, 14):
		0:
			_send("friends", net.list_requested, [peer])
		1, 2:
			_send("ask friend", net.friend_requested, [peer, _pick([server._names.get(other, ""), _text()])])
		3, 4:
			_send("answer friend", net.answered, [peer, account, rng.randf() < 0.8])
		5:
			_send("remove friend", net.removal_requested, [peer, account])
		6:
			_send("block", net.block_requested, [peer, other])
		7:
			_send("unblock", net.unblock_requested, [peer, account])
		8:
			_send("report", net.report_requested, [peer, other, _pick([0, 1, 2, _number()])])
			_send("report whispers", net.whisper_report_requested, [peer, account, _pick([0, 1, 2, _number()])])
		9:
			_send("meet", net.meet_requested, [peer, other, _pick([MeetRules.HERE, MeetRules.PIANO, _text()])])
		10:
			_send("answer meet", net.meet_answered, [peer, _pick([server.meets._next_id - 1, _number()]), rng.randi_range(-1, 4)])
		11, 12:
			_send("whisper", net.whisper_requested, [peer, account, _text(), _pick([0, 1, _number()])])
		13:
			_send("letter", net.letter_requested, [peer, account, _pick([PackedInt32Array([0, 60, 500, 62, 1000, 64, 1500, 65]), _integers(rng.randi_range(0, 9))]),
					_pick([0, 1, _number()])])
			_send("letters", net.letters_requested, [peer])
		14:
			_send("letter heard", net.letter_heard, [peer, _pick([1, 2, _number()])])


func _run_ticks() -> void:
	trail.append("time passes")
	_pass(_pick([0.1, 1.0, 35.0, 700.0]))
	for index in rng.randi_range(1, 12):
		server.match_hub.tick()
	server.classroom.tick()
	server.meets.tick()


func _pass(seconds: float) -> void:
	uptime[0] += seconds
	unix[0] += int(seconds)


# --- values ---

func _index_of(peer: int) -> int:
	for index in clients.size():
		if _id(index) == peer:
			return index
	return 0


func _pick(from: Array) -> Variant:
	return from[rng.randi_range(0, from.size() - 1)]


func _number() -> int:
	return _pick(NUMBERS)


func _integers(count: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for index in count:
		out.append(_pick([rng.randi_range(-3, 200), rng.randi(), _number()]))
	return out


func _text() -> String:
	return "x".repeat(_pick([17, 33, 200, 5000])) if rng.randf() < 0.1 else _pick(TEXTS)


## A peer that is connected, or a number that is none.
func _somebody() -> int:
	return _number() if rng.randf() < 0.1 else _id(rng.randi_range(0, clients.size() - 1))


## The code of a room that is open.
func _some_code() -> String:
	var codes := server._room_of.values()
	return "UIT" if codes.is_empty() else _pick(codes)


## The peer's room, now and then another one: a client may address any room's node. Null when there is none.
func _room_for(peer: int) -> NetRoom:
	return server.lobby.room(_some_code() if rng.randf() < 0.05 or server.room_of(peer).is_empty() else server.room_of(peer))


## A value JSON can hold, of any type.
func _json_value(depth: int = 0) -> Variant:
	match rng.randi_range(0, 11 if depth < 2 else 9):
		0:
			return null
		1:
			return rng.randf() < 0.5
		2:
			return _pick([0.5, -0.5, 1e308, INF, 9e18])
		3, 4:
			return _text()
		5:
			return []
		6:
			return {}
		7, 8, 9:
			return _number()
		10:
			return [_json_value(depth + 1), _json_value(depth + 1)]
	return {_text(): _json_value(depth + 1)}


## `valid` with one or two fields left out, replaced or added.
func _mutate(valid: Dictionary) -> Dictionary:
	var out := valid.duplicate(true)
	for index in rng.randi_range(1, 2):
		var keys := out.keys()
		match rng.randi_range(0, 5) if not keys.is_empty() else 5:
			0:
				out.erase(_pick(keys))
			5:
				out[_pick(["winner", "my_team", "stats", "seconds", "accuracy", _text()])] = _json_value()
			_:
				out[_pick(keys)] = _json_value()
	return out
