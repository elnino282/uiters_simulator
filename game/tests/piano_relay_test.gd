extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/piano_relay_test.gd
## G7, PD-051/056: the piano on the server, with real clients. Scores: a play is opened only at the piano inside Tòa A
## and only for a known song and difficulty; a summary too early or with impossible numbers is refused; an accepted
## one is saved under its song and difficulty (its own leaderboard, apart from the other songs and from Ném bóng) and
## a play graded A gives the headphones; the board names who stands near the piano. A play's hits must be notes the
## client sent during it, near their time in the chart (SEC-02): a full combo sent with no notes, or with them out of
## time, is refused. Relay: the pianist's session and
## notes reach the members in the same level and nobody else, only while a round is open, in small batches at a
## limited rate; a member who walks in gets the running play; leaving ends it. PianoListener plays what arrives in
## rhythm and marks the pianist. RateLimit. The audience (PD-094): a saved song lets each listener in the level clap
## once for a short while; the card and the bubble of the listeners' client (PianoAudience, ClapCard).

const LEVEL := &"level_toa_a"
const PLACE := &"loc_piano_toa_a"
const GAME := PianoRules.GAME_ID
const KEY := "song_ode_to_joy_v2:easy"
const AT_PIANO := Vector2(664, 512)  # the playing spot in front of the piano in toa_a_f1.tscn
const AWAY := Vector2(1000, 600)  # inside Tòa A, well away from the piano
const ELSEWHERE := Vector2(760, 600)  # inside Tòa A, between the steps and the piano
const PARAMS: PianoParams = preload("res://data/minigames/piano/piano.tres")

var now := [1_800_000_000]
## The relay's clock (ServerPiano.clock): the suite runs faster than real time.
var relay_now := [1000.0]


func run_tests() -> void:
	_test_rate_limit()
	await _test_server()


func _test_rate_limit() -> void:
	var limit := RateLimit.new(2.0, 3.0)
	var passed := 0
	for index in 10:
		passed += 1 if limit.allow(&"a", 0.0) else 0
	check_eq(passed, 3, "A burst passes, the rest waits")
	check(limit.allow(&"b", 0.0), "Keys are counted apart")
	check(not limit.allow(&"a", 0.4) and limit.allow(&"a", 0.5), "Tokens come back with time")
	check(limit.allow(&"a", 100.0) and limit.allow(&"a", 100.0) and limit.allow(&"a", 100.0) and not limit.allow(&"a", 100.0), "but never more than the burst")
	limit.forget(&"a")
	check(limit.allow(&"a", 100.0), "A forgotten key starts full")


func _summary(perfect: int, good: int, miss: int, combo: int, score: int, stray: int = 0) -> Dictionary:
	var total := perfect + good + miss
	return {"total": total, "perfect": perfect, "good": good, "miss": miss, "stray": stray, "max_combo": combo, "score": score,
			"accuracy": PianoRules.accuracy(perfect, good, total, stray, PARAMS), "song": "song_ode_to_joy_v2", "difficulty": "easy"}


## Sends the first `hits` notes of the song at their time, as a client does for every hit of a play
## (PianoScreen.note_played → NetClient.send_piano_note), shifted by `shift_ms`: in batches of at most
## NetRoom.PIANO_BATCH_NOTES, a relay second apart (ServerPiano.notes drops larger or faster ones, SEC-H2).
func _send_hits(net: NetClient, hits: int, shift_ms: int = 0) -> void:
	var notes := PianoChart.load_song(&"song_ode_to_joy_v2").notes(&"easy")
	for index in hits:
		net.send_piano_note(notes[index].x + shift_ms, notes[index].z)
		if (index + 1) % NetRoom.PIANO_BATCH_NOTES == 0 or index == hits - 1:
			relay_now[0] += 1.0
			await ticks(8)  # NetClient sends what it holds every 1 / PIANO_SEND_RATE s (6 frames at 60 fps)


