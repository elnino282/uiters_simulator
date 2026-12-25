extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/badminton_online_test.gd
## Online badminton with a real server and real clients (PD-101). A lobby opens only for a member standing at a
## badminton court and only for a known kind of match; a second member joins, only the host starts, both get their
## seats and a first snapshot, the court is then busy, and nothing of it reaches the room's basketball NetMatch. The
## player's masks move it on the server and the snapshots answer them. A finished match is saved as "badminton",
## unrated, gives ĐRL, and both get the result. Rời trận is a loss at once; a lost connection holds the seat and the
## account's next connection gets it back (NET-04), and only a hold that runs out loses the match. A match that cannot
## be saved says so. In the shell: Bạn bè 1v1 is open, shows the lobby with badminton's words, the host's Bắt đầu
## starts the match on screen, the view follows the server, the pause does not stop it, the result says it was saved
## and Đấu lại leads back to the lobby; a connection lost in the lobby leads to Kiểu đấu, one lost in a match brings the
## match back when the room is joined again, or the card that says how it ended once the hold ran out; going on
## offline instead (Xem thử trường) shows that card at once; someone who joins second plays the right half.

const COURT := &"loc_badminton_court_1"
const COURT_AT := Vector2(-2081, -1992)
const GAME := ServerBadmintonMatches.GAME
const MODE := &"friend_1v1"
const Keys = BadmintonPlayer.Action
const Phase = BadmintonMatch.Phase
const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_badminton_online_settings.cfg"

var server: NetServer
var clients: Dictionary[String, Dictionary] = {}
## Per client name: what the room's Badminton NetMatch told it, and what its basketball one did.
var lobbies: Dictionary[String, Array] = {}
var starts: Dictionary[String, Array] = {}
var snapshots: Dictionary[String, Array] = {}
var events: Dictionary[String, Array] = {}
var results: Dictionary[String, Array] = {}
var refusals: Dictionary[String, Array] = {}
var basketball_heard: Dictionary[String, Array] = {}


