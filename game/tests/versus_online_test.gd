extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/versus_online_test.gd
## G9, PD-055/056: online versus with a real server and real clients. A lobby opens only for a member standing at the
## court; its state carries names, Elo and who can be invited; invitations arrive and are limited; a second member
## joins, only the host starts, both get their seats and a first snapshot; the court is then busy and a third member
## can only watch. The player's Intents move its athlete on the server and the snapshots bring the match back. A
## finished rated 1v1 moves 16 Elo points, is saved, and everyone gets the result with the rating leaderboard; the
## rating can be asked for. A player who drops out gets the seat back after logging in again; Rời trận is a loss.
## A 1v1 with a computer player is saved but changes no rating (no 2v2 since G8R). A match ends when its clock runs
## out (a basket on the buzzer here). In the shell: the online kind is open, Bạn bè 1v1
## shows the lobby (62:58) with both people, the host's Bắt đầu starts the match on screen, the room chat stays, the
## view follows the server, the pause does not stop it, the result shows the Elo change and the leaderboard, and an
## invitation shows as a notice.

const COURT := &"loc_basketball_court_1"
const COURT_AT := Vector2(478, -1886)
const GAME := EloRules.GAME_ID
const PARAMS: MatchParams = preload("res://data/minigames/basketball/match.tres")
const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_versus_online_settings.cfg"

var server: NetServer
var clients: Dictionary[String, Dictionary] = {}
## Per client name: what its NetMatch told it.
var lobbies: Dictionary[String, Array] = {}
var starts: Dictionary[String, Array] = {}
var snapshots: Dictionary[String, Array] = {}
var results: Dictionary[String, Array] = {}
var refusals: Dictionary[String, Array] = {}
var invitations: Dictionary[String, Array] = {}
var ratings: Dictionary[String, Array] = {}