## Puts a client inside Tòa A at `at` (interior coordinates), as the shell does through the door.
func _enter(server: NetServer, client: Dictionary, at: Vector2) -> void:
	var net := client.net as NetClient
	var peer_id := net.api.get_unique_id()
	var node := server.lobby.room(RoomRules.PUBLIC_CODE).player_node(peer_id)
	(client.player as Node2D).position = (load("res://data/net/shared_levels.tres") as SharedLevels).entry(LEVEL)
	net.set_level(LEVEL)
	await NetTestSupport.wait_until(self, func() -> bool: return node.level_id == LEVEL)
	(client.player as Node2D).position = at
	await NetTestSupport.wait_until(self, func() -> bool: return node.net_position.distance_to(at) < 2.0)


## Saves one more play of A at the piano (the audience needs a finished song).
func _finish_song(clients: Array, answers: Array) -> void:
	var net := clients[0].net as NetClient
	var count := answers.size()
	var total := PianoChart.load_song(&"song_ode_to_joy_v2").note_count(&"easy")
	net.open_round(GAME, PLACE, KEY)
	await ticks(10)
	now[0] += 40
	await _send_hits(net, total)
	net.finish_round(GAME, _summary(total, 0, 0, total, PianoRules.best_score(total, 0, PARAMS)))
	await NetTestSupport.wait_until(self, func() -> bool: return answers.size() > count)
	await ticks(10)


## A at the piano, B inside Tòa A, C on the campus.
func _test_audience(server: NetServer, clients: Array, answers: Array) -> void:
	var net_a := clients[0].net as NetClient
	var net_b := clients[1].net as NetClient
	var net_c := clients[2].net as NetClient
	var a_id := net_a.api.get_unique_id()
	var b_id := net_b.api.get_unique_id()
	var finished_a := record(net_a.piano_finished_received)
	var finished_b := record(net_b.piano_finished_received)
	var finished_c := record(net_c.piano_finished_received)
	var claps_a := record(net_a.piano_clap_received)
	var claps_b := record(net_b.piano_clap_received)
	var card := (load("res://scenes/ui/clap_card.tscn") as PackedScene).instantiate() as ClapCard
	root.add_child(card)
	var free := [true]
	var shown: Array = []
	var audience := PianoAudience.new(net_b, card, func(_pianist: int) -> bool: return free[0],
			func(peer_id: int) -> void: shown.append(peer_id))
	check(audience != null and not card.visible, "The clap card starts hidden")

	relay_now[0] += 60.0  # the songs saved above are over
	net_b.send_piano_clap(a_id)
	await ticks(15)
	check(claps_a.is_empty(), "Nobody can clap before a song is finished")
	net_a.open_round(GAME, PLACE, KEY)
	net_a.send_piano_session(true, 0, KEY)
	await ticks(15)
	net_b.send_piano_clap(a_id)
	net_a.send_piano_session(false, 500, KEY)
	await ticks(15)
	check(claps_a.is_empty() and finished_b.is_empty() and not card.visible, "nor during a play, and a pause or giving up does not end a song")

	await _finish_song(clients, answers)
	check_eq(finished_b, [[a_id]], "A saved song tells the listener in the level")
	check(finished_a.is_empty() and finished_c.is_empty(), "but not the pianist nor someone on the campus")
	check(card.visible and str(card.get_node("%Text").get(&"text")) == "Minh Khoa vừa đàn xong", "The listener's card names the pianist")
	check((clients[1].player as Node2D).is_inside_tree() and net_b.level_id == LEVEL, "and the listener stays where they are")
	net_c.send_piano_clap(a_id)
	net_a.send_piano_clap(a_id)
	await tap_action(&"piano_clap")
	check(await NetTestSupport.wait_until(self, func() -> bool: return claps_a.size() >= 1 and claps_b.size() >= 1), "V claps")
	net_b.send_piano_clap(a_id)
	await ticks(15)
	check(claps_a == [[a_id, b_id]] and claps_b == [[a_id, b_id]], "The pianist and the level see one clap: not one from the campus, the pianist's own or a second one")
	check(not card.visible and shown == [b_id], "The card goes and the clap shows over the listener")

	await _finish_song(clients, answers)
	relay_now[0] += PianoRules.CLAP_SECONDS + ServerPiano.CLAP_GRACE + 1.0
	net_b.send_piano_clap(a_id)
	await ticks(15)
	check_eq(claps_a.size(), 1, "A clap too late is dropped")
	check(card.visible, "(the next song brought the card back)")
	card._process(PianoRules.CLAP_SECONDS + 0.1)
	check(not card.visible, "The card goes by itself")

	await _finish_song(clients, answers)
	check(card.visible, "Another song, another card")
	net_a.open_round(GAME, PLACE, KEY)
	net_a.send_piano_session(true, 0, KEY)
	check(await NetTestSupport.wait_until(self, func() -> bool: return not card.visible), "The card goes when the pianist plays again")
	net_b.send_piano_clap(a_id)
	await ticks(15)
	check_eq(claps_a.size(), 1, "and a clap then does not reach the pianist")
	net_a.send_piano_session(false, 0, KEY)
	await ticks(10)

	free[0] = false
	await _finish_song(clients, answers)
	check(not card.visible, "No card while the listener is busy")
	server.piano.muted_until = func(_peer: int) -> int: return int(Time.get_unix_time_from_system()) + 60
	net_b.send_piano_clap(a_id)
	await ticks(15)
	check_eq(claps_a.size(), 1, "A player whose chat is locked cannot clap")
	server.piano.muted_until = server.moderation.muted_until
	server.piano.blocked = func(_a: int, _b: int) -> bool: return true
	var told := finished_b.size()
	await _finish_song(clients, answers)
	check_eq(finished_b.size(), told, "The end of a song is not told across a block")
	net_b.send_piano_clap(a_id)
	await ticks(15)
	check_eq(claps_a.size(), 1, "No clap crosses a block")
	server.piano.blocked = server.moderation.is_blocked
	card.free()