func run_tests() -> void:
	server = NetTestSupport.start_server(self)
	for person: Array in [["A", "Minh Khoa"], ["B", "Bao Ngoc"], ["C", "Gia Huy"]]:
		check(await _connect(person[0], person[1]), "%s is in the room" % person[1])
	await _test_lobby_and_start()
	await _test_play_and_result()
	await _test_leaving_is_a_loss()
	await _test_failed_save()
	await _test_shell()
	await _test_shell_connection()
	await _test_shell_offline()
	await _test_missed_result()
	await _test_dropping_holds_the_seat()
	NetTestSupport.cleanup(server, clients.values())
	await ticks(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _net(key: String) -> NetClient:
	return clients[key].net as NetClient


func _bd(key: String) -> NetMatch:
	return _net(key).room.badminton


func _peer(key: String) -> int:
	return _net(key).api.get_unique_id()


func _account(key: String) -> int:
	return server.login.account_of(_peer(key))


func _heard(key: String, kind: StringName, seat: int, since: int = 0) -> bool:
	return events[key].slice(since).any(func(row: Array) -> bool: return row[1] == kind and row[2] == seat)


func _wait(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)


## A client that is logged in as `display_name`, in the shared room and standing at the badminton court.
func _connect(key: String, display_name: String) -> bool:
	var client: Dictionary = NetTestSupport.make_client(self, key + str(clients.size()))
	clients[key] = client
	var net := client.net as NetClient
	net.connect_to(NetTestSupport.url(server))
	if not await NetTestSupport.wait_until(self, func() -> bool: return net.is_online()):
		return false
	if not await NetTestSupport.login(self, client, display_name):
		return false
	net.room_joined.connect(func(_code: String) -> void:
		lobbies[key] = record(net.room.badminton.lobby_received)
		starts[key] = record(net.room.badminton.started)
		snapshots[key] = record(net.room.badminton.snapshot_received)
		events[key] = record(net.room.badminton.event_received)
		results[key] = record(net.room.badminton.ended)
		refusals[key] = record(net.room.badminton.refused)
		basketball_heard[key] = record(net.room.match.lobby_received)
		basketball_heard[key].append_array(record(net.room.match.started))
		net.room.match.snapshot_received.connect(func(_a: int, _t: int, _b: PackedByteArray) -> void: basketball_heard[key].append("snapshot"))
		net.room.match.ended.connect(func(_r: Dictionary) -> void: basketball_heard[key].append("ended")))
	(client.player as Node2D).position = COURT_AT
	net.join(display_name, RoomRules.PUBLIC_CODE)
	# At the court on the server too, as if the player had walked there (SEC-M2).
	if not await NetTestSupport.walk_on_server(self, server, net.api.get_unique_id(), COURT_AT):
		return false
	return await NetTestSupport.wait_until(self, func() -> bool: return net.room != null)


## `first` and `second` in a started match at the court (`first` hosts on seat 0), past the 3-2-1.
func _start(first: String = "A", second: String = "B") -> BadmintonServerMatch:
	var before := [starts[first].size(), starts[second].size()]
	_bd(first).open(COURT, MODE)
	await _wait(func() -> bool: return server.match_hub.badminton.match_at("UIT", COURT) != null)
	_bd(second).open(COURT, MODE)
	var found := server.match_hub.badminton.match_at("UIT", COURT)
	await _wait(func() -> bool: return found.people().size() == 2)
	_bd(first).set_ready(true)
	_bd(second).set_ready(true)
	await _wait(func() -> bool: return found.can_start())
	_bd(first).start()
	await _wait(func() -> bool: return starts[first].size() > before[0] and starts[second].size() > before[1])
	found.sim.countdown_left = 1
	await _wait(func() -> bool: return found.sim.phase != Phase.COUNTDOWN)
	return found


## Seat 0 wins the point that is in the air, which decides the match 11-2.
func _decide(found: BadmintonServerMatch) -> void:
	found.sim.score = PackedInt32Array([10, 2])
	found.sim.put_in_play(Vector2(450, 300), Vector2(0, 100), 0)


func _test_lobby_and_start() -> void:
	server.lobby.room("UIT").player_node(_peer("C")).net_position = Vector2(0, 0)
	_bd("C").open(COURT, MODE)
	check(await _wait(func() -> bool: return refusals["C"].size() == 1) and refusals["C"][0][0] == ServerMatches.Refusal.NOT_AT_COURT, "A lobby opens only for someone standing at the badminton court")
	server.lobby.room("UIT").player_node(_peer("C")).net_position = COURT_AT
	_bd("A").open(COURT, &"tournament")
	check(await _wait(func() -> bool: return refusals["A"].size() == 1) and refusals["A"][0][0] == ServerMatches.Refusal.UNKNOWN_MODE, "and only for a known kind of match")
	_bd("A").open(&"loc_basketball_court_1", MODE)
	check(await _wait(func() -> bool: return refusals["A"].size() == 2) and refusals["A"][1][0] == ServerMatches.Refusal.NOT_AT_COURT, "and not at another game's court")
	_bd("A").open(COURT, MODE)
	check(await _wait(func() -> bool: return lobbies["A"].size() >= 1), "A opens the court's lobby")
	var state: Dictionary = lobbies["A"].back()[0]
	check(str(state.mode) == "friend_1v1" and int(state.host) == _peer("A") and (state.seats as Array).size() == 2
			and str(state.seats[0].name) == "Minh Khoa" and state.seats[1].npc and not state.rated and not state.can_start,
			"and gets its state: hosted by A, a free seat, unrated, not ready to start")
	var found := server.match_hub.badminton.match_at("UIT", COURT)
	_bd("A").set_ready(true)
	_bd("A").start()
	await ticks(10)
	check(found.phase == BadmintonServerMatch.Phase.LOBBY, "One person cannot start a match")
	_bd("B").open(COURT, MODE)
	check(await _wait(func() -> bool: return found.people().size() == 2), "B joins the same lobby")
	_bd("B").set_ready(true)
	await _wait(func() -> bool: return found.can_start())
	_bd("B").start()
	await ticks(10)
	check(found.phase == BadmintonServerMatch.Phase.LOBBY, "Only the host starts")
	_bd("A").start()
	check(await _wait(func() -> bool: return starts["A"].size() == 1 and starts["B"].size() == 1), "The host starts: both are told")
	var info: Dictionary = starts["A"][0][0]
	check(int(info.seat) == 0 and int(starts["B"][0][0].seat) == 1 and Array(info.names) == ["Minh Khoa", "Bao Ngoc"]
			and (starts["A"][0][1] as PackedByteArray).size() > 0, "their seats, both names and a first snapshot")
	var first := BadmintonMatch.new()
	first.restore(starts["A"][0][1])
	check(first.phase == Phase.COUNTDOWN and first.countdown_left > 0, "of a match in its 3-2-1")
	_bd("C").open(COURT, MODE)
	check(await _wait(func() -> bool: return refusals["C"].size() == 2) and refusals["C"][1][0] == ServerMatches.Refusal.BUSY, "The court is busy for a third member")
	check(server.match_hub.basketball.match_at("UIT", COURT) == null and basketball_heard["A"].is_empty() and basketball_heard["B"].is_empty(),
			"None of it is a basketball match or reaches the basketball NetMatch")


func _test_play_and_result() -> void:
	var found := server.match_hub.badminton.match_at("UIT", COURT)
	found.sim.countdown_left = 1
	await _wait(func() -> bool: return found.sim.phase != Phase.COUNTDOWN)
	found.sim.put_in_play(Vector2(200, 60), Vector2.ZERO, 1)
	var from := found.sim.players[0].feet.x
	for seq in range(1, 31):
		_bd("A").send_input(seq, 0, PackedInt32Array([Keys.RIGHT]))
		await ticks(1)
	check(await _wait(func() -> bool: return found.sim.players[0].feet.x > from + 20.0), "A's masks move its player on the server")
	check(await _wait(func() -> bool: return snapshots["A"].size() > 3 and int(snapshots["A"].back()[0]) > 0), "The snapshots come back, answering the masks")
	check(int(snapshots["B"].back()[0]) == 0, "B, who sent nothing, has nothing answered")
	var saved := record(server.match_hub.badminton.match_saved)
	var matches := server.accounts.match_count()
	var drl := server.accounts.drl_sum(_account("A"))
	_decide(found)
	check(await _wait(func() -> bool: return results["A"].size() == 1 and results["B"].size() == 1), "The match ends: both get the result")
	var mine: Dictionary = results["A"][0][0]
	var theirs: Dictionary = results["B"][0][0]
	check(int(mine.winner) == 0 and mine.score == [11.0, 2.0] and int(mine.my_team) == 0 and int(theirs.my_team) == 1
			and mine.saved and not mine.rated and not mine.forfeit and (mine.stats as Array).size() == 2, "11-2 for seat 0, saved, unrated, with both seats' counts")
	check(events["B"].any(func(row: Array) -> bool: return row[1] == &"point" and row[2] == 0)
			and events["B"].any(func(row: Array) -> bool: return row[1] == &"match"), "The point and the end of the match were told with their ticks")
	check_eq(server.accounts.match_count(), matches + 1, "One match is saved")
	var row: Dictionary = server.accounts._select("SELECT game, mode, court, score_a, score_b, winner, rated FROM matches ORDER BY id DESC LIMIT 1")[0]
	check(str(row.game) == GAME and str(row.mode) == "friend_1v1" and str(row.court) == String(COURT) and int(row.score_a) == 11
			and int(row.score_b) == 2 and int(row.winner) == 0 and int(row.rated) == 0, "as an unrated badminton match with its score")
	check(server.accounts._select("SELECT COUNT(*) AS n FROM ratings WHERE game = ?", [GAME])[0].n == 0, "No rating is kept for badminton")
	check(saved.size() == 1 and (saved[0][1] as Array).size() == 2 and saved[0][1][0].won and not saved[0][1][1].won, "The ĐRL ledger hears of it")
	check(server.accounts.drl_sum(_account("A")) > drl, "and the winner gets ĐRL for it")
	check(server.match_hub.badminton.match_at("UIT", COURT) == null, "The court is free at once")


func _test_leaving_is_a_loss() -> void:
	var count := [results["A"].size(), results["B"].size()]
	var found := await _start()
	_bd("A").leave()
	check(await _wait(func() -> bool: return results["B"].size() > count[1]), "Rời trận ends the match")
	var result: Dictionary = results["B"].back()[0]
	check(int(result.winner) == 1 and result.forfeit and result.saved, "The one who stays wins by forfeit, and the match is saved")
	check(found.phase == BadmintonServerMatch.Phase.ENDED and events["B"].any(func(row: Array) -> bool: return row[1] == &"forfeit" and row[2] == 0), "and is told who gave up")
	await ticks(10)
	check_eq(results["A"].size(), count[0], "The one who left is sent nothing")
	check(bool(server.accounts._select("SELECT left FROM match_players WHERE match_id = (SELECT MAX(id) FROM matches) AND seat = 0")[0].left), "The saved match says who left")


func _test_failed_save() -> void:
	var saved := record(server.match_hub.badminton.match_saved)
	var matches := server.accounts.match_count()
	var count := results["A"].size()
	expect_error("SQL error: test")
	check(server.accounts._exec("CREATE TRIGGER refuse BEFORE INSERT ON match_players WHEN NEW.seat = 1 BEGIN SELECT RAISE(ABORT, 'test'); END"), "(the database refuses the second player's row)")
	var found := await _start()
	_decide(found)
	check(await _wait(func() -> bool: return results["A"].size() > count), "A match that cannot be saved still ends")
	check(not results["A"].back()[0].saved and int(results["A"].back()[0].winner) == 0, "and its result says so")
	check(server.accounts.match_count() == matches and saved.is_empty(), "Nothing was saved and nothing is rewarded")
	server.accounts._exec("DROP TRIGGER refuse")


func _shell(display_name: String) -> GameShell:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	check(await NetTestSupport.login_shell(self, game, display_name), "The shell logs in as %s" % display_name)
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	await _wait(func() -> bool: return game.chat_panel.visible)
	await _wait(func() -> bool: return server.lobby.room("UIT").player_node(game.net.api.get_unique_id()) != null)
	_stand_at_court(game)
	await ticks(5)
	return game


func _stand_at_court(game: GameShell) -> void:
	game.gameplay.player.global_position = COURT_AT
	server.lobby.room("UIT").player_node(game.net.api.get_unique_id()).net_position = COURT_AT


func _test_shell() -> void:
	var game := await _shell("Thanh Tam")
	var badminton := game.minigames.badminton
	var said := record(badminton.notice)
	check(badminton.open(COURT), "The badminton court opens")
	var kinds := badminton.screen as VersusModeMenu
	check(kinds != null and not (kinds.get_node("%Friend1v1") as Button).disabled, "Online in a room, Bạn bè 1v1 is open")
	(kinds.get_node("%Friend1v1") as Button).pressed.emit()
	check(await _wait(func() -> bool: return badminton.screen is VersusLobby), "It shows the lobby")
	var lobby := badminton.screen as VersusLobby
	check(str(lobby.get_node("%Rules").get(&"text")).contains("11 điểm") and (lobby.get_node("%Start") as Button).disabled
			and not (lobby.get_node("%Switch") as Control).visible, "with badminton's rules, no side to change, and no start alone")
	_bd("A").open(COURT, MODE)
	check(await _wait(func() -> bool: return (lobby.state.get("seats", []) as Array).all(func(row: Dictionary) -> bool: return not row.npc)), "A joins: the lobby shows both people")
	_bd("A").set_ready(true)
	(lobby.get_node("%Ready") as Button).button_pressed = true
	check(await _wait(func() -> bool: return not (lobby.get_node("%Start") as Button).disabled), "Both ready: the host's Bắt đầu lights up")
	(lobby.get_node("%Start") as Button).pressed.emit()
	check(await _wait(func() -> bool: return badminton.screen is BadmintonVersusScreen), "The match starts on screen")
	var screen := badminton.screen as BadmintonVersusScreen
	check(screen.is_online() and screen.client.my_seat == 0 and badminton.is_online_match() and screen.page == BadmintonScreen.Page.LIVE, "as an online match on the host's seat")
	check(game.gameplay.modes.current() == ModeController.Mode.MINIGAME, "still in MINIGAME")
	check_eq(str(screen.get_node("%Score").get(&"text")), "Bạn   0  –  0   Minh Khoa", "The strip names both sides")
	var found := server.match_hub.badminton.match_at("UIT", COURT)
	var tick := screen.sim.ticks
	check(await _wait(func() -> bool: return screen.sim.ticks > tick + 30) and absi(screen.sim.ticks - found.sim.ticks) < 30, "The view follows the server")
	var chip := screen.get_node("%OnlineChip") as Label
	check(chip.visible and chip.text == VersusHud.DELAY_FORMAT % screen.client.delay_ms() and screen.client.delay_ms() >= 0, "The chip under the strip says the delay (%s)" % chip.text)
	found.sim.countdown_left = 1
	await _wait(func() -> bool: return screen.sim.phase == Phase.SERVE or screen.sim.phase == Phase.RALLY)
	found.sim.put_in_play(Vector2(200, 40), Vector2.ZERO, 1)
	await _wait(func() -> bool: return screen.sim.phase == Phase.RALLY)
	var from := found.sim.players[0].feet.x
	Input.action_press(&"bd_right")
	check(await _wait(func() -> bool: return found.sim.players[0].feet.x > from + 20.0), "The player's keys move it on the server")
	check(absf(screen.sim.players[0].feet.x - found.sim.players[0].feet.x) < 60.0, "and on the screen with it")
	await tap_action(&"pause")
	var paused_at := found.sim.ticks
	var stood := found.sim.players[0].feet.x
	await ticks(30)
	check(screen.menu_open and found.sim.ticks > paused_at and (screen._pause_menu.get_node("%OnlineNote") as Control).visible, "The pause does not stop an online match, and says so")
	check(absf(found.sim.players[0].feet.x - stood) < 30.0, "The keys rest while it is open")
	await tap_action(&"pause")
	Input.action_release(&"bd_right")
	check(not screen.menu_open and not screen._pause_menu.visible, "Esc again closes it")
	_decide(found)
	check(await _wait(func() -> bool: return badminton.screen is VersusResult), "The server's result shows")
	var result := badminton.screen as VersusResult
	check(not badminton.is_online_match() and badminton.report.saving == GameReport.Saving.SAVED, "saved by the server")
	check_eq([str(result.get_node("%Heading").get(&"text")), str(result.get_node("%Score").get(&"text")), str(result.get_node("%Opponent").get(&"text"))],
			[VersusResult.WON, VersusResult.SCORE_FORMAT % [11, 2], "Minh Khoa"], "a win, 11-2, against A")
	(result.get_node("%Rematch") as Button).pressed.emit()
	(result.get_node("%Rematch") as Button).pressed.emit()
	check(await _wait(func() -> bool: return badminton.screen is VersusLobby), "Đấu lại goes to the lobby")
	var again := server.match_hub.badminton.match_at("UIT", COURT)
	check(again.phase == BadmintonServerMatch.Phase.LOBBY and again.people().size() == 1, "which holds the player once, however often it was pressed")
	await tap_action(&"pause")
	check(await _wait(func() -> bool: return badminton.screen is VersusModeMenu and server.match_hub.badminton.match_at("UIT", COURT) == null), "Esc leaves the lobby for Kiểu đấu, and the server's lobby is gone")

	# Joining second: the right half.
	_bd("A").open(COURT, MODE)
	await _wait(func() -> bool: return server.match_hub.badminton.match_at("UIT", COURT) != null)
	(badminton.screen.get_node("%Friend1v1") as Button).pressed.emit()
	await _wait(func() -> bool: return badminton.screen is VersusLobby)
	(badminton.screen.get_node("%Ready") as Button).button_pressed = true
	_bd("A").set_ready(true)
	found = server.match_hub.badminton.match_at("UIT", COURT)
	await _wait(func() -> bool: return found.can_start())
	_bd("A").start()
	check(await _wait(func() -> bool: return badminton.screen is BadmintonVersusScreen), "A hosts and starts: the match shows")
	screen = badminton.screen as BadmintonVersusScreen
	check(screen.client.my_seat == 1 and screen.court.coached_seat == 1 and str(screen.get_node("%Score").get(&"text")) == "Minh Khoa   0  –  0   Bạn", "The one who joined second plays the right half")
	# The other one leaves: a win by forfeit.
	_bd("A").leave()
	check(await _wait(func() -> bool: return screen.opponent_left), "A leaves: the court says so")
	check(await _wait(func() -> bool: return badminton.screen is VersusResult), "and the result follows")
	check(str(badminton.screen.get_node("%Heading").get(&"text")) == VersusResult.WON and said.any(func(entry: Array) -> bool: return entry[0] == BadmintonWiring.OPPONENT_LEFT), "a win, with a notice that the other left")
	# Rời trận from the pause.
	(badminton.screen.get_node("%Rematch") as Button).pressed.emit()
	await _wait(func() -> bool: return badminton.screen is VersusLobby)
	_bd("A").open(COURT, MODE)
	found = server.match_hub.badminton.match_at("UIT", COURT)
	await _wait(func() -> bool: return found.people().size() == 2)
	_bd("A").set_ready(true)
	(badminton.screen.get_node("%Ready") as Button).button_pressed = true
	await _wait(func() -> bool: return found.can_start())
	(badminton.screen.get_node("%Start") as Button).pressed.emit()
	await _wait(func() -> bool: return badminton.screen is BadmintonVersusScreen)
	screen = badminton.screen as BadmintonVersusScreen
	var count := results["A"].size()
	await tap_action(&"pause")
	(screen._pause_menu.get_node("%Leave") as Button).pressed.emit()
	check(await _wait(func() -> bool: return results["A"].size() > count) and int(results["A"].back()[0].winner) == 1 and results["A"].back()[0].forfeit, "Rời trận from the pause: the other wins by forfeit")
	check(not badminton.is_open() and game.gameplay.modes.is_exploring(), "and the player is back on the campus")
	game.queue_free()
	await ticks(5)


func _test_shell_connection() -> void:
	var game := await _shell("Hoai An")
	var badminton := game.minigames.badminton
	var said := record(badminton.notice)
	var peer_of := func() -> int: return game.net.api.get_unique_id()
	# In the lobby.
	badminton.open(COURT)
	badminton._on_mode_chosen(MODE)
	check(await _wait(func() -> bool: return badminton.screen is VersusLobby), "The player is in a lobby")
	server.api.multiplayer_peer.disconnect_peer(peer_of.call())
	await _wait(func() -> bool: return game.connection.is_resuming())
	var lobby := badminton.screen as VersusLobby
	lobby.ready_toggled.emit(true)
	lobby.start_requested.emit()
	check(badminton.screen == lobby, "Cut off, the lobby's buttons do nothing")
	check(await _wait(func() -> bool: return badminton.screen is VersusModeMenu), "Back in the room the lost seat leads to Kiểu đấu")
	check(said.any(func(entry: Array) -> bool: return entry[0] == BadmintonWiring.LOBBY_GONE), "which says why")
	check(server.match_hub.badminton.match_at("UIT", COURT) == null, "The server's lobby went with the connection")
	# In a match.
	await _wait(func() -> bool: return server.lobby.room("UIT").player_node(peer_of.call()) != null)
	_stand_at_court(game)
	await ticks(5)
	(badminton.screen.get_node("%Friend1v1") as Button).pressed.emit()
	await _wait(func() -> bool: return badminton.screen is VersusLobby)
	_bd("A").open(COURT, MODE)
	var found := server.match_hub.badminton.match_at("UIT", COURT)
	await _wait(func() -> bool: return found != null and found.people().size() == 2)
	_bd("A").set_ready(true)
	(badminton.screen.get_node("%Ready") as Button).button_pressed = true
	await _wait(func() -> bool: return found.can_start())
	(badminton.screen.get_node("%Start") as Button).pressed.emit()
	check(await _wait(func() -> bool: return badminton.screen is BadmintonVersusScreen), "A match starts")
	var screen := badminton.screen as BadmintonVersusScreen
	var mine := found.seat_of(peer_of.call())
	var count := results["A"].size()
	var heard := events["A"].size()
	server.api.multiplayer_peer.disconnect_peer(peer_of.call())
	await _wait(func() -> bool: return game.connection.is_resuming())
	check(found.phase == BadmintonServerMatch.Phase.PLAYING and found.people().size() == 1, "The connection drops: the server holds the seat (NET-04)")
	check(badminton.screen == screen, "The match stays on screen under the connection screen")
	check(await _wait(func() -> bool: return found.people().size() == 2), "Back in the room the player has the seat again")
	check(await _wait(func() -> bool: return badminton.screen is BadmintonVersusScreen and badminton.screen != screen), "and the match is on screen as the server has it")
	var back := badminton.screen as BadmintonVersusScreen
	check(back.client.my_seat == mine and badminton.is_online_match() and not back.gone and back.page == BadmintonScreen.Page.LIVE,
			"on the same seat, live")
	check(back.client.resume_left() > 0 and str(back.get_node("%Banner").get(&"text")) in ["1", "2", "3"] and str(back.get_node("%Status").get(&"text")) == BadmintonVersusScreen.RESUMING,
			"A 3-2-1 says when play goes on (%d ticks left)" % back.client.resume_left())
	var stood_at := found.sim.ticks
	check(await _wait(func() -> bool: return found.sim.ticks > stood_at + 5 and back.client.resume_left() == 0) and back.sim.ticks > stood_at, "and then it does, on both sides")
	check(_heard("A", &"away", mine, heard) and await _wait(func() -> bool: return _heard("A", &"back", mine, heard)),
			"The other player was told it was away and is back")
	check_eq(results["A"].size(), count, "Nobody has lost")
	await ticks(int(BadmintonWiring.RESUME_SECONDS * 60.0) + 30)
	check(badminton.screen == back and not back.gone, "It is not taken for a match that ended")
	# The match ends while the player is away: back in the room a card says how.
	server.api.multiplayer_peer.disconnect_peer(peer_of.call())
	await _wait(func() -> bool: return game.connection.is_resuming())
	found.seats[mine].away = BadmintonServerMatch.REJOIN_TICKS - 5
	check(await _wait(func() -> bool: return results["A"].size() > count) and int(results["A"].back()[0].winner) == 1 - mine and results["A"].back()[0].forfeit,
			"Away for longer than the hold: the other wins by forfeit")
	check(badminton.screen == back, "The match stays on screen under the connection screen")
	check(await _wait(func() -> bool: return back.gone), "Back in the room a card says the match is over")
	check(not badminton.is_online_match() and (back._pause_menu.get_node("%Leave") as Button).visible and not (back._pause_menu.get_node("%Resume") as Button).visible, "with only Về sân")
	var note := back._pause_menu.get_node("%OnlineNote") as Label
	check(await _wait(func() -> bool: return note.text == BadmintonWiring.MISSED_FORFEIT), "and, once the server told the result, that the match was lost by the lost connection (%s)" % note.text)
	check(badminton.screen == back and back.gone and (back._pause_menu.get_node("%Leave") as Button).text == VersusPause.TO_COURT, "on the same card")
	(back._pause_menu.get_node("%Leave") as Button).pressed.emit()
	check(not badminton.is_open() and game.gameplay.modes.is_exploring(), "which leads back to the campus")
	game.queue_free()
	await ticks(5)


## Xem thử trường after a lost connection (NET-10): no room comes back, so the lobby leads to Kiểu đấu with a notice and
## the match to the card that says it is over.
func _test_shell_offline() -> void:
	var game := await _shell("Bao Chau")
	var badminton := game.minigames.badminton
	var said := record(badminton.notice)
	badminton.open(COURT)
	badminton._on_mode_chosen(MODE)
	check(await _wait(func() -> bool: return badminton.screen is VersusLobby), "The player is in a lobby")
	server.api.multiplayer_peer.disconnect_peer(game.net.api.get_unique_id())
	check(await _wait(func() -> bool: return game.connection.is_resuming()), "The connection drops")
	(game.connection_screen.get_node("%Offline") as Button).pressed.emit()
	check(badminton.screen is VersusModeMenu and said.any(func(entry: Array) -> bool: return entry[0] == BadmintonWiring.LOBBY_GONE),
			"Xem thử trường: the lobby leads to Kiểu đấu, which says why")
	check((badminton.screen.get_node("%Friend1v1") as Button).disabled, "where Bạn bè 1v1 is closed offline")
	game.queue_free()
	await ticks(5)
	game = await _shell("Bao Tran")
	badminton = game.minigames.badminton
	badminton.open(COURT)
	(badminton.screen.get_node("%Friend1v1") as Button).pressed.emit()
	await _wait(func() -> bool: return badminton.screen is VersusLobby)
	_bd("A").open(COURT, MODE)
	var found := server.match_hub.badminton.match_at("UIT", COURT)
	await _wait(func() -> bool: return found != null and found.people().size() == 2)
	_bd("A").set_ready(true)
	(badminton.screen.get_node("%Ready") as Button).button_pressed = true
	await _wait(func() -> bool: return found.can_start())
	(badminton.screen.get_node("%Start") as Button).pressed.emit()
	check(await _wait(func() -> bool: return badminton.screen is BadmintonVersusScreen), "A match starts")
	var screen := badminton.screen as BadmintonVersusScreen
	server.api.multiplayer_peer.disconnect_peer(game.net.api.get_unique_id())
	check(await _wait(func() -> bool: return game.connection.is_resuming()), "The connection drops")
	(game.connection_screen.get_node("%Offline") as Button).pressed.emit()
	check(badminton.screen == screen and screen.gone and not badminton.is_online_match(), "Xem thử trường: the match shows that it is over")
	check((screen._pause_menu.get_node("%Leave") as Button).visible and (screen._pause_menu.get_node("%Leave") as Button).text == VersusPause.TO_COURT
			and not (screen._pause_menu.get_node("%Resume") as Button).visible, "with only Về sân")
	(screen._pause_menu.get_node("%Leave") as Button).pressed.emit()
	check(not badminton.is_open() and game.gameplay.modes.is_exploring(), "which leads back to the campus")
	# The match still holds Bao Tran's seat: A ends it, or the next test would find the court busy.
	_bd("A").leave()
	check(await _wait(func() -> bool: return server.match_hub.badminton.match_at("UIT", COURT) == null), "A leaves the match as well: the court is free")
	game.queue_free()
	await ticks(5)


## The result a dropped player missed: kept for its account and room for a while, and told as the client would show it.
func _test_missed_result() -> void:
	var matches := server.match_hub.badminton
	check_eq(BadmintonWiring.missed_text({"winner": 1, "my_team": 0, "forfeit": true}), BadmintonWiring.MISSED_FORFEIT, "Lost by the lost connection")
	check_eq(BadmintonWiring.missed_text({"winner": 0, "my_team": 0, "forfeit": true}), BadmintonWiring.MISSED_OPPONENT_LEFT, "The other one left too: a win")
	check_eq(BadmintonWiring.missed_text({"winner": 0, "my_team": 0, "forfeit": false}), BadmintonWiring.MISSED_WON, "Over on points before the server noticed: a win")
	check_eq(BadmintonWiring.missed_text({"winner": 1, "my_team": 0, "forfeit": false}), BadmintonWiring.MISSED_LOST, "or a loss")
	var count := results["A"].size()
	var found := await _start("A", "C")
	var account := server.login.account_of(_peer("C"))
	matches.leave(_peer("C"))
	check(await _wait(func() -> bool: return results["A"].size() > count) and not matches._missed.has(account), "Rời trận keeps no result for later: the player saw it leave")
	found = await _start("A", "C")
	count = results["A"].size()
	matches.peer_left(_peer("C"), true)
	await ticks(10)
	check(found.phase == BadmintonServerMatch.Phase.PLAYING and results["A"].size() == count, "A connection that ends holds the seat: no result yet")
	found.seats[1].away = BadmintonServerMatch.REJOIN_TICKS - 5
	check(await _wait(func() -> bool: return results["A"].size() > count) and matches._missed.has(account), "Once the hold runs out the result is kept for that account")
	var kept: Dictionary = matches._missed[account].result
	check(bool(kept.missed) and bool(kept.forfeit) and int(kept.winner) == 0 and int(kept.my_team) == 1, "marked as missed, with the loss by forfeit (%s)" % kept)
	matches.member_ready(_peer("C"), account, "ELSEWHERE")
	check(not matches._missed.has(account), "Back in another room: it is forgotten, not told")
	found = await _start("A", "C")
	matches.peer_left(_peer("C"), true)
	found.seats[1].away = BadmintonServerMatch.REJOIN_TICKS - 5
	await _wait(func() -> bool: return matches._missed.has(account))
	var now := int(matches.clock.call())
	matches.clock = func() -> int: return now + ServerBadmintonMatches.MISSED_SECONDS + 1
	var told := results["C"].size()
	matches.member_ready(_peer("C"), account, "UIT")
	await ticks(10)
	check(results["C"].size() == told and not matches._missed.has(account), "Too late: nothing is told")
	matches.clock = func() -> int: return now
	found = await _start("A", "C")
	matches.peer_left(_peer("C"), true)
	found.seats[1].away = BadmintonServerMatch.REJOIN_TICKS - 5
	await _wait(func() -> bool: return matches._missed.has(account))
	matches.member_ready(_peer("C"), account, "UIT")
	check(await _wait(func() -> bool: return results["C"].size() > told) and bool(results["C"].back()[0].get("missed", false)), "In time, in the same room: the result is told once")
	matches.clock = func() -> int: return int(Time.get_unix_time_from_system())


## NET-04 with a real connection: the seat waits for the account, the other player is told, and the account's next
## connection is put back into the match.
func _test_dropping_holds_the_seat() -> void:
	var count := results["A"].size()
	var found := await _start("A", "C")
	# Silent on an open connection (a dead link, a hidden tab): held, and the one who stays does not lose its own seat.
	var silent := _peer("C")
	_bd("A").send_input(1, 0, PackedInt32Array([0]))
	_bd("C").send_input(1, 0, PackedInt32Array([0]))
	for tick in ServerMatchHub.SILENT_TICKS + 30:
		_bd("A").send_input(tick + 2, 0, PackedInt32Array([0]))
		await ticks(1)
	check(found.seat_of(silent) < 0 and found.people() == [_peer("A")] and found.is_still(), "C falls silent: its seat is held, the match stands still")
	await ticks(ServerMatchHub.SILENT_TICKS + 30)
	check(found.people() == [_peer("A")], "A, who waits, keeps its seat")
	check(await _wait(func() -> bool: return not _net("C").is_online()), "C's connection is closed")
	(clients["C"].holder as Node).free()
	check(await _connect("C", "Gia Huy") and await _wait(func() -> bool: return found.people().size() == 2), "C is back in its seat")
	var account := _account("C")
	var heard := events["A"].size()
	server.api.multiplayer_peer.disconnect_peer(_peer("C"))
	check(await _wait(func() -> bool: return found.people().size() == 1), "C's connection ends in a match")
	check(found.phase == BadmintonServerMatch.Phase.PLAYING and int(found.slots[1].account_id) == account
			and server.match_hub.badminton.match_at("UIT", COURT) == found, "Its seat waits for the account; the court stays busy")
	check(await _wait(func() -> bool: return _heard("A", &"away", 1, heard)), "The other player is told who is away")
	check_eq(results["A"].size(), count, "Nobody has lost")
	(clients["C"].holder as Node).free()
	check(await _connect("C", "Gia Huy"), "C logs in again and joins the room")
	check(await _wait(func() -> bool: return starts["C"].size() == 1), "and is put back into the match")
	var info: Dictionary = starts["C"][0][0]
	check(bool(info.resumed) and int(info.seat) == 1 and found.seat_of(_peer("C")) == 1 and found.people().size() == 2, "in its own seat")
	check(await _wait(func() -> bool: return _heard("A", &"back", 1, heard)), "The other player is told it is back")
	check(await _wait(func() -> bool: return snapshots["C"].size() > 2), "and the snapshots reach the new connection")
	_bd("C").leave()
	check(await _wait(func() -> bool: return results["A"].size() > count) and int(results["A"].back()[0].winner) == 0, "Rời trận after that is a loss as before")
	check(server.match_hub.badminton.match_at("UIT", COURT) == null, "The court is free")
