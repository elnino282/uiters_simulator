extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/pool_online_test.gd
## Online pool with a real server and real clients (PD-103). A lobby opens only for a member standing at a pool table
## on Tòa A floor 2 (the same point of floor 1 is refused) and only for a known kind of match; a second member joins,
## only the host starts, both get their seats and the table, the table is then busy, and nothing of it reaches the
## room's basketball or badminton NetMatch. A shot sent over the link is played by the server once and its snapshots
## answer it (one from the seat whose turn it is not is answered and not played). A finished match is saved as "pool", unrated, gives ĐRL, and both get the result. Rời trận is a loss at
## once; a lost connection is not: the seat is held with the other player told, the account's next connection gets
## the seat and the table back, and only when the hold runs out is the match lost. With both players away the match
## is dropped unsaved. Opening a pool lobby leaves a badminton lobby. Two accounts that play again at a table take
## turns to break. A match that cannot be saved says so. In the shell: Bạn bè 1v1 shows the lobby with pool's words,
## the host's Bắt đầu starts the match on screen, the player's shot reaches the server, the pause does not stop it,
## the result says it was saved and Đấu lại leads back to the lobby; a connection lost in the lobby leads to Kiểu
## đấu, one lost in a match brings the match back, and one that outlasts the match brings the card that says so;
## going on offline (Xem thử trường) instead ends the lobby or the match on screen at once.

const FLOOR := &"level_toa_a_f2"
const TABLE := &"loc_pool_toa_a_1"
const TABLE_AT := Vector2(272, 604)
## The shell's matches are at another table, so that who breaks there does not depend on the matches before.
const SHELL_TABLE := &"loc_pool_toa_a_3"
const SHELL_AT := Vector2(464, 604)
const BADMINTON_COURT := &"loc_badminton_court_1"
const BADMINTON_AT := Vector2(-2081, -1992)
const GAME := ServerPoolMatches.GAME
const MODE := &"friend_1v1"
const Phase = PoolMatch.Phase
const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_pool_online_settings.cfg"

var server: NetServer
var clients: Dictionary[String, Dictionary] = {}
## Per client name: what the room's Pool NetMatch told it, and what the other games' did.
var lobbies: Dictionary[String, Array] = {}
var starts: Dictionary[String, Array] = {}
var snapshots: Dictionary[String, Array] = {}
var events: Dictionary[String, Array] = {}
var results: Dictionary[String, Array] = {}
var refusals: Dictionary[String, Array] = {}
var others_heard: Dictionary[String, Array] = {}