func run_tests() -> void:
	server = NetTestSupport.start_server(self)
	var uptime := [100.0]
	server.match_hub.basketball.uptime = func() -> float: return uptime[0]
	for person: Array in [["A", "Minh Khoa"], ["B", "Bao Ngoc"], ["C", "Gia Huy"]]:
		check(await _connect(person[0], person[1]), "%s is in the room" % person[1])
	await _test_lobby(uptime)
	await _test_match_and_elo()
	await _test_draw_after_max_overtimes()
	await _test_drop_and_return()
	await _test_leaving_is_a_loss()
	await _test_npc_fill_is_unrated()
	await _test_failed_save()
	await _test_shell(uptime)
	await _test_shell_connection()
	NetTestSupport.cleanup(server, clients.values())
	await ticks(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _net(key: String) -> NetClient:
	return clients[key].net as NetClient


func _match(key: String) -> NetMatch:
	return _net(key).room.match


func _peer(key: String) -> int:
	return _net(key).api.get_unique_id()


## A client that is logged in as `display_name`, in the shared room and standing at the court.
func _connect(key: String, display_name: String) -> bool:
	var client: Dictionary = NetTestSupport.make_client(self, key + str(clients.size()))
	clients[key] = client
	var net := client.net as NetClient
	net.connect_to(NetTestSupport.url(server))
	if not await NetTestSupport.wait_until(self, func() -> bool: return net.is_online()):
		return false
	if not await NetTestSupport.login(self, client, display_name):
		return false
	# Listen from the moment the room exists on this client: the server may put the player straight back into a match.
	net.room_joined.connect(func(_code: String) -> void:
		lobbies[key] = record(net.room.match.lobby_received)
		starts[key] = record(net.room.match.started)
		snapshots[key] = record(net.room.match.snapshot_received)
		results[key] = record(net.room.match.ended)
		refusals[key] = record(net.room.match.refused)
		invitations[key] = record(net.room.match.invited)
		ratings[key] = record(net.room.match.rating_received))
	# The player joins standing at the court (on the server as if it had walked there: SEC-M2).
	(client.player as Node2D).position = COURT_AT
	net.join(display_name, RoomRules.PUBLIC_CODE)
	if not await NetTestSupport.walk_on_server(self, server, net.api.get_unique_id(), COURT_AT):
		return false
	return await NetTestSupport.wait_until(self, func() -> bool: return net.room != null)


func _wait(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)


func _account(key: String) -> int:
	return server.login.account_of(_peer(key))


## A and B in a started 1v1 at the court (A hosts on seat 0).
func _start_1v1() -> ServerMatch:
	var before := [starts["A"].size(), starts["B"].size()]
	_match("A").open(COURT, &"friend_1v1")
	await _wait(func() -> bool: return server.match_hub.basketball.match_at("UIT", COURT) != null)
	_match("B").open(COURT, &"friend_1v1")
	var found := server.match_hub.basketball.match_at("UIT", COURT)
	await _wait(func() -> bool: return found.people().size() == 2)
	_match("A").set_ready(true)
	_match("B").set_ready(true)
	await _wait(func() -> bool: return found.can_start())
	_match("A").start()
	await _wait(func() -> bool: return starts["A"].size() > before[0] and starts["B"].size() > before[1])
	return found


func _test_lobby(uptime: Array) -> void:
	server.lobby.room("UIT").player_node(_peer("C")).net_position = Vector2(0, 0)
	_match("C").open(COURT, &"friend_1v1")
	check(await _wait(func() -> bool: return refusals["C"].size() == 1) and refusals["C"][0][0] == ServerMatches.Refusal.NOT_AT_COURT, "A lobby opens only for someone standing at the court")
	_match("A").open(COURT, &"tournament")
	check(await _wait(func() -> bool: return refusals["A"].size() == 1) and refusals["A"][0][0] == ServerMatches.Refusal.UNKNOWN_MODE, "and only for a known kind of match")
	_match("A").open(COURT, &"friend_1v1")
	check(await _wait(func() -> bool: return lobbies["A"].size() >= 1), "A opens the court's lobby")
	var state: Dictionary = lobbies["A"].back()[0]
	check(str(state.mode) == "friend_1v1" and int(state.host) == _peer("A") and (state.seats as Array).size() == 2, "and gets its state: a 1v1, hosted by A")
	check(str(state.seats[0].name) == "Minh Khoa" and int(state.seats[0].elo) == PARAMS.elo_start and state.seats[1].npc and not state.rated, "with A's name and start Elo, and a free seat (so not rated yet)")
	var names: Array = (state.candidates as Array).map(func(row: Dictionary) -> String: return str(row.name))
	names.sort()
	check_eq(names, ["Bao Ngoc", "Gia Huy"], "It lists the room members who can be invited")
	_match("A").invite(_peer("B"))
	check(await _wait(func() -> bool: return invitations["B"].size() == 1), "An invitation reaches the member")
	check_eq(invitations["B"][0], [_peer("A"), "Minh Khoa", String(COURT), "friend_1v1"], "naming who asks, where and for what")
	for index in 6:
		_match("A").invite(_peer("C"))
	await ticks(30)
	check(invitations["C"].size() <= 2, "Invitations are limited (%d of 6 arrived)" % invitations["C"].size())
	_match("B").invite(_peer("C"))
	await ticks(20)
	check(invitations["C"].size() <= 2, "and only someone in a lobby can invite")
	# PD-083: an invitation lets its target open that lobby without standing at the court, for a while.
	check(invitations["C"].size() >= 1 and refusals["C"].size() == 1, "C, away from the court, was invited")
	_match("C").open(COURT, &"friend_1v1")
	check(await _wait(func() -> bool: return lobbies["C"].size() >= 1), "An invited member opens the lobby from anywhere in the room")
	check((lobbies["C"].back()[0].seats as Array).all(func(row: Dictionary) -> bool: return not row.npc) and refusals["C"].size() == 1, "and takes the free seat")
	_match("C").leave()
	check(await _wait(func() -> bool: return (lobbies["A"].back()[0].seats as Array).any(func(row: Dictionary) -> bool: return row.npc)), "C leaves the lobby again")
	_match("B").open(&"loc_basketball_court_2", &"friend_1v1")
	await ticks(20)
	_match("B").leave()
	_match("C").open(&"loc_basketball_court_2", &"friend_1v1")
	check(await _wait(func() -> bool: return refusals["C"].size() == 2) and refusals["C"][1][0] == ServerMatches.Refusal.NOT_AT_COURT, "The invitation is for that lobby only, not for another court")
	uptime[0] += ServerMatches.GUEST_SECONDS + 1.0
	_match("C").open(COURT, &"friend_1v1")
	check(await _wait(func() -> bool: return refusals["C"].size() == 3) and refusals["C"][2][0] == ServerMatches.Refusal.NOT_AT_COURT, "and it runs out")
	_match("B").open(COURT, &"friend_1v1")
	check(await _wait(func() -> bool: return lobbies["B"].size() >= 1 and (lobbies["B"].back()[0].seats as Array).all(func(row: Dictionary) -> bool: return not row.npc)), "B joins the same lobby")
	check(lobbies["A"].back()[0].rated, "Two people and no free seat: the match will be rated")
	_match("A").set_ready(true)
	_match("B").set_ready(true)
	check(await _wait(func() -> bool: return lobbies["B"].back()[0].can_start), "Both ready: the match can start")
	_match("B").start()
	await ticks(20)
	check(starts["A"].is_empty(), "Only the host starts it")
	_match("A").leave()
	_match("B").leave()
	check(await _wait(func() -> bool: return server.match_hub.basketball.match_at("UIT", COURT) == null), "A lobby everyone left is closed")


func _test_match_and_elo() -> void:
	var found := await _start_1v1()
	check(found.phase == ServerMatch.Phase.PLAYING and found.rated, "The host starts a rated 1v1")
	var info: Dictionary = starts["A"].back()[0]
	check(int(info.seat) == 0 and int(starts["B"].back()[0].seat) == 1 and str(info.mode) == "friend_1v1" and not info.resumed, "Both are told their seats")
	check_eq(Array(info.names), ["Minh Khoa", "Bao Ngoc"], "and the names")
	server.lobby.room("UIT").player_node(_peer("C")).net_position = COURT_AT
	_match("C").open(COURT, &"friend_1v1")
	check(await _wait(func() -> bool: return refusals["C"].size() == 4) and refusals["C"].back()[0] == ServerMatches.Refusal.BUSY, "The court is busy for a third member")
	_match("C").spectate(COURT, true)
	check(await _wait(func() -> bool: return starts["C"].size() == 1) and int(starts["C"][0][0].seat) == -1, "who can watch")
	check(await _wait(func() -> bool: return snapshots["C"].size() >= 3 and snapshots["A"].size() >= 3), "Snapshots go to the players and to the watcher")

	# A's client: its Intents move its athlete on the server, and its view follows.
	var client := MatchClient.new(PARAMS, 1, 0, int(info.tick), starts["A"].back()[1])
	client.send_input = _match("A").send_input
	_match("A").snapshot_received.connect(client.on_snapshot)
	await ticks(PARAMS.inbound_ticks)
	var athlete := found.sim.athletes[0]
	var from := athlete.pos
	for tick in 90:
		client.advance(Intent.make(Vector2.LEFT))
		await ticks(1)
	check(athlete.pos.x < from.x - 60.0 and athlete.pos.y == 0.0, "A's Intents move its athlete along the court on the server")
	for tick in 40:
		client.advance(Intent.new())
		await ticks(1)
	check(client.sim.athletes[0].pos.distance_to(athlete.pos) < 1.0, "and A's view ends where the server put it")
	check_eq(found.sim.rules.ticks_left > 0 and found.sim.rules.ticks_left < PARAMS.match_seconds * 60, true, "The 60-second clock is running")
	_match("A").snapshot_received.disconnect(client.on_snapshot)

	found.sim.rules.score[0] = 9
	found.sim.rules.ticks_left = 0
	found.sim._score(0, 2, 0)
	check(await _wait(func() -> bool: return results["A"].size() == 1 and results["B"].size() == 1 and results["C"].size() == 1), "The end reaches the players and the watcher")
	var won: Dictionary = results["A"][0][0]
	var lost: Dictionary = results["B"][0][0]
	check(int(won.winner) == 0 and int(won.my_team) == 0 and won.rated and int(won.score[0]) == 11, "A's result: its team won a rated match")
	check(int(won.elo_before) == 1200 and int(won.elo_after) == 1216 and int(lost.elo_before) == 1200 and int(lost.elo_after) == 1184, "Equal players: the winner gains 16, the loser loses 16")
	check(int(results["C"][0][0].my_team) == -1 and not results["C"][0][0].has("elo_after"), "The watcher's result has no rating")
	var top: Array = won.board.top
	check(top.size() == 2 and str(top[0].name) == "Minh Khoa" and int(top[0].score) == 1216 and top[0].mine, "The result carries the rating leaderboard")
	check(server.accounts.match_count() == 1 and server.accounts.rating(_account("A"), GAME, 1200) == 1216
			and server.accounts.rating_row(_account("B"), GAME, 1200) == {"rating": 1184, "wins": 0, "losses": 1}, "The match and the ratings are saved")
	check(server.match_hub.basketball.match_at("UIT", COURT) == null, "The court is free again")
	_match("B").request_rating()
	check(await _wait(func() -> bool: return ratings["B"].size() == 1), "A player can ask for its rating")
	check(int(ratings["B"][0][0].rating) == 1184 and int(ratings["B"][0][0].rank) == 2, "and gets it with its rank")


func _test_draw_after_max_overtimes() -> void:
	var count_a := results["A"].size()
	var count_b := results["B"].size()
	var count_c := results["C"].size()
	var matches_before := server.accounts.match_count()
	var row_a := server.accounts.rating_row(_account("A"), GAME, 1200)
	var row_b := server.accounts.rating_row(_account("B"), GAME, 1200)
	var found := await _start_1v1()
	server.lobby.room("UIT").player_node(_peer("C")).net_position = COURT_AT
	_match("C").spectate(COURT, true)
	check(await _wait(func() -> bool: return found.spectators.has(_peer("C"))), "C watches the overtime draw match")
	# Set up final tick of OT3 with a 0-0 tie and let the simulation end the match naturally (no private _end_period call).
	found.sim.rules.score[0] = 0
	found.sim.rules.score[1] = 0
	found.sim.rules.overtime = MatchRules.MAX_OVERTIMES
	found.sim.rules.ticks_left = 1
	found.sim.rules.phase = MatchRules.Phase.OVERTIME
	found.sim.ball_mode = MatchSim.BallMode.LOOSE
	found.sim.holder = -1
	check(await _wait(func() -> bool: return results["A"].size() == count_a + 1 and results["B"].size() == count_b + 1 and results["C"].size() == count_c + 1),
			"A 0-0 tie after MAX_OVERTIMES ends naturally for players and spectator")
	var res_a: Dictionary = results["A"].back()[0]
	var res_b: Dictionary = results["B"].back()[0]
	var res_c: Dictionary = results["C"].back()[0]
	check(bool(res_a.rated) and bool(res_a.saved) and int(res_a.score[0]) == 0 and int(res_a.score[1]) == 0 and int(res_a.winner) == -1,
			"Player A receives rated saved 0-0 draw (winner = -1)")
	check_eq(int(res_b.winner), -1, "Player B receives draw (winner = -1)")
	check(int(res_c.winner) == -1 and int(res_c.my_team) == -1 and not res_c.has("elo_after"),
			"Spectator C receives draw (winner = -1) without elo_after")
	check_eq(server.accounts.match_count(), matches_before + 1, "Draw increments match_count by exactly 1")
	var row_a_after := server.accounts.rating_row(_account("A"), GAME, 1200)
	var row_b_after := server.accounts.rating_row(_account("B"), GAME, 1200)
	check(int(row_a_after.wins) == int(row_a.wins) and int(row_a_after.losses) == int(row_a.losses),
			"Player A wins/losses unchanged after draw")
	check(int(row_b_after.wins) == int(row_b.wins) and int(row_b_after.losses) == int(row_b.losses),
			"Player B wins/losses unchanged after draw")
	check(server.match_hub.basketball.match_at("UIT", COURT) == null, "The court is released immediately after a draw")


func _test_drop_and_return() -> void:
	var found := await _start_1v1()
	var account := _account("B")
	# B falls silent on an open connection (a dead link, a hidden tab) while A plays on.
	_match("B").send_input(1, 0, PackedInt32Array([0]))
	for tick in ServerMatchHub.SILENT_TICKS + 30:
		_match("A").send_input(tick + 1, 0, PackedInt32Array([0]))
		await ticks(1)
	check(found.people() == [_peer("A")], "B drops out of the match")
	check(await _wait(func() -> bool: return not _net("B").is_online()), "and its connection is closed")
	check(found.seat_of_account(account) == 1 and found.phase == ServerMatch.Phase.PLAYING, "Its seat waits for the account")
	# Plays B does not see.
	found.sim.event.emit(found.sim.tick, &"shot", 1, 60)
	found.sim.event.emit(found.sim.tick, &"score", 1, 3)
	(clients["B"].holder as Node).free()
	check(await _connect("B", "Bao Ngoc"), "B logs in again and joins the room")
	check(await _wait(func() -> bool: return starts["B"].size() == 1), "and is put back into the match")
	check(starts["B"][0][0].resumed and int(starts["B"][0][0].seat) == 1 and found.seat_of(_peer("B")) == 1, "in its own seat")
	found.sim.rules.score[1] = 9
	found.sim.rules.ticks_left = 0
	found.sim._score(1, 2, 1)
	check(await _wait(func() -> bool: return results["B"].size() == 1), "The match ends normally")
	check(int(results["B"][0][0].elo_after) > 1184 and not results["B"][0][0].left, "B, who came back, did not leave: it wins its points")
	var counted: Array = results["B"][0][0].get("stats", [])
	check(counted.size() == 2 and int(counted[1].threes) == 1 and int(counted[1].makes) >= 2 and int(counted[1].shots) >= 1, "The result counts the plays B missed (%s)" % [counted])
	check_eq(counted, results["A"].back()[0].get("stats"), "and both players get the same statistics")


func _test_leaving_is_a_loss() -> void:
	var before_a := server.accounts.rating(_account("A"), GAME, 1200)
	var before_b := server.accounts.rating(_account("B"), GAME, 1200)
	var count := results["B"].size()
	await _start_1v1()
	_match("A").leave()
	check(await _wait(func() -> bool: return results["B"].size() > count), "Rời trận ends a 1v1")
	var result: Dictionary = results["B"].back()[0]
	check(int(result.winner) == 1 and int(result.elo_after) > before_b, "The one who stayed wins")
	check(server.accounts.rating(_account("A"), GAME, 1200) < before_a, "The one who left loses rating")


func _test_npc_fill_is_unrated() -> void:
	var matches := server.accounts.match_count()
	var before := server.accounts.rating(_account("A"), GAME, 1200)
	var count := results["A"].size()
	var refused: int = refusals["A"].size()
	_match("A").open(COURT, &"online_2v2")
	check(await _wait(func() -> bool: return refusals["A"].size() > refused) and refusals["A"].back()[0] == ServerMatches.Refusal.UNKNOWN_MODE, "2v2 is not a mode any more")
	_match("A").open(COURT, &"friend_1v1")
	await _wait(func() -> bool: return server.match_hub.basketball.match_at("UIT", COURT) != null)
	var found := server.match_hub.basketball.match_at("UIT", COURT)
	_match("A").set_ready(true)
	await _wait(func() -> bool: return found.can_start())
	_match("A").start()
	check(await _wait(func() -> bool: return found.phase == ServerMatch.Phase.PLAYING) and not found.rated and found.sim.athletes.size() == 2, "A 1v1 with a computer player starts unrated")
	found.sim.rules.score[0] = 9
	found.sim.rules.ticks_left = 0
	found.sim._score(0, 2, 0)
	check(await _wait(func() -> bool: return results["A"].size() > count), "It ends")
	var result: Dictionary = results["A"].back()[0]
	check(not result.rated and int(result.elo_after) == int(result.elo_before), "with no rating change")
	check(server.accounts.match_count() == matches + 1 and server.accounts.rating(_account("A"), GAME, 1200) == before, "The match is kept in the history; the rating is not touched")


## The database refuses the match (P0 04): nobody's Elo changes, on the server or on screen, and it counts for nothing.
func _test_failed_save() -> void:
	var saved := record(server.match_hub.basketball.match_saved)
	var matches := server.accounts.match_count()
	var before := [server.accounts.rating(_account("A"), GAME, 1200), server.accounts.rating(_account("B"), GAME, 1200)]
	var count := results["A"].size()
	expect_error("SQL error: test")
	check(server.accounts._exec("CREATE TRIGGER refuse BEFORE INSERT ON match_players WHEN NEW.seat = 1 BEGIN SELECT RAISE(ABORT, 'test'); END"), "(the database refuses the second player's row)")
	var found := await _start_1v1()
	found.sim.rules.score[0] = 9
	found.sim.rules.ticks_left = 0
	found.sim._score(0, 2, 0)
	check(await _wait(func() -> bool: return results["A"].size() > count), "A match that cannot be saved still ends")
	var result: Dictionary = results["A"].back()[0]
	check(result.rated and not result.saved and not result.has("elo_after") and not result.has("board"), "and its result says so, with no Elo")
	check_eq([server.accounts.rating(_account("A"), GAME, 1200), server.accounts.rating(_account("B"), GAME, 1200)], before, "No rating changed")
	check(server.accounts.match_count() == matches and saved.is_empty(), "Nothing was saved and nothing is rewarded")
	server.accounts._exec("DROP TRIGGER refuse")
	count = results["A"].size()
	found = await _start_1v1()
	found.sim.rules.score[0] = 9
	found.sim.rules.ticks_left = 0
	found.sim._score(0, 2, 0)
	await _wait(func() -> bool: return results["A"].size() > count)
	check(results["A"].back()[0].saved and results["A"].back()[0].has("elo_after") and saved.size() == 1, "The next match is saved as usual")


func _test_shell(uptime: Array) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	check(await NetTestSupport.login_shell(self, game, "Thanh Tam"), "The shell logs in")
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	check(await _wait(func() -> bool: return game.chat_panel.visible), "and joins UIT")
	var peer := game.net.api.get_unique_id()
	check(await _wait(func() -> bool: return server.lobby.room("UIT").player_node(peer) != null), "The server spawns the player")
	game.gameplay.player.global_position = COURT_AT
	server.lobby.room("UIT").player_node(peer).net_position = COURT_AT
	await ticks(5)
	var basketball := game.minigames.basketball
	check(basketball.open(COURT), "The court menu opens")
	var menu := basketball.screen as CourtMenu
	check(await _wait(func() -> bool: return (menu.get_node("%VersusChip") as Label).text == "Điểm xếp hạng (Elo): 1200"), "Online the court menu shows the player's Elo")
	(menu.get_node("%PlayVersus") as Button).pressed.emit()
	await ticks(2)
	var kinds := basketball.screen as VersusModeMenu
	check(kinds != null and not (kinds.get_node("%Friend1v1") as Button).disabled, "Online the online kind is open")
	(kinds.get_node("%Friend1v1") as Button).pressed.emit()
	check(await _wait(func() -> bool: return basketball.screen is VersusLobby), "Bạn bè 1v1 shows the lobby")
	var lobby := basketball.screen as VersusLobby
	check_eq(str(lobby.get_node("%Heading").get(&"text")), "Bạn bè 1v1 · Phòng chờ", "with its title")
	check((lobby.get_node("%Start") as Button).disabled and str(lobby.get_node("%Rules").get(&"text")) == VersusLobby.RULES_UNRATED, "Alone it cannot start and would not be rated")
	_match("A").open(COURT, &"friend_1v1")
	check(await _wait(func() -> bool: return (lobby.state.get("seats", []) as Array).all(func(row: Dictionary) -> bool: return not row.npc)), "A joins: the lobby shows both people")
	check_eq(str(lobby.get_node("%Rules").get(&"text")), VersusLobby.RULES_RATED, "and now counts for Elo")
	_match("A").set_ready(true)
	(lobby.get_node("%Ready") as Button).button_pressed = true
	check(await _wait(func() -> bool: return not (lobby.get_node("%Start") as Button).disabled), "Both ready: the host's Bắt đầu lights up")
	check_eq(str(lobby.get_node("%Start").get(&"text")), "Bắt đầu · 2/2 sẵn sàng", "counting who is ready")
	(lobby.get_node("%Start") as Button).pressed.emit()
	check(await _wait(func() -> bool: return basketball.screen is VersusScreen), "The match starts on screen")
	var screen := basketball.screen as VersusScreen
	check(screen.is_online() and screen.my_seat == 0 and basketball.versus.is_online_match(), "as an online match on the host's seat")
	check(game.gameplay.modes.current() == ModeController.Mode.MINIGAME and game.chat_panel.visible and game.chat_panel.enabled, "still in MINIGAME, with the room chat on")
	check(not (screen.get_node("%Hints") as Control).visible, "The key hints make room for it")
	var found := server.match_hub.basketball.match_at("UIT", COURT)
	var tick := screen.sim.tick
	await _wait(func() -> bool: return screen.sim.tick > tick + 30)
	var seconds := ceili(screen.sim.rules.ticks_left / 60.0)
	check(screen.sim.tick > tick + 30 and str(screen.get_node("%WinLabel").get(&"text")) == VersusScreen.CLOCK_FORMAT % [seconds / 60, seconds % 60], "The view follows the server and shows the clock")
	await tap_action(&"pause")
	var paused_at := found.sim.tick
	await ticks(20)
	check(screen.paused and found.sim.tick > paused_at and (screen.get_node("VersusPause/%OnlineNote") as Control).visible, "The pause does not stop an online match, and says so")
	await tap_action(&"pause")
	_match("B").open(COURT, &"friend_1v1")
	await _wait(func() -> bool: return refusals["B"].size() > 0)
	# Counted by the server only, as the plays of someone who was cut off for a while.
	var told := found.send
	found.send = func(_peer: int, _kind: StringName, _payload: Array) -> void: pass
	for thief: int in [0, 1, 1]:
		found.sim.event.emit(found.sim.tick, &"steal", thief, 1 - thief)
	found.send = told
	found.sim.rules.score[0] = 9
	found.sim.rules.ticks_left = 0
	found.sim._score(0, 2, 0)
	check(await _wait(func() -> bool: return basketball.screen is VersusResult), "The server's result shows")
	var result := basketball.screen as VersusResult
	check(not basketball.versus.is_online_match(), "The online match is over")
	check_eq([str(result.get_node("%EloChange").get(&"text")), str(result.get_node("%EloAfter").get(&"text"))], ["+%d" % (int(str(result.get_node("%EloAfter").get(&"text"))) - 1200), str(server.accounts.rating(server.login.account_of(peer), GAME, 1200))], "with the Elo the server saved")
	check(result.row_count() > 0, "and the rating leaderboard")
	check_eq([str(result.get_node("%StealsValue").get(&"text")), str(result.get_node("%StealsTheirs").get(&"text"))], ["1", "2"], "and the statistics the server counted")
	# Đấu lại waits in the lobby for the other one; nothing starts by itself.
	(result.get_node("%Rematch") as Button).pressed.emit()
	(result.get_node("%Rematch") as Button).pressed.emit()
	check(await _wait(func() -> bool: return basketball.screen is VersusLobby), "Đấu lại goes straight to the lobby")
	var again := server.match_hub.basketball.match_at("UIT", COURT)
	check(again.phase == ServerMatch.Phase.LOBBY and again.people().size() == 1, "which holds the player once, however often it was pressed")
	_match("A").open(COURT, &"friend_1v1")
	check(await _wait(func() -> bool: return again.people().size() == 2), "The other one comes to the same lobby")
	await ticks(30)
	check(again.phase == ServerMatch.Phase.LOBBY and not again.can_start(), "Nothing starts until both are ready again")
	_match("A").leave()
	await _wait(func() -> bool: return again.people().size() == 1)
	basketball.close()
	await ticks(3)
	check(not basketball.is_open() and game.gameplay.modes.is_exploring(), "Leaving gives the controls back")
	check(await _wait(func() -> bool: return server.match_hub.basketball.match_at("UIT", COURT) == null), "and the lobby is gone")
	# PD-083: an invitation is a card with Đồng ý; the player, anywhere in the room, lands in the lobby.
	game.gameplay.player.global_position = Vector2.ZERO
	server.lobby.room("UIT").player_node(peer).net_position = Vector2.ZERO
	_match("A").open(COURT, &"friend_1v1")
	await _wait(func() -> bool: return server.match_hub.basketball.match_at("UIT", COURT) != null)
	var card := game.invite_card
	check(not card.visible, "No invitation card before an invitation")
	_match("A").invite(peer)
	check(await _wait(func() -> bool: return card.visible), "An invitation shows as a card")
	check_eq(card.text(), "Minh Khoa mời bạn đấu 1v1 ở sân bóng rổ", "naming who asks and for what")
	check(Rect2(Vector2.ZERO, Vector2(640, 360)).encloses(card.get_global_rect()) and game.gameplay.modes.is_exploring(), "on screen, and the player keeps the controls (%s)" % card.get_global_rect())
	check(not card.get_global_rect().intersects(Rect2(250, 100, 140, 110)) and not card.get_global_rect().intersects(game.clock_panel.get_global_rect()),
			"clear of the player and the bubble in the middle of the screen, and of the clock")
	(card.get_node("%Accept") as Button).pressed.emit()
	check(await _wait(func() -> bool:
		var seats: Array = (basketball.screen as VersusLobby).state.get("seats", []) if basketball.screen is VersusLobby else []
		return seats.size() == 2 and seats.all(func(row: Dictionary) -> bool: return not row.npc)),
			"Đồng ý opens the lobby with both people, away from the court")
	check(not card.visible and game.gameplay.modes.current() == ModeController.Mode.MINIGAME, "The card is gone and the lobby holds the controls")
	(basketball.screen as VersusLobby).back_requested.emit()
	await ticks(3)
	check(not basketball.is_open() and game.gameplay.modes.is_exploring(), "Quay lại gives a guest the controls back (no Kiểu đấu screen away from the court)")
	check(await _wait(func() -> bool: return (server.match_hub.basketball.match_at("UIT", COURT).lobby_state().seats as Array).any(func(row: Dictionary) -> bool: return row.npc)), "and frees the seat")
	# A busy player gets no card, only the badge (PD-098); the card comes when the player is free.
	game.gameplay.modes.request(ModeController.Mode.DIALOGUE)
	var said := record(game.toast.message_shown)
	_match("A").invite(peer)
	check(await _wait(func() -> bool: return game.invite_badge.visible) and not card.visible, "During a dialogue the invitation is a badge, not a card")
	game.gameplay.modes.release(ModeController.Mode.DIALOGUE)
	await ticks(2)
	check(card.visible and not game.invite_badge.visible, "which becomes the card when the player walks again")
	(card.get_node("%Decline") as Button).pressed.emit()
	# The seat was taken in the meantime: the server refuses, and a guest is put back on the campus.
	uptime[0] += 60.0  # invitations are limited per inviter
	_match("A").invite(peer)
	check(await _wait(func() -> bool: return card.visible), "Another invitation arrives")
	_match("B").open(COURT, &"friend_1v1")
	check(await _wait(func() -> bool: return (lobbies["B"].back()[0].seats as Array).all(func(row: Dictionary) -> bool: return not row.npc)), "B takes the seat first")
	said.clear()
	(card.get_node("%Accept") as Button).pressed.emit()
	check(await _wait(func() -> bool: return said.size() >= 1 and not basketball.is_open()), "Đồng ý on a full lobby says so and opens nothing")
	check(game.gameplay.modes.is_exploring(), "The player keeps the controls")
	_match("B").leave()
	basketball.close()
	_match("A").leave()
	game.net.disconnect_from_server()
	game.queue_free()
	await ticks(2)


## The shell's player and A in a started 1v1; returns its screen.
func _shell_match(game: GameShell, peer: int) -> VersusScreen:
	server.lobby.room("UIT").player_node(peer).net_position = COURT_AT
	game.gameplay.player.global_position = COURT_AT
	if not game.minigames.basketball.is_open():
		game.minigames.basketball.open(COURT)
	game.minigames.basketball.versus.open(COURT)
	game.minigames.basketball.versus._on_mode_chosen(&"friend_1v1")
	await _wait(func() -> bool: return game.minigames.basketball.screen is VersusLobby)
	_match("A").open(COURT, &"friend_1v1")
	var found := server.match_hub.basketball.match_at("UIT", COURT)
	await _wait(func() -> bool: return found.people().size() == 2)
	_match("A").set_ready(true)
	(game.minigames.basketball.screen as VersusLobby).ready_toggled.emit(true)
	await _wait(func() -> bool: return found.can_start())
	(game.minigames.basketball.screen as VersusLobby).start_requested.emit()
	await _wait(func() -> bool: return game.minigames.basketball.screen is VersusScreen)
	return game.minigames.basketball.screen as VersusScreen


## Cuts the shell's connection as a lost network would, and waits until the game has noticed.
func _cut(game: GameShell, peer: int) -> void:
	server.api.multiplayer_peer.disconnect_peer(peer)
	await _wait(func() -> bool: return game.connection.is_resuming())


## P0 05: the connection drops in the lobby and in a match. Every button stays safe, and coming back leads to the match,
## to a card that says it is over, or out of it when Rời trận was chosen meanwhile.
func _test_shell_connection() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	check(await NetTestSupport.login_shell(self, game, "Hoai An"), "The shell logs in")
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	await _wait(func() -> bool: return game.chat_panel.visible)
	var basketball := game.minigames.basketball
	var versus := basketball.versus
	var said := record(versus.notice)
	var peer_of := func() -> int: return game.net.api.get_unique_id()
	await _wait(func() -> bool: return server.lobby.room("UIT").player_node(peer_of.call()) != null)

	# In the lobby.
	server.lobby.room("UIT").player_node(peer_of.call()).net_position = COURT_AT
	game.gameplay.player.global_position = COURT_AT
	basketball.open(COURT)
	versus.open(COURT)
	versus._on_mode_chosen(&"friend_1v1")
	check(await _wait(func() -> bool: return basketball.screen is VersusLobby), "The player is in a lobby")
	await _cut(game, peer_of.call())
	var lobby := basketball.screen as VersusLobby
	lobby.team_requested.emit(1)
	lobby.ready_toggled.emit(true)
	lobby.start_requested.emit()
	lobby.invite_requested.emit(_peer("A"))
	check(basketball.screen == lobby, "Cut off, the lobby's buttons do nothing")
	check(await _wait(func() -> bool: return basketball.screen is VersusModeMenu), "Back in the room the lost seat leads to Kiểu đấu")
	check(said.any(func(entry: Array) -> bool: return entry[0] == VersusWiring.LOBBY_GONE), "which says why")

	# Back in time: the match goes on.
	basketball.close()
	var screen := await _shell_match(game, peer_of.call())
	check(screen != null and versus.is_online_match(), "A match starts")
	await _cut(game, peer_of.call())
	await ticks(20)
	check(basketball.screen == screen, "Cut off, the match stays on screen under the connection screen")
	check(await _wait(func() -> bool: return basketball.screen is VersusScreen and basketball.screen != screen), "Back in time the server gives the seat back")
	check(said.any(func(entry: Array) -> bool: return entry[0] == VersusWiring.RETURNED), "and the game says so")
	var back := basketball.screen as VersusScreen
	var tick := back.sim.tick
	check(await _wait(func() -> bool: return back.sim.tick > tick + 10) and not back.gone, "The match runs on")
	await ticks(roundi(VersusWiring.RETURN_SECONDS * 60.0) + 20)
	check(not back.gone and basketball.screen == back, "and is not taken for a lost one")

	# It ended meanwhile.
	await _cut(game, peer_of.call())
	server.match_hub.basketball.leave(_peer("A"))
	check(await _wait(func() -> bool: return back.gone), "Back too late, a card says the match is over")
	check(not versus.is_online_match() and (back.get_node("VersusPause/%Leave") as Button).is_visible_in_tree()
			and str(back.get_node("VersusPause/%Leave").get(&"text")) == VersusPause.TO_COURT and not (back.get_node("VersusPause/%Resume") as Button).visible, "with Về sân only")
	(back.get_node("VersusPause/%Leave") as Button).pressed.emit()
	await ticks(3)
	check(not basketball.is_open() and game.gameplay.modes.is_exploring(), "which gives the controls back")

	# Rời trận while cut off.
	screen = await _shell_match(game, peer_of.call())
	var before := server.accounts.rating(server.login.account_of(peer_of.call()), GAME, 1200)
	var account := server.login.account_of(peer_of.call())
	var count := results["A"].size()
	await _cut(game, peer_of.call())
	screen.leave_requested.emit()
	await ticks(3)
	check(not basketball.is_open(), "Rời trận while cut off closes the match at once")
	check(await _wait(func() -> bool: return results["A"].size() > count), "Back in the room the server hears it")
	await ticks(10)
	check(int(results["A"].back()[0].winner) != -1 and not results["A"].back()[0].left and server.accounts.rating(account, GAME, 1200) < before, "It is a loss, as Rời trận says")
	check(not basketball.is_open() and game.gameplay.modes.is_exploring(), "and nothing pulls the player back onto the court")

	# A lobby's state that arrives after the player left it opens nothing.
	versus._on_lobby({"mode": "friend_1v1", "seats": []})
	check(not basketball.is_open() and basketball.screen == null, "A stale lobby message opens nothing")
	game.net.disconnect_from_server()
	game.queue_free()
	await ticks(2)