func _test_server() -> void:
	var server := NetTestSupport.start_server(self)
	server.scores.clock = func() -> int: return now[0]
	# The relay's rate limit runs on this clock (the suite runs faster than real time).
	server.piano.clock = func() -> float: return relay_now[0]
	var clients: Array = []
	var nets: Array[NetClient] = []
	for branch: String in ["A", "B", "C"]:
		var client: Dictionary = NetTestSupport.make_client(self, branch)
		clients.append(client)
		nets.append(client.net as NetClient)
		nets.back().connect_to(NetTestSupport.url(server))
	check(await NetTestSupport.wait_until(self, func() -> bool: return nets.all(func(net: NetClient) -> bool: return net.is_online())), "Three clients connect")
	var names := ["Minh Khoa", "Bao Ngoc", "Gia Huy"]
	for index in 3:
		check(await NetTestSupport.login(self, clients[index], names[index]), "%s logs in" % names[index])
		nets[index].join(names[index], RoomRules.PUBLIC_CODE)
	var room := func() -> NetRoom: return server.lobby.room(RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool:
		return nets.all(func(net: NetClient) -> bool: return net.room != null and room.call().player_node(net.api.get_unique_id()) != null)), "All are in the room")
	var net_a := nets[0]
	var net_b := nets[1]
	var net_c := nets[2]
	var a_id := net_a.api.get_unique_id()
	var answers := record(net_a.round_result)
	var boards := record(net_a.board_received)
	var progress := record(net_a.progress_received)
	var answered := func(count: int) -> bool:
		return await NetTestSupport.wait_until(self, func() -> bool: return answers.size() >= count)
	var reason := func() -> int: return int(answers.back()[0].get("reason", -1)) if not answers.is_empty() else -1
	var sessions_b := record(net_b.piano_session_received)
	var notes_b := record(net_b.piano_notes_received)
	var sessions_c := record(net_c.piano_session_received)
	var notes_c := record(net_c.piano_notes_received)
	var notes_total := PianoChart.load_song(&"song_ode_to_joy_v2").note_count(&"easy")
	var best := PianoRules.best_score(notes_total, 0, PARAMS)

	# --- scores ---
	net_a.open_round(GAME, PLACE, KEY)
	check(await answered.call(1) and reason.call() == ServerScores.Refusal.NOT_AT_COURT, "A play opened on the campus is refused")
	check_eq(str(answers.back()[0].game), GAME, "Answers name their game")
	await _enter(server, clients[0], AWAY)
	net_a.open_round(GAME, PLACE, KEY)
	check(await answered.call(2) and reason.call() == ServerScores.Refusal.NOT_AT_COURT, "and inside Tòa A away from the piano")
	await _enter(server, clients[0], AT_PIANO)
	net_a.open_round(GAME, PLACE, "song_ode_to_joy_v2:expert")
	check(await answered.call(3) and reason.call() == ServerScores.Refusal.UNKNOWN_GAME, "An unknown difficulty is refused")
	net_a.open_round(GAME, PLACE, "")
	check(await answered.call(4) and reason.call() == ServerScores.Refusal.UNKNOWN_GAME, "and a play without a song")
	net_a.send_piano_session(true, -2000, KEY)
	await ticks(20)
	check(sessions_b.is_empty() and not server.piano.is_playing(a_id), "Without an open round nothing is relayed")

	net_a.open_round(GAME, PLACE, KEY)
	await ticks(10)
	now[0] += 20
	net_a.finish_round(GAME, _summary(notes_total, 0, 0, notes_total, best))
	check(await answered.call(5) and reason.call() == ServerScores.Refusal.TOO_EARLY, "A summary after 20 s of a 38 s song is too early")
	net_a.open_round(GAME, PLACE, KEY)
	await ticks(10)
	now[0] += 40
	net_a.finish_round(GAME, _summary(notes_total, 0, 0, notes_total, best + 1))
	check(await answered.call(6) and reason.call() == ServerScores.Refusal.IMPOSSIBLE, "A score above the best possible is refused")
	net_a.open_round(GAME, PLACE, KEY)
	await ticks(10)
	now[0] += 40
	net_a.finish_round(GAME, _summary(notes_total - 1, 0, 0, notes_total - 1, 100))
	check(await answered.call(7) and reason.call() == ServerScores.Refusal.IMPOSSIBLE, "and another song's note count")
	# SEC-02: all Perfect, sent as soon as the song's length allows, with none of its notes, or with them 3 s late.
	var song_seconds := server.scores.games[GAME].min_seconds(KEY)
	net_a.open_round(GAME, PLACE, KEY)
	await ticks(10)
	now[0] += song_seconds
	net_a.finish_round(GAME, _summary(notes_total, 0, 0, notes_total, best))
	check(await answered.call(8) and reason.call() == ServerScores.Refusal.IMPOSSIBLE, "A full combo sent after %d s without its notes is refused" % song_seconds)
	net_a.open_round(GAME, PLACE, KEY)
	await ticks(10)
	now[0] += song_seconds
	await _send_hits(net_a, notes_total, 3000)
	net_a.finish_round(GAME, _summary(notes_total, 0, 0, notes_total, best))
	check(await answered.call(9) and reason.call() == ServerScores.Refusal.IMPOSSIBLE, "and so is one whose notes are 3 s off the song")
	net_a.open_round(GAME, PLACE, KEY)
	await ticks(10)
	now[0] += song_seconds
	await _send_hits(net_a, notes_total - 1)
	net_a.finish_round(GAME, _summary(notes_total, 0, 0, notes_total, best))
	check(await answered.call(10) and reason.call() == ServerScores.Refusal.IMPOSSIBLE, "and one with a hit more than the notes sent")
	# MG-piano-01: a play below 30 % accuracy does not count, however well its numbers fit.
	net_a.open_round(GAME, PLACE, KEY)
	await ticks(10)
	now[0] += 40
	net_a.finish_round(GAME, _summary(0, 0, notes_total, 0, 0))
	check(await answered.call(11) and reason.call() == ServerScores.Refusal.IMPOSSIBLE and not answers.back()[0].get("new_record", false),
			"A song left to run without a key is refused: no record")
	var low := _summary(17, 0, notes_total - 17, 5, 17 * PARAMS.perfect_points)
	check(float(low.accuracy) > 0.29 and float(low.accuracy) < 0.3, "(the test play is 29 %%: %.4f)" % float(low.accuracy))
	net_a.open_round(GAME, PLACE, KEY)
	await ticks(10)
	now[0] += 40
	await _send_hits(net_a, 17)
	net_a.finish_round(GAME, low)
	check(await answered.call(12) and reason.call() == ServerScores.Refusal.IMPOSSIBLE and not answers.back()[0].get("new_record", false),
			"and so is a play of 29 %")
	var account := server.login.account_of(a_id)
	check_eq(server.accounts.best_score(account, GAME, 0, KEY), -1, "Nothing was saved")
	check(server.accounts.rounds_between(account, 0, now[0] + 1).is_empty(), "No row in scores, so no daily challenge counts it")
	var floor_play := _summary(18, 0, notes_total - 18, 5, 18 * PARAMS.perfect_points - 6 * PARAMS.stray_points, 6)
	check(is_equal_approx(float(floor_play.accuracy), 0.3), "(the test play is 30 %%: %.4f)" % float(floor_play.accuracy))
	net_a.open_round(GAME, PLACE, KEY)
	await ticks(10)
	now[0] += 40
	await _send_hits(net_a, 18)
	net_a.finish_round(GAME, floor_play)
	check(await answered.call(13) and answers.back()[0].saved and answers.back()[0].new_record, "A play of 30 % is saved, as a record")

	# A play graded B: saved, no headphones.
	var perfect := notes_total * 7 / 10
	var good := notes_total * 2 / 10
	var b_summary := _summary(perfect, good, notes_total - perfect - good, 5, perfect * PARAMS.perfect_points + good * PARAMS.good_points)
	check_eq(PianoRules.letter(float(b_summary.accuracy), PARAMS), "B", "(the test play is a B)")
	net_a.open_round(GAME, PLACE, KEY)
	await ticks(10)
	now[0] += 40
	await _send_hits(net_a, perfect + good)
	net_a.finish_round(GAME, b_summary)
	check(await answered.call(14), "A fair play, with the notes of its hits, is answered")
	var saved: Dictionary = answers.back()[0]
	check(saved.saved and str(saved.variant) == KEY and int(saved.score) == int(b_summary.score) and saved.new_record and int(saved.rank_week) == 1, "and saved as a record of its song and difficulty (%s)" % saved)
	check((saved.items as Array).is_empty(), "A B gives no headphones")
	check_eq(server.accounts.best_score(account, GAME, 0, KEY), int(b_summary.score), "The database keeps it under the song key")
	check(server.accounts.best_score(account, GAME, 0, "song_ode_to_joy_v2:hard") == -1 and server.accounts.best_score(account, GAME) == -1
			and server.accounts.best_score(account, ShootoutRules.GAME_ID) == -1, "and not under another difficulty, no song, or Ném bóng")

	# A full combo: S, the headphones.
	net_a.open_round(GAME, PLACE, KEY)
	await ticks(10)
	now[0] += 40
	await _send_hits(net_a, notes_total, 120)
	net_a.finish_round(GAME, _summary(notes_total, 0, 0, notes_total, best))
	check(await answered.call(15), "A full combo is answered (its notes 120 ms late: the player's latency offset)")
	saved = answers.back()[0]
	check(saved.saved and int(saved.best) == best and saved.new_record, "and is the new record")
	check_eq(saved.items, [String(PianoRules.HEADPHONES_ITEM)], "A play graded A or better gives the headphones")
	check(await NetTestSupport.wait_until(self, func() -> bool:
		if progress.is_empty():
			return false
		var state := GameState.new()
		state.apply_progress_json(str(progress.back()[0]))
		return state.items.has(PianoRules.HEADPHONES_ITEM)), "which arrive in the player's progress")
	net_a.open_round(GAME, PLACE, KEY)
	await ticks(10)
	now[0] += 40
	await _send_hits(net_a, notes_total)
	net_a.finish_round(GAME, _summary(notes_total, 0, 0, notes_total, best))
	check(await answered.call(16) and (answers.back()[0].items as Array).is_empty() and not answers.back()[0].new_record, "The headphones are given once, and an equal score is no record")

	# --- the board ---
	await _enter(server, clients[1], AT_PIANO + Vector2(-24, 14))
	net_a.request_board(GAME, PLACE, KEY)
	check(await NetTestSupport.wait_until(self, func() -> bool: return boards.size() >= 1), "The leaderboard arrives")
	var board: Dictionary = boards.back()[0]
	check(str(board.game) == GAME and str(board.variant) == KEY, "It names its game, song and difficulty")
	var top: Array = board.week.top
	check(top.size() == 1 and str(top[0].name) == "Minh Khoa" and int(top[0].score) == best and top[0].mine, "with the player's best on top")
	check(int(board.best) == best and is_equal_approx(float(board.best_accuracy), 1.0), "and its best score and that play's accuracy")
	check_eq(board.accuracies, {KEY: 1.0}, "and the accuracy of its best play of every song, for the letters of the song list")
	check_eq(board.watching_names, ["Bao Ngoc"], "Đang xem: B stands near the piano")
	net_a.request_board(GAME, PLACE, "song_ode_to_joy_v2:hard")
	check(await NetTestSupport.wait_until(self, func() -> bool: return boards.size() >= 2), "Another difficulty's leaderboard arrives")
	check((boards.back()[0].week.top as Array).is_empty() and int(boards.back()[0].best) == -1, "and is empty")
	check_eq(server.accounts.best_accuracies(server.login.account_of((clients[1].net as NetClient).api.get_unique_id()), GAME), {}, "A player who has not played has none")

	await _test_audience(server, clients, answers)
	sessions_b.clear()

	# --- the relay ---
	net_a.open_round(GAME, PLACE, KEY)
	net_a.send_piano_session(true, -2000, KEY)
	check(await NetTestSupport.wait_until(self, func() -> bool: return sessions_b.size() == 1), "B, inside Tòa A, hears the play start")
	check_eq(sessions_b[0], [a_id, true, -2000, KEY], "with the pianist, the song and the song time")
	for index in 3:
		net_a.send_piano_note(index * 600, 60 + index)
	check(await NetTestSupport.wait_until(self, func() -> bool: return notes_b.size() == 1), "B gets the notes in one batch")
	check_eq(Array(notes_b[0][1] as PackedInt32Array), [0, 60, 600, 61, 1200, 62], "as [t_ms, midi] pairs")
	await ticks(20)
	check(sessions_c.is_empty() and notes_c.is_empty(), "C, on the campus, hears nothing")

	# A member who walks in gets the running play.
	await _enter(server, clients[2], ELSEWHERE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return sessions_c.size() == 1), "C walks in and gets the play")
	check(sessions_c[0][0] == a_id and sessions_c[0][1] == true and int(sessions_c[0][2]) == -2000 and str(sessions_c[0][3]) == KEY, "with the song time it has reached")
	relay_now[0] += 3.0
	await _enter(server, clients[2], ELSEWHERE)
	net_c.set_level(&"")
	await NetTestSupport.wait_until(self, func() -> bool: return room.call().player_node(net_c.api.get_unique_id()).level_id == &"")
	await _enter(server, clients[2], ELSEWHERE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return sessions_c.size() == 2), "C goes out and comes back three seconds later")
	check_eq(int(sessions_c[1][2]), 1000, "and the play is three seconds further on")

	# Too many notes at once, and too many batches.
	var big := PackedInt32Array()
	for index in NetRoom.PIANO_BATCH_NOTES + 1:
		big.append(index)
		big.append(60)
	room.call().piano_notes_submitted.emit(a_id, big)
	room.call().piano_notes_submitted.emit(a_id, PackedInt32Array([1, 60, 2]))
	await ticks(20)
	check_eq(notes_b.size(), 1, "A batch that is too large or uneven is dropped")
	var before := notes_b.size()
	var kept := func() -> int: return (server.scores._round_of(a_id).get("notes", PackedInt32Array()) as PackedInt32Array).size() / 2
	var kept_before: int = kept.call()
	for index in 40:
		room.call().piano_notes_submitted.emit(a_id, PackedInt32Array([index, 60]))
	await ticks(30)
	var passed := notes_b.size() - before
	check(passed >= 1 and passed <= int(ServerPiano.BURST) + 2, "A flood of batches is limited (%d of 40 passed)" % passed)
	check_eq(kept.call(), kept_before + 40, "but the pianist's round keeps them all: a stalled link delivers as many at once")
	for index in 400:
		room.call().piano_notes_submitted.emit(a_id, PackedInt32Array([index, 60]))
	check(kept.call() - kept_before <= int(ServerPiano.ROUND_BURST), "up to a limit of its own (%d)" % (kept.call() - kept_before))
	await ticks(20)
	check_eq(notes_b.size() - before, passed, "The listeners get none of those")
	room.call().piano_notes_submitted.emit(net_b.api.get_unique_id(), PackedInt32Array([0, 60]))
	await ticks(20)
	check_eq(notes_c.size(), passed, "Notes from someone who is not playing are not relayed")
	relay_now[0] += 5.0  # the limit recovers

	# The listener.
	var listener := PianoListener.new()
	var listener_now := [0]
	listener.now_usec = func() -> int: return listener_now[0]
	listener.bind(net_b)
	(clients[1].holder as Node).add_child(listener)
	net_a.send_piano_session(false, 3000, KEY)
	check(await NetTestSupport.wait_until(self, func() -> bool: return sessions_b.size() == 2 and sessions_b[1][1] == false), "A pause reaches the listeners")
	# After a lost connection the notes of the round come again (NetClient._on_joined) while the song may be going on.
	net_a.send_piano_session(true, 5000, KEY)
	await ticks(10)
	kept_before = kept.call()
	room.call().piano_notes_submitted.emit(a_id, PackedInt32Array([0, 60, 600, 61]))
	await ticks(20)
	check(kept.call() == kept_before + 2 and notes_b.size() == before + passed, "Notes from before the song went on reach the round, not the listeners")
	net_a.send_piano_session(false, 5000, KEY)
	await ticks(10)
	net_a.send_piano_session(true, 0, KEY)
	check(await NetTestSupport.wait_until(self, func() -> bool: return listener.is_hearing(a_id)), "The listener follows the play when it continues")
	check(net_b.room.player_node(a_id).playing_piano, "and marks the pianist as playing")
	var proxy := (load("res://scenes/net/player_proxy.tscn") as PackedScene).instantiate() as PlayerProxy
	proxy.follow(net_b.room.player_node(a_id))
	root.add_child(proxy)
	check_eq(proxy.overhead().title(), "Đang đàn", "whose stand-in in the level says Đang đàn")
	net_a.send_piano_note(100, 67)
	check(await NetTestSupport.wait_until(self, func() -> bool: return notes_b.size() > before + passed), "Once the limit has recovered a note passes again")
	await ticks(3)
	check_eq(listener.played, 0, "Nothing sounds before its time (the listener runs %d ms behind)" % PianoListener.DELAY_MS)
	listener_now[0] = (100 + PianoListener.DELAY_MS + 5) * 1000
	await ticks(3)
	var backing := PianoChart.load_song(&"song_ode_to_joy_v2").backing(&"easy")
	var due := backing.filter(func(note: Vector3i) -> bool: return note.x <= 105).size()
	check_eq(listener.played, due + 1, "At its time the relayed note sounds, with the notes the game plays by itself")
	net_a.send_piano_session(false, 5000, KEY)
	check(await NetTestSupport.wait_until(self, func() -> bool: return not listener.is_hearing(a_id)), "The end of the play stops the listener")
	check(not net_b.room.player_node(a_id).playing_piano, "and the pianist stands again")
	await ticks(2)
	check(proxy.overhead().title() != "Đang đàn", "without Đang đàn")
	proxy.free()

	# Leaving ends the play for the others.
	net_a.send_piano_session(true, 0, KEY)
	check(await NetTestSupport.wait_until(self, func() -> bool: return listener.is_hearing(a_id)), "A plays again")
	net_b.set_level(&"")
	check(not listener.is_hearing(a_id), "A listener who walks out of the level stops hearing the play at once")
	await _enter(server, clients[1], ELSEWHERE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return listener.is_hearing(a_id)), "and hears it again on the way back in")
	var count := sessions_b.size()
	net_a.disconnect_from_server()
	check(await NetTestSupport.wait_until(self, func() -> bool: return sessions_b.size() > count and sessions_b.back()[1] == false), "When the pianist leaves, the listeners hear the play end")
	check(not server.piano.is_playing(a_id), "and the server forgets it")
	(clients[0].holder as Node).free()
	NetTestSupport.cleanup(server, [clients[1], clients[2]])
	await ticks(2)