func run_tests() -> void:
	server = NetTestSupport.start_server(self)
	for person: Array in [["A", "Minh Khoa"], ["B", "Bao Ngoc"], ["C", "Gia Huy"]]:
		check(await _connect(person[0], person[1]), "%s is in the room, at the pool table" % person[1])
	await _test_lobby_and_start()
	await _test_play_and_result()
	await _test_rematch_breaks()
	await _test_leaving_is_a_loss()
	await _test_other_game()
	await _test_failed_save()
	await _test_held_seat()
	await _test_shell()
	await _test_shell_connection()
	await _test_shell_offline()
	await _test_both_away()
	check(true, "Ran to the end")
	NetTestSupport.cleanup(server, clients.values())
	await ticks(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _net(key: String) -> NetClient:
	return clients[key].net as NetClient


func _pl(key: String) -> NetMatch:
	return _net(key).room.pool


func _peer(key: String) -> int:
	return _net(key).api.get_unique_id()


func _account(key: String) -> int:
	return server.login.account_of(_peer(key))


func _node(key: String) -> RemotePlayer:
	return server.lobby.room(RoomRules.PUBLIC_CODE).player_node(_peer(key))


func _table(court: StringName = TABLE) -> PoolServerMatch:
	return server.match_hub.pool.match_at("UIT", court)


func _wait(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)


func _heard(key: String, kind: StringName, seat: int) -> bool:
	return events[key].any(func(row: Array) -> bool: return row[1] == kind and row[2] == seat)


## A client that is logged in as `display_name`, in the shared room and standing at the pool table on floor 2.
func _connect(key: String, display_name: String) -> bool:
	var client: Dictionary = NetTestSupport.make_client(self, key + str(Time.get_ticks_usec()))
	clients[key] = client
	var net := client.net as NetClient
	net.connect_to(NetTestSupport.url(server))
	if not await NetTestSupport.wait_until(self, func() -> bool: return net.is_online()):
		return false
	if not await NetTestSupport.login(self, client, display_name):
		return false
	net.room_joined.connect(func(_code: String) -> void:
		lobbies[key] = record(net.room.pool.lobby_received)
		starts[key] = record(net.room.pool.started)
		snapshots[key] = record(net.room.pool.snapshot_received)
		events[key] = record(net.room.pool.event_received)
		results[key] = record(net.room.pool.ended)
		refusals[key] = record(net.room.pool.refused)
		others_heard[key] = record(net.room.match.lobby_received)
		others_heard[key].append_array(record(net.room.match.started))
		others_heard[key].append_array(record(net.room.badminton.started))
		net.room.match.snapshot_received.connect(func(_a: int, _t: int, _b: PackedByteArray) -> void: others_heard[key].append("snapshot"))
		net.room.badminton.snapshot_received.connect(func(_a: int, _t: int, _b: PackedByteArray) -> void: others_heard[key].append("snapshot")))
	net.join(display_name, RoomRules.PUBLIC_CODE)
	var peer := net.api.get_unique_id()
	if not await NetTestSupport.wait_until(self, func() -> bool:
			return net.room != null and server.lobby.room(RoomRules.PUBLIC_CODE).player_node(peer) != null):
		return false
	return await _enter(key, FLOOR, TABLE_AT)


## Puts a client in `level` ("" is the campus) at `at`, as the shell does through a door.
func _enter(key: String, level: StringName, at: Vector2) -> bool:
	var node := _node(key)
	var player := clients[key].player as Node2D
	if level != &"":
		player.position = (load("res://data/net/shared_levels.tres") as SharedLevels).entry(level)
	_net(key).set_level(level)
	if not await _wait(func() -> bool: return node.level_id == level):
		return false
	player.position = at
	return await NetTestSupport.walk_on_server(self, server, _net(key).api.get_unique_id(), at, level)  # SEC-M2


## `first` and `second` in a started match at the table (`first` hosts on seat 0).
func _start(first: String = "A", second: String = "B") -> PoolServerMatch:
	var before := [starts[first].size(), starts[second].size()]
	_pl(first).open(TABLE, MODE)
	await _wait(func() -> bool: return _table() != null and _table().people().size() == 1)
	_pl(second).open(TABLE, MODE)
	var found := _table()
	await _wait(func() -> bool: return found.people().size() == 2)
	_pl(first).set_ready(true)
	_pl(second).set_ready(true)
	await _wait(func() -> bool: return found.can_start())
	_pl(first).start()
	await _wait(func() -> bool: return starts[first].size() > before[0] and starts[second].size() > before[1])
	return found


## `seat` has cleared its group and pots the 8: the server's next tick ends the match 8-0.
func _decide(found: PoolServerMatch, seat: int = 0) -> void:
	var groups := PackedInt32Array([PoolRules.Group.SOLIDS, PoolRules.Group.STRIPES])
	if seat == 1:
		groups.reverse()
	found.game.groups = groups
	for ball in range(1, 9):
		found.game.sim.potted[ball] = 1
	found.game._finish(seat, PoolRules.Ending.EIGHT)


func _shot(angle_degrees: float, power: float) -> PoolShot:
	return PoolShot.make(Vector2.from_angle(deg_to_rad(angle_degrees)), power, Vector2.ZERO)


func _test_lobby_and_start() -> void:
	check(await _enter("C", &"level_toa_a", TABLE_AT), "(C stands at the same point of floor 1)")
	_pl("C").open(TABLE, MODE)
	check(await _wait(func() -> bool: return refusals["C"].size() == 1) and refusals["C"][0][0] == ServerMatches.Refusal.NOT_AT_COURT, "A lobby opens only for someone standing at the table on floor 2")
	await _enter("C", FLOOR, TABLE_AT)
	_pl("A").open(TABLE, &"tournament")
	check(await _wait(func() -> bool: return refusals["A"].size() == 1) and refusals["A"][0][0] == ServerMatches.Refusal.UNKNOWN_MODE, "and only for a known kind of match")
	_pl("A").open(&"loc_pool_toa_a_4", MODE)
	check(await _wait(func() -> bool: return refusals["A"].size() == 2) and refusals["A"][1][0] == ServerMatches.Refusal.NOT_AT_COURT, "and not at a table the player does not stand at")
	_pl("A").open(TABLE, MODE)
	check(await _wait(func() -> bool: return lobbies["A"].size() >= 1), "A opens the table's lobby")
	var state: Dictionary = lobbies["A"].back()[0]
	check(str(state.mode) == "friend_1v1" and int(state.host) == _peer("A") and (state.seats as Array).size() == 2
			and str(state.seats[0].name) == "Minh Khoa" and state.seats[1].npc and not state.rated and not state.can_start,
			"and gets its state: hosted by A, a free seat, unrated, not ready to start")
	var found := _table()
	_pl("A").set_ready(true)
	_pl("A").start()
	await ticks(10)
	check(found.phase == PoolServerMatch.Phase.LOBBY, "One person cannot start a match")
	_pl("B").open(TABLE, MODE)
	check(await _wait(func() -> bool: return found.people().size() == 2), "B joins the same lobby")
	_pl("B").set_ready(true)
	await _wait(func() -> bool: return found.can_start())
	_pl("B").start()
	await ticks(10)
	check(found.phase == PoolServerMatch.Phase.LOBBY, "Only the host starts")
	_pl("A").start()
	check(await _wait(func() -> bool: return starts["A"].size() == 1 and starts["B"].size() == 1), "The host starts: both are told")
	var info: Dictionary = starts["A"][0][0]
	check(int(info.seat) == 0 and int(starts["B"][0][0].seat) == 1 and Array(info.names) == ["Minh Khoa", "Bao Ngoc"]
			and not info.resumed and str(info.court) == String(TABLE), "their seats, both names and the table")
	var first := PoolMatch.new()
	first.restore(starts["B"][0][1])
	check(first.phase == Phase.AIM and first.turn == 0 and first.breaking and first.in_hand and first.timed and first.shot_no == 0,
			"and a first snapshot: the host breaks, cue ball in hand, on the shot clock")
	_pl("C").open(TABLE, MODE)
	check(await _wait(func() -> bool: return refusals["C"].size() == 2) and refusals["C"][1][0] == ServerMatches.Refusal.BUSY, "The table is busy for a third member")
	check(server.match_hub.basketball.match_at("UIT", TABLE) == null and server.match_hub.badminton.match_at("UIT", TABLE) == null
			and others_heard["A"].is_empty() and others_heard["B"].is_empty(), "None of it is another game's match or reaches its NetMatch")


func _test_play_and_result() -> void:
	var found := _table()
	_pl("B").send_input(1, 0, PoolWire.shoot(1, 0, _shot(180.0, 0.5)))
	await ticks(20)
	check(found.game.shot_no == 0 and found.game.phase == Phase.AIM, "The seat whose turn it is not shoots nothing")
	var record := PoolWire.shoot(1, 0, _shot(0.0, 0.8))
	for again in 3:
		_pl("A").send_input(1, 0, record)
		await ticks(2)
	check(await _wait(func() -> bool: return found.game.shot_no == 1), "A's shot is played by the server")
	check(await _wait(func() -> bool: return snapshots["A"].size() > 3 and int(snapshots["A"].back()[0]) == 1), "The snapshots come back, answering it")
	check(int(snapshots["B"].back()[0]) == 1 and int(found.game.stats[1][&"shots"]) == 0, "B's is answered too, so that it is not sent again, and was not played")
	check(await _wait(func() -> bool: return found.game.phase == Phase.AIM), "The balls come to rest and the shot is judged")
	check(found.game.shot_no == 1 and int(found.game.stats[0][&"shots"]) == 1, "once, however often it was sent")
	check(events["B"].any(func(row: Array) -> bool: return row[1] == &"shot" and row[2] == 0)
			and events["B"].any(func(row: Array) -> bool: return row[1] == &"turn"), "The stroke and the next turn were told with their ticks")
	var seen := PoolMatch.new()
	seen.restore(snapshots["B"].back()[2])
	check(seen.shot_no == 1 and seen.turn == found.game.turn and seen.sim.pos[PoolSim.CUE].distance_to(found.game.sim.pos[PoolSim.CUE]) < 0.01,
			"and B's last snapshot is the table as it lies")
	var saved := record(server.match_hub.pool.match_saved)
	var matches := server.accounts.match_count()
	var drl := server.accounts.drl_sum(_account("A"))
	_decide(found)
	check(await _wait(func() -> bool: return results["A"].size() == 1 and results["B"].size() == 1), "The match ends: both get the result")
	var mine: Dictionary = results["A"][0][0]
	var theirs: Dictionary = results["B"][0][0]
	check(int(mine.winner) == 0 and mine.score == [8.0, 0.0] and int(mine.my_team) == 0 and int(theirs.my_team) == 1
			and mine.saved and not mine.rated and not mine.forfeit and (mine.stats as Array).size() == 2
			and int(mine.ending) == PoolRules.Ending.EIGHT and mine.groups == [0.0, 1.0],
			"8-0 for seat 0 by the 8, saved, unrated, with the groups and both seats' counts")
	check(_heard("B", &"win", 0), "The end of the game was told")
	check_eq(server.accounts.match_count(), matches + 1, "One match is saved")
	var row: Dictionary = server.accounts._select("SELECT game, mode, court, score_a, score_b, winner, rated FROM matches ORDER BY id DESC LIMIT 1")[0]
	check(str(row.game) == GAME and str(row.mode) == "friend_1v1" and str(row.court) == String(TABLE) and int(row.score_a) == 8
			and int(row.score_b) == 0 and int(row.winner) == 0 and int(row.rated) == 0, "as an unrated pool match with its score")
	check(server.accounts._select("SELECT COUNT(*) AS n FROM ratings WHERE game = ?", [GAME])[0].n == 0, "No rating is kept for pool")
	check(saved.size() == 1 and (saved[0][1] as Array).size() == 2 and saved[0][1][0].won and not saved[0][1][1].won, "The ĐRL ledger hears of it")
	check(server.accounts.drl_sum(_account("A")) > drl, "and the winner gets ĐRL for it")
	check(_table() == null, "The table is free at once")


## Đấu lại is the lobby again: the two who just played swap who breaks, whoever hosts; another pair starts afresh.
func _test_rematch_breaks() -> void:
	var found := await _start("A", "B")
	check(found.breaker == 1 and found.game.turn == 1, "The same two again: the one who did not break last time breaks")
	_decide(found, 1)
	await _wait(func() -> bool: return _table() == null)
	found = await _start("B", "A")
	check(found.breaker == 1 and found.accounts()[1] == _account("A") and found.game.turn == 1, "and again the other one, although the seats changed")
	_decide(found)
	await _wait(func() -> bool: return _table() == null)
	found = await _start("A", "C")
	check(found.breaker == 0 and found.game.turn == 0, "With someone else at the table the host breaks")
	_decide(found)
	await _wait(func() -> bool: return _table() == null)


func _test_leaving_is_a_loss() -> void:
	var count := [results["A"].size(), results["B"].size()]
	var found := await _start()
	_pl("A").leave()
	check(await _wait(func() -> bool: return results["B"].size() > count[1]), "Rời trận ends the match")
	var result: Dictionary = results["B"].back()[0]
	check(int(result.winner) == 1 and result.forfeit and result.saved and int(result.ending) == PoolRules.Ending.FORFEIT, "The one who stays wins by forfeit, and the match is saved")
	check(found.phase == PoolServerMatch.Phase.ENDED and _heard("B", &"forfeit", 0), "and is told who gave up")
	await ticks(10)
	check_eq(results["A"].size(), count[0], "The one who left is sent nothing")
	check(bool(server.accounts._select("SELECT left FROM match_players WHERE match_id = (SELECT MAX(id) FROM matches) AND seat = 0")[0].left), "The saved match says who left")


## Someone waiting in a badminton lobby who opens a pool lobby is out of the first (ServerMatchHub).
func _test_other_game() -> void:
	await _enter("C", &"", BADMINTON_AT)
	_net("C").room.badminton.open(BADMINTON_COURT, MODE)
	check(await _wait(func() -> bool: return server.match_hub.badminton.match_at("UIT", BADMINTON_COURT) != null), "(C waits in a badminton lobby)")
	await _enter("C", FLOOR, TABLE_AT)
	_pl("C").open(TABLE, MODE)
	check(await _wait(func() -> bool: return _table() != null and _table().people().size() == 1), "C opens a pool lobby")
	check(server.match_hub.badminton.match_at("UIT", BADMINTON_COURT) == null, "and is out of the badminton lobby")
	_pl("C").leave()
	check(await _wait(func() -> bool: return _table() == null), "A lobby nobody sits in is gone")


func _test_failed_save() -> void:
	var saved := record(server.match_hub.pool.match_saved)
	var matches := server.accounts.match_count()
	var count := results["A"].size()
	check(server.accounts._exec("CREATE TRIGGER refuse BEFORE INSERT ON match_players WHEN NEW.seat = 1 BEGIN SELECT RAISE(ABORT, 'test'); END"), "(the database refuses the second player's row)")
	var found := await _start()
	_decide(found)
	check(await _wait(func() -> bool: return results["A"].size() > count), "A match that cannot be saved still ends")
	check(not results["A"].back()[0].saved and int(results["A"].back()[0].winner) == 0, "and its result says so")
	check(server.accounts.match_count() == matches and saved.is_empty(), "Nothing was saved and nothing is rewarded")
	server.accounts._exec("DROP TRIGGER refuse")


## A lost connection: the seat is held, the account's next connection gets it back, and only a hold that runs out
## loses the match.
func _test_held_seat() -> void:
	var count := results["A"].size()
	var found := await _start("A", "C")
	var account := _account("C")
	# C drops while A's break runs.
	_pl("A").send_input(1, 0, PoolWire.shoot(1, 0, _shot(0.0, 1.0)))
	await _wait(func() -> bool: return found.game.phase == Phase.MOVING)
	_net("C").disconnect_from_server()
	check(await _wait(func() -> bool: return found.people().size() == 1), "C's connection ends in a match")
	check(found.phase == PoolServerMatch.Phase.PLAYING and found.accounts()[1] == account and _table() == found, "Its seat waits for the account; the match goes on")
	check(await _wait(func() -> bool: return _heard("A", &"away", 1)), "The other player is told who is away")
	check_eq(results["A"].size(), count, "Nobody has lost")
	(clients["C"].holder as Node).free()
	check(await _connect("C", "Gia Huy"), "C logs in again and joins the room")
	check(await _wait(func() -> bool: return starts["C"].size() == 1), "and is put back into the match")
	var info: Dictionary = starts["C"][0][0]
	check(info.resumed and int(info.seat) == 1 and found.seat_of(_peer("C")) == 1 and found.people().size() == 2, "in its own seat")
	var seen := PoolMatch.new()
	seen.restore(starts["C"][0][1])
	check(seen.shot_no == 1 and seen.ticks > 0 and seen.ticks <= found.game.ticks, "with the table as it stands, the break played")
	check(await _wait(func() -> bool: return _heard("A", &"back", 1)), "The other player is told it is back")
	check(await _wait(func() -> bool: return snapshots["C"].size() > 2), "and the snapshots reach the new connection")
	# It drops again and stays away: the hold runs out.
	await _wait(func() -> bool: return found.game.phase == Phase.AIM)
	_net("C").disconnect_from_server()
	await _wait(func() -> bool: return found.people().size() == 1)
	found.game.turn = 1
	var clock := found.game.clock_left
	await ticks(30)
	check(found.game.clock_paused and found.game.clock_left == clock, "The shot clock stands while the absent player has the table")
	found.seats[1].away = found.params.hold_ticks - 5
	check(await _wait(func() -> bool: return results["A"].size() > count), "The hold runs out: the match ends")
	var result: Dictionary = results["A"].back()[0]
	check(int(result.winner) == 0 and result.forfeit and result.saved, "The one who stayed wins by forfeit, saved")
	check(bool(server.accounts._select("SELECT left FROM match_players WHERE match_id = (SELECT MAX(id) FROM matches) AND seat = 1")[0].left), "and the saved match says who left")
	check(_table() == null, "The table is free")
	(clients["C"].holder as Node).free()
	check(await _connect("C", "Gia Huy"), "(C is back in the room)")
	await ticks(20)
	check(starts["C"].is_empty(), "Coming back after that brings no match")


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
	game.level_host.enter(FLOOR, &"stair_3")
	await ticks(3)
	check(await _stand_at_table(game), "and stands at a pool table on floor 2")
	return game


## The shell's player at its table, on the server too (also after it came back on a new connection).
func _stand_at_table(game: GameShell) -> bool:
	if not await _wait(func() -> bool: return server.lobby.room("UIT").player_node(game.net.api.get_unique_id()) != null):
		return false
	var node := server.lobby.room("UIT").player_node(game.net.api.get_unique_id())
	game.gameplay.player.global_position = SHELL_AT
	return await _wait(func() -> bool: return node.level_id == FLOOR and node.net_position.distance_to(SHELL_AT) < 2.0)


## The shell and A in a started match at the shell's table; the shell hosts unless `a_hosts`.
func _shell_match(game: GameShell, a_hosts: bool = false) -> PoolScreen:
	var pool := game.minigames.pool
	if a_hosts:
		_pl("A").open(SHELL_TABLE, MODE)
		await _wait(func() -> bool: return _table(SHELL_TABLE) != null and _table(SHELL_TABLE).people().size() == 1)
	if not pool.is_open():
		pool.open(SHELL_TABLE)
	if not pool.screen is VersusLobby:
		(pool.screen.get_node("%Friend1v1") as Button).pressed.emit()
	await _wait(func() -> bool: return pool.screen is VersusLobby)
	if not a_hosts:
		_pl("A").open(SHELL_TABLE, MODE)
	var found := _table(SHELL_TABLE)
	await _wait(func() -> bool: return found.people().size() == 2)
	_pl("A").set_ready(true)
	(pool.screen.get_node("%Ready") as Button).button_pressed = true
	await _wait(func() -> bool: return found.can_start())
	if a_hosts:
		_pl("A").start()
	else:
		await _wait(func() -> bool: return not (pool.screen.get_node("%Start") as Button).disabled)
		(pool.screen.get_node("%Start") as Button).pressed.emit()
	await _wait(func() -> bool: return pool.screen is PoolScreen)
	return pool.screen as PoolScreen


func _test_shell() -> void:
	await _enter("A", FLOOR, SHELL_AT)
	var game := await _shell("Thanh Tam")
	var pool := game.minigames.pool
	var said := record(pool.notice)
	check(pool.open(SHELL_TABLE), "The pool table opens")
	var kinds := pool.screen as VersusModeMenu
	check(kinds != null and not (kinds.get_node("%Friend1v1") as Button).disabled and not (kinds.get_node("%Friend1v1Soon") as Control).visible, "Online in a room, Bạn bè 1v1 is open")
	(kinds.get_node("%Friend1v1") as Button).pressed.emit()
	check(await _wait(func() -> bool: return pool.screen is VersusLobby), "It shows the lobby")
	var lobby := pool.screen as VersusLobby
	check(str(lobby.get_node("%Rules").get(&"text")).contains("8 bi") and (lobby.get_node("%Start") as Button).disabled
			and not (lobby.get_node("%Switch") as Control).visible, "with pool's rules, no side to change, and no start alone")
	_pl("A").open(SHELL_TABLE, MODE)
	check(await _wait(func() -> bool: return (lobby.state.get("seats", []) as Array).all(func(row: Dictionary) -> bool: return not row.npc)), "A joins: the lobby shows both people")
	_pl("A").set_ready(true)
	(lobby.get_node("%Ready") as Button).button_pressed = true
	check(await _wait(func() -> bool: return not (lobby.get_node("%Start") as Button).disabled), "Both ready: the host's Bắt đầu lights up")
	(lobby.get_node("%Start") as Button).pressed.emit()
	check(await _wait(func() -> bool: return pool.screen is PoolScreen), "The match starts on screen")
	var screen := pool.screen as PoolScreen
	check(screen.is_online() and screen.client.my_seat == 0 and pool.is_online_match() and screen.page == PoolScreen.Page.LIVE, "as an online match on the host's seat")
	check(game.gameplay.modes.current() == ModeController.Mode.MINIGAME, "still in MINIGAME")
	check(screen.name_of(1) == "Minh Khoa" and screen.my_turn() and screen.game.breaking and screen.game.timed, "against A, the host to break, on the shot clock")
	var found := _table(SHELL_TABLE)
	var tick := found.game.ticks
	check(await _wait(func() -> bool: return found.game.ticks > tick + 30 and screen.client.server_tick() > tick), "The screen hears the server tick on")
	# The other player's connection: the line under the table counts the seconds its seat is held for.
	var friend := _peer("A")
	found.peer_left(friend)
	check(await _wait(func() -> bool: return screen.hud.status() == "Minh Khoa mất kết nối · giữ chỗ thêm %d giây" % (found.params.hold_ticks / 60)),
			"A's connection ends: the line says how long its seat is held (%s)" % screen.hud.status())
	check(found.rejoin(friend, _account("A")), "(A is back)")
	check(await _wait(func() -> bool: return screen.hud.status().contains("đã quay lại")), "and says when A is back")
	screen.aim = 0.0
	screen.ask_shot(0.9)
	var held := true
	for i in 120:
		if screen.game.phase == Phase.MOVING:
			break
		held = held and screen.table_view.stick_shown and not screen.my_turn()
		await ticks(1)
	check(held and screen.table_view.is_following(), "The cue stays at the ball until the server has played the shot, then goes through")
	check(await _wait(func() -> bool: return found.game.shot_no == 1), "The player's shot is played by the server")
	check(await _wait(func() -> bool: return screen.game.phase == Phase.MOVING or screen.game.shot_no == 1), "and the balls run on the screen")
	await tap_action(&"pause")
	var paused_at := found.game.ticks
	await ticks(30)
	check(screen.menu_open and found.game.ticks > paused_at and (screen._pause_menu.get_node("%OnlineNote") as Control).visible, "The pause does not stop an online match, and says so")
	await tap_action(&"pause")
	check(not screen.menu_open and not screen._pause_menu.visible, "Esc again closes it")
	check(await _wait(func() -> bool: return found.game.phase == Phase.AIM and screen.game.phase == Phase.AIM and screen.game.ticks >= found.game.ticks - 30), "The balls stop on both")
	var same := true
	for ball in PoolSim.BALLS:
		same = same and screen.game.sim.potted[ball] == found.game.sim.potted[ball]
		if found.game.sim.potted[ball] == 0:
			same = same and screen.game.sim.pos[ball].distance_to(found.game.sim.pos[ball]) < 0.01
	check(same and screen.game.turn == found.game.turn and screen.game.shot_no == 1, "and the screen's table is the server's")
	_decide(found)
	check(await _wait(func() -> bool: return pool.screen is PoolResult), "The server's result shows")
	var result := pool.screen as PoolResult
	check(not pool.is_online_match() and result.saving == BadmintonResult.Saving.SAVED, "saved by the server")
	check_eq([str(result.get_node("%Heading").get(&"text")), str(result.get_node("%Score").get(&"text")), str(result.get_node("%Opponent").get(&"text"))],
			[VersusResult.WON, VersusResult.SCORE_FORMAT % [8, 0], "Minh Khoa"], "a win, 8-0, against A")
	check_eq(str(result.get_node("%Why").get(&"text")), PoolResult.WHY[PoolRules.Ending.EIGHT], "with how the game ended")
	(result.get_node("%Rematch") as Button).pressed.emit()
	(result.get_node("%Rematch") as Button).pressed.emit()
	check(await _wait(func() -> bool: return pool.screen is VersusLobby), "Đấu lại goes to the lobby")
	var again := _table(SHELL_TABLE)
	check(again.phase == PoolServerMatch.Phase.LOBBY and again.people().size() == 1, "which holds the player once, however often it was pressed")
	await tap_action(&"pause")
	check(await _wait(func() -> bool: return pool.screen is VersusModeMenu and _table(SHELL_TABLE) == null), "Esc leaves the lobby for Kiểu đấu, and the server's lobby is gone")

	# Joining second: seat 1, and after the match just played it is the joiner's break.
	screen = await _shell_match(game, true)
	found = _table(SHELL_TABLE)
	check(screen.client.my_seat == 1 and screen.name_of(0) == "Minh Khoa", "The one who joined second sits on seat 1")
	check(found.breaker == 0 and not screen.my_turn(), "A, who did not break the last game, breaks this one")
	# The other one leaves: a win by forfeit.
	_pl("A").leave()
	check(await _wait(func() -> bool: return screen.opponent_left), "A leaves: the table says so")
	check(await _wait(func() -> bool: return pool.screen is PoolResult), "and the result follows")
	check(str(pool.screen.get_node("%Heading").get(&"text")) == VersusResult.WON and said.any(func(entry: Array) -> bool: return entry[0] == PoolWiring.OPPONENT_LEFT), "a win, with a notice that the other left")
	# Rời trận from the pause.
	(pool.screen.get_node("%Rematch") as Button).pressed.emit()
	await _wait(func() -> bool: return pool.screen is VersusLobby)
	screen = await _shell_match(game)
	var count := results["A"].size()
	await tap_action(&"pause")
	(screen._pause_menu.get_node("%Leave") as Button).pressed.emit()
	check(await _wait(func() -> bool: return results["A"].size() > count) and int(results["A"].back()[0].winner) == 1 and results["A"].back()[0].forfeit, "Rời trận from the pause: the other wins by forfeit")
	check(not pool.is_open() and game.gameplay.modes.is_exploring(), "and the player is back on the floor")
	game.queue_free()
	await ticks(5)


func _test_shell_connection() -> void:
	var game := await _shell("Hoai An")
	var pool := game.minigames.pool
	var said := record(pool.notice)
	var peer_of := func() -> int: return game.net.api.get_unique_id()
	# In the lobby.
	pool.open(SHELL_TABLE)
	pool._on_mode_chosen(MODE)
	check(await _wait(func() -> bool: return pool.screen is VersusLobby), "The player is in a lobby")
	server.api.multiplayer_peer.disconnect_peer(peer_of.call())
	await _wait(func() -> bool: return game.connection.is_resuming())
	var lobby := pool.screen as VersusLobby
	lobby.ready_toggled.emit(true)
	lobby.start_requested.emit()
	check(pool.screen == lobby, "Cut off, the lobby's buttons do nothing")
	check(await _wait(func() -> bool: return pool.screen is VersusModeMenu), "Back in the room the lost seat leads to Kiểu đấu")
	check(said.any(func(entry: Array) -> bool: return entry[0] == PoolWiring.LOBBY_GONE), "which says why")
	check(_table(SHELL_TABLE) == null, "The server's lobby went with the connection")

	# In a match: the seat is held and the match comes back.
	check(await _stand_at_table(game), "(the player stands at the table again)")
	var screen := await _shell_match(game)
	var found := _table(SHELL_TABLE)
	var mine := found.seat_of(peer_of.call())
	check(screen != null and mine >= 0, "A match starts")
	var count := results["A"].size()
	var heard := events["A"].size()
	server.api.multiplayer_peer.disconnect_peer(peer_of.call())
	await _wait(func() -> bool: return game.connection.is_resuming())
	check(found.phase == PoolServerMatch.Phase.PLAYING and found.people().size() == 1, "The connection drops: the server holds the seat")
	check(pool.screen == screen, "The match stays on screen under the connection screen")
	check(await _wait(func() -> bool: return found.people().size() == 2), "Back in the room the player has the seat again")
	check(await _wait(func() -> bool: return pool.screen is PoolScreen and pool.screen != screen), "and the match is on screen as the server has it")
	var back := pool.screen as PoolScreen
	check(back.client.my_seat == mine and back.is_online() and pool.is_online_match() and not back.gone and back.page == PoolScreen.Page.LIVE, "on the same seat, live")
	check(events["A"].slice(heard).any(func(row: Array) -> bool: return row[1] == &"away" and row[2] == mine)
			and await _wait(func() -> bool: return events["A"].slice(heard).any(func(row: Array) -> bool: return row[1] == &"back" and row[2] == mine)),
			"The other player was told it was away and is back")
	check_eq(results["A"].size(), count, "Nobody has lost")
	await ticks(int(PoolWiring.RESUME_SECONDS * 60.0) + 30)
	check(pool.screen == back and not back.gone, "It is not taken for a match that ended")
	if found.game.turn != mine:
		found.game.turn = mine
		await _wait(func() -> bool: return back.my_turn())
	back.aim = 0.0 if mine == 0 else PI
	back.ask_shot(0.6)
	check(await _wait(func() -> bool: return found.game.shot_no == 1), "The player plays on: its shot is taken")

	# The match ends while the player is away: back in the room a card says so.
	server.api.multiplayer_peer.disconnect_peer(peer_of.call())
	await _wait(func() -> bool: return game.connection.is_resuming())
	found.seats[mine].away = found.params.hold_ticks - 5
	check(await _wait(func() -> bool: return results["A"].size() > count) and int(results["A"].back()[0].winner) == 1 - mine and results["A"].back()[0].forfeit,
			"Away for longer than the hold: the other wins by forfeit")
	await _wait(func() -> bool: return not game.connection.is_resuming() and game.net.room != null)
	check(not back.gone, "Back in the room the match is waited for a moment")
	check(await _wait(func() -> bool: return back.gone), "then a card says the match is over")
	check(not pool.is_online_match() and (back._pause_menu.get_node("%Leave") as Button).visible and not (back._pause_menu.get_node("%Resume") as Button).visible, "with only the way out")
	(back._pause_menu.get_node("%Leave") as Button).pressed.emit()
	check(not pool.is_open() and game.gameplay.modes.is_exploring(), "which leads back to the floor")

	# A match given back waits while a menu holds the controls; one that ends meanwhile does not open any more.
	pool._resume = [{"court": SHELL_TABLE, "seat": 0, "tick": 0}, PoolMatch.new().snapshot()]
	pool._on_ended({"winner": 0, "my_team": 0})
	pool._try_resume()
	check(not pool.is_open() and said.any(func(entry: Array) -> bool: return entry[0] == PoolWiring.ENDED_WON),
			"A match that ends before it is shown again is told, not opened")
	game.queue_free()
	await ticks(5)


## Xem thử trường after a lost connection (NET-10): no seat comes back, so the lobby leads to Kiểu đấu with a notice and
## the match to the card that says it is over at once.
func _test_shell_offline() -> void:
	var game := await _shell("Bao Chau")
	var pool := game.minigames.pool
	var said := record(pool.notice)
	pool.open(SHELL_TABLE)
	pool._on_mode_chosen(MODE)
	check(await _wait(func() -> bool: return pool.screen is VersusLobby), "The player is in a lobby")
	server.api.multiplayer_peer.disconnect_peer(game.net.api.get_unique_id())
	check(await _wait(func() -> bool: return game.connection.is_resuming()), "The connection drops")
	(game.connection_screen.get_node("%Offline") as Button).pressed.emit()
	check(pool.screen is VersusModeMenu and said.any(func(entry: Array) -> bool: return entry[0] == PoolWiring.LOBBY_GONE),
			"Xem thử trường: the lobby leads to Kiểu đấu, which says why")
	check((pool.screen.get_node("%Friend1v1") as Button).disabled, "where Bạn bè 1v1 is closed offline")
	game.queue_free()
	await ticks(5)
	game = await _shell("Bao Tran")
	pool = game.minigames.pool
	var screen := await _shell_match(game)
	var found := _table(SHELL_TABLE)
	var mine := found.seat_of(game.net.api.get_unique_id())
	check(screen != null and mine >= 0, "A match starts")
	server.api.multiplayer_peer.disconnect_peer(game.net.api.get_unique_id())
	check(await _wait(func() -> bool: return game.connection.is_resuming()), "The connection drops")
	(game.connection_screen.get_node("%Offline") as Button).pressed.emit()
	check(pool.screen == screen and screen.gone and not pool.is_online_match(), "Xem thử trường: the match shows that it is over at once")
	check((screen._pause_menu.get_node("%Leave") as Button).visible and not (screen._pause_menu.get_node("%Resume") as Button).visible, "with only the way out")
	(screen._pause_menu.get_node("%Leave") as Button).pressed.emit()
	check(not pool.is_open() and game.gameplay.modes.is_exploring(), "which leads back to the floor")
	# The server still holds the seat until its hold runs out: the other player then wins.
	var count := results["A"].size()
	found.seats[mine].away = found.params.hold_ticks - 5
	check(await _wait(func() -> bool: return results["A"].size() > count) and int(results["A"].back()[0].winner) == 1 - mine,
			"The held seat runs out: the other wins")
	game.queue_free()
	await ticks(5)


## Both connections gone until the hold runs out: the match is dropped, nothing is saved.
func _test_both_away() -> void:
	await _enter("A", FLOOR, TABLE_AT)
	var found := await _start("A", "B")
	var matches := server.accounts.match_count()
	var saved := record(server.match_hub.pool.match_saved)
	_net("A").disconnect_from_server()
	_net("B").disconnect_from_server()
	check(await _wait(func() -> bool: return found.people().is_empty()), "Both connections end")
	await ticks(20)
	check(found.phase == PoolServerMatch.Phase.PLAYING and _table() == found, "The match waits for them")
	found.seats[0].away = found.params.hold_ticks - 5
	await ticks(20)
	check(found.phase == PoolServerMatch.Phase.PLAYING, "also when only one of them is out of time")
	found.seats[1].away = found.params.hold_ticks - 5
	check(await _wait(func() -> bool: return _table() == null), "Nobody comes back: the table is free")
	check(found.phase == PoolServerMatch.Phase.ENDED and server.accounts.match_count() == matches and saved.is_empty(), "and nothing is saved")
