extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/match_lobbies_test.gd
## PD-115. One real shell, a remote guest and a local rival. Exercise the lobby
## through the UI, then the original sport-specific game channels over sockets.

const A = NetMatchLobby.Action
const FLOOR := &"level_toa_a_f2"
const SETTINGS := "user://test_match_lobbies.cfg"

var server: NetServer
var registry: ServerMatchLobbies
var shell: GameShell
var controller: MatchLobbyWiring
var clients: Array = []
var guest: Dictionary
var rival: Dictionary
var host: int
var owner: int
var now := 1700000000


func run_tests() -> void:
	check_eq(MatchLobby.code_from_fragment("#match=abc234"), "ABC234", "Shared code URL")
	server = NetTestSupport.start_server(self)
	registry = server.match_hub.lobbies
	registry.clock = func() -> int: return now
	guest = await _client("Remote", "Ngọc Anh", true)
	rival = await _client("Local", "Quang Minh", false)
	shell = (load("res://scenes/main/game.tscn") as PackedScene).instantiate() as GameShell
	shell.settings_path = SETTINGS
	shell.net.server_url = NetTestSupport.url(server)
	root.add_child(shell)
	check(await NetTestSupport.login_shell(self, shell, "Hoàng Nam"), "Host login")
	(shell.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	check(await _wait(func() -> bool: return shell.chat_panel.visible), "Host in UIT")
	controller = shell.minigames.lobbies
	check(not controller.accept_start({"resumed": false}), "A late start cannot reopen a closed lobby")
	host = shell.net.api.get_unique_id()
	owner = server.login.account_of(host)
	var friend := server.login.account_of(guest.net.api.get_unique_id())
	server.accounts.add_friend_request(owner, friend, now)
	server.accounts.accept_friend(owner, friend)
	await _sport(NetMatchLobby.BASKETBALL, &"loc_basketball_court_1", Vector2(478, -1886), &"", shell.minigames.basketball)
	await _sport(NetMatchLobby.FOOTBALL, &"loc_football_pitch", Vector2(118, -2268), &"", shell.minigames.football)
	await _sport(NetMatchLobby.BADMINTON, &"loc_badminton_court_1", Vector2(-2081, -1992), &"", shell.minigames.badminton)
	shell.level_host.enter(FLOOR, &"stair_3")
	rival.player.position = (load("res://data/net/shared_levels.tres") as SharedLevels).entry(FLOOR)
	rival.net.set_level(FLOOR)
	await ticks(6)
	await _sport(NetMatchLobby.POOL, &"loc_pool_toa_a_1", Vector2(272, 604), FLOOR, shell.minigames.pool)
	var table := &"loc_pingpong_toa_a_1"
	await _sport(NetMatchLobby.PP, table, PingpongScoreGame.PLACES.areas[table].get_center(), FLOOR, shell.minigames.pingpong)
	await _host_away(table)
	await _news_boards()
	await _guest_waits(table)
	await _host_plays_on(table)
	await _link_gone(table)
	check_eq(server.accounts.rating(owner, NetMatchLobby.BASKETBALL, 1200), 1200, "Private basketball never affects Elo")
	check_eq(server.accounts.best_rating(owner), 1223, "Highest rating includes new sports")
	check_eq(server.match_hub.playing(), 0, "No active matches")
	shell.net.disconnect_from_server()
	shell.queue_free()
	await ticks(3)
	NetTestSupport.cleanup(server, clients)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))


func _wait(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)


func _client(branch: String, display_name: String, private_room: bool) -> Dictionary:
	var c := NetTestSupport.make_client(self, branch)
	clients.append(c)
	var net: NetClient = c.net
	net.connect_to(NetTestSupport.url(server))
	check(await _wait(net.is_online) and await NetTestSupport.login(self, c, display_name), "Login " + branch)
	if private_room:
		net.create_room(display_name, false)
	else:
		net.join(display_name, "UIT")
	check(await _wait(func() -> bool: return net.room != null), "Enter " + branch)
	return c


func _wire(client: Dictionary) -> NetMatchLobby:
	return client.lobby.get_node("Matches") as NetMatchLobby


func _court(client: Dictionary, game: String) -> NetMatch:
	match game:
		NetMatchLobby.POOL:
			return client.net.room.pool
		NetMatchLobby.FOOTBALL:
			return client.net.room.football
		NetMatchLobby.BADMINTON:
			return client.net.room.badminton
	return client.net.room.match


func _press(text: String) -> void:
	for button: Button in controller.screen.find_children("*", "Button", true, false):
		if button.text == text and not button.disabled:
			button.pressed.emit()
			return
	check(false, "Missing " + text)


func _open(game: String, court: StringName, flow: Variant) -> void:
	registry._limit.forget(owner)
	check(flow.open(court), "Open " + game)
	if game == NetMatchLobby.BASKETBALL:
		flow.versus.open(court)
	var menu := flow.screen as VersusModeMenu
	(menu.get_node("%Matches") as Button).pressed.emit()
	check(controller.screen != null and controller.screen.game == game, "Shared entry " + game)
	var center := controller.screen._center
	MobilePlatform.apply_full_rect_safe_area(center, {"top": 12, "bottom": 8, "left": 20, "right": 10})
	await ticks(3)
	check(center.get_global_rect().encloses(controller.screen._rows.get_global_rect()), "Fits safe area " + game)
	controller.screen._apply_viewport_safe_area()
	check(controller.screen._rows.size.y <= 340 and controller.screen._rows.size.x <= 610, "Fits viewport " + game)


func _sport(game: String, court: StringName, at: Vector2, level: StringName, flow: Variant) -> void:
	shell.gameplay.player.global_position = at
	rival.player.position = at
	var peer: int = rival.net.api.get_unique_id()
	check(await NetTestSupport.walk_on_server(self, server, host, at, level), "Host position " + game)
	check(await NetTestSupport.walk_on_server(self, server, peer, at, level), "Opponent position " + game)
	if game != NetMatchLobby.PP:
		await _private(game, court, flow)
	if game != NetMatchLobby.BASKETBALL:
		await _ranked(game, court, flow)


func _start(other: Dictionary, flow: Variant) -> void:
	if controller.screen.state.local:
		check(controller.screen.state.ready == [false, false], "Nobody is ready by coming to the court")
		controller.request(A.START)
		_wire(other).request(A.READY, "", 1)
		check(await _wait(func() -> bool: return controller.screen.state.ready == [false, true]), "Opponent ready")
		controller.request(A.START)
		await ticks(6)
		check(registry.match_of(host).round_id == 0, "A court game needs both ready")
		_press("Sẵn sàng")
		check(await _wait(func() -> bool: return controller.screen.state.ready == [true, true]), "Two ready")
	else:
		check(controller.screen.state.ready == [false, true], "A private guest is ready on arrival")
	_press("Bắt đầu")
	check(await _wait(func() -> bool: return controller.screen == null and flow.screen != null), "Handoff to game")


func _private(game: String, court: StringName, flow: Variant) -> void:
	await _open(game, court, flow)
	if game == NetMatchLobby.BASKETBALL:
		var messages := record(controller.notice)
		server.match_hub.paused = true
		_press("Tạo phòng")
		check(await _wait(func() -> bool: return controller.screen._note.text.contains("bảo trì")), "Maintenance explains refusal")
		check(registry.match_of(host) == null and messages.is_empty(), "No maintenance reservation")
		server.match_hub.paused = false
	_press("Tạo phòng")
	check(await _wait(func() -> bool: return not controller.screen.state.is_empty()), "Private " + game)
	var t := registry.match_of(host)
	var guest_peer: int = guest.net.api.get_unique_id()
	var account := server.login.account_of(guest_peer)
	registry._limit.forget(account)
	# Each sport is independent. Four invitations in quick succession hit the per-host burst limit.
	registry._invites.forget(owner)
	var incoming := record(_wire(guest).received)
	controller.request(A.INVITE, "", account)
	check(await _wait(func() -> bool: return not incoming.is_empty()), "Friend invitation")
	check(incoming[0][1].game == game and incoming[0][1].code == t.code, "Correct sport on invite")
	var observations := record(_court(rival, game).snapshot_received)
	var refusals := record(_court(rival, game).refused)
	_court(rival, game).open(court, &"friend_1v1")
	check(await _wait(func() -> bool: return not refusals.is_empty()), "Private court cannot be taken by local lobby")
	if game == NetMatchLobby.FOOTBALL:
		_press("Chơi với máy trong lúc chờ")
		check(flow.screen is FootballVersusScreen and not flow.is_online_match(), "Football warm-up while waiting")
	_wire(guest).request(A.ACCEPT, t.code)
	check(await _wait(func() -> bool: return _state().get("names", []).size() == 2), "Joined from remote room")
	if game == NetMatchLobby.FOOTBALL:
		check(not flow.is_open(), "A guest arriving closes the warm-up")
	var snapshots := record(_court(guest, game).snapshot_received)
	var starts := record(_court(guest, game).started)
	var count := server.accounts.match_count()
	await _start(guest, flow)
	check(await _wait(func() -> bool: return not snapshots.is_empty() and not starts.is_empty()), "Remote court snapshots")
	check(starts[0][0].paired and not starts[0][0].rated and starts[0][0].seat == 1, "Private guest seat")
	check(observations.is_empty() and guest.net.room_code != shell.net.room_code, "No spectator or room switch")
	if game == NetMatchLobby.POOL:
		guest.net.disconnect_from_server()
		check(await _wait(func() -> bool: return t.peers[1] == 0), "Held pool seat")
		guest = await _client("Rejoined", "Ngọc Anh", true)
		check(await _wait(func() -> bool: return t.peers[1] == guest.net.api.get_unique_id()), "Rejoin from new room")
		var pool := t.pair.simulation as PoolServerMatch
		pool.game.forfeit(1)
		check(await _wait(func() -> bool: return flow.screen is PoolResult), "Private pool result")
		(flow.screen.get_node("%Rematch") as Button).pressed.emit()
		_wire(guest).request(A.REMATCH)
		check(await _wait(func() -> bool: return flow.screen is PoolScreen and t.first == 1), "Rematch changes breaker")
		check(t.pair.simulation.game.turn == 1, "Guest breaks")
		count += 1
	await _silence(game, t)
	_court(guest, game).leave()
	check(await _wait(func() -> bool: return flow.screen is VersusResult), "Friendly result " + game)
	check_eq(server.accounts.match_count(), count + 1, "Saved once " + game)
	check_eq(server.accounts.rating_rank(owner, game), 0, "No friendly Elo " + game)
	check((flow.screen.get_node("%Rematch") as Button).disabled, "Opponent left")
	flow.close()
	await ticks(5)


## The guest sends keys once and then nothing, on a connection that stays open: its seat is held as if it had dropped,
## but not at the pool table, where a player may think for as long as the shot clock lets it.
func _silence(game: String, t: ServerMatchLobbies.Table) -> void:
	var peer: int = guest.net.api.get_unique_id()
	_court(guest, game).send_input(1, 0, PackedInt32Array([0]))
	check(await _wait(func() -> bool: return server.match_hub._quiet.has(peer) or game == NetMatchLobby.POOL), "The guest plays " + game)
	await ticks(ServerMatchHub.SILENT_TICKS + 30)
	if game == NetMatchLobby.POOL:
		check(t.peers[1] == peer and guest.net.is_online(), "Nobody hurries a pool player")
		return
	check(t.peers == [host, 0] and not t.ended, "The silent guest's seat is held in " + game)
	check(await _wait(func() -> bool: return not guest.net.is_online()), "and its connection is closed")
	guest = await _client("Back " + game, "Ngọc Anh", true)
	check(await _wait(func() -> bool: return t.peers[1] == guest.net.api.get_unique_id()), "It gets the seat back")
	await ticks(ServerMatchHub.SILENT_TICKS + 30)
	check(t.peers[1] != 0, "and may take its time to load the game")


func _ranked(game: String, court: StringName, flow: Variant) -> void:
	await _open(game, court, flow)
	var other := _wire(rival)
	var guest_id := server.login.account_of(rival.net.api.get_unique_id())
	registry._limit.forget(guest_id)
	_press("Xếp hạng")
	check(await _wait(func() -> bool: return controller.screen.state.get("rated", false)), "Ranked " + game)
	var t := registry.match_of(host)
	controller.request(A.ROTATE)
	controller.request(A.INVITE, "", guest_id)
	other.request(A.JOIN, "")
	await ticks(6)
	check(t.code.is_empty() and t.invitations.is_empty() and t.peers.size() == 1, "No private entry to ranked")
	other.request(A.CREATE, String(court), 0, game)
	await ticks(6)
	check(t.peers.size() == 1 and registry.match_of(rival.net.api.get_unique_id()) == null, "Ranked excludes private play")
	other.request(A.RANKED, String(court), 0, game)
	check(await _wait(func() -> bool: return controller.screen.state.names.size() == 2), "Same-court ranked")
	var count := server.accounts.match_count()
	await _start(rival, flow)
	if game == NetMatchLobby.PP:
		var rival_peer: int = rival.net.api.get_unique_id()
		t.play.countdown = 1000
		other.move(t.round_id, 1, 0, 0)
		await ticks(ServerMatchHub.SILENT_TICKS + 30)
		check(t.peers[1] == rival_peer, "Nobody sends keys during the countdown")
		t.play.countdown = 1
		await ticks(ServerMatchHub.SILENT_TICKS + 30)
		check(t.peers == [host, 0] and t.play.away[1] > 0, "A silent table tennis player's seat is held")
		check(await _wait(func() -> bool: return not rival.net.is_online()), "and its connection is closed")
		rival = await _client("LocalBack", "Quang Minh", false)
		rival.player.position = shell.gameplay.player.global_position
		rival.net.set_level(FLOOR)
		check(await _wait(func() -> bool: return t.peers[1] == rival.net.api.get_unique_id()), "It gets the seat back")
		other = _wire(rival)
	other.request(A.LEAVE)
	check(await _wait(func() -> bool: return flow.screen is VersusResult), "Ranked result " + game)
	check_eq(server.accounts.match_count(), count + 1, "Saved one rated match")
	check_eq(server.accounts.rating(owner, game, 1200), 1216, "Winner Elo " + game)
	check_eq(server.accounts.rating(guest_id, game, 1200), 1184, "Loser Elo " + game)
	check((flow.screen.get_node("%EloColumn") as Control).visible and (flow.screen.get_node("%EloAfter") as Label).text == "1216", "Result shows Elo")
	check_eq((flow.screen.get_node("%EloBefore") as Label).text, "1200", "Shows Elo before")
	await ticks(3)
	var card := flow.screen.get_node("Center/Card") as Control
	check(card.size.x <= 640 and card.size.y <= 360, "Ranked card fits " + game)
	flow.close()
	await ticks(4)
	await _open(game, court, flow)
	_press("BXH Elo")
	check(await _wait(func() -> bool: return controller.screen._board), "Leaderboard " + game)
	check(controller.screen._rows.get_child_count() >= 6, "Two standings plus own position")
	_press("Quay lại")
	_press("Quay lại")
	flow.close()
	await ticks(5)
	if game == NetMatchLobby.PP:
		await _repeat_and_failure(court, flow, guest_id)


func _state() -> Dictionary:
	return controller.screen.state if controller.screen != null else {}


func _tab(hidden: bool) -> void:
	shell.net.tab_hidden.emit(hidden)


## PX-26: the host sends the link, hides the tab for five minutes and then loses the connection; the friend comes by the
## link meanwhile, the host is back in the seat without a click, and the two play.
func _host_away(court: StringName) -> void:
	registry._limit.forget(owner)
	await _open(NetMatchLobby.PP, court, shell.minigames.pingpong)
	check(not shell.net.hold_hidden, "Without a table a hidden tab leaves after a minute")
	_press("Tạo phòng")
	check(await _wait(func() -> bool: return not _state().is_empty()), "A table waits for a friend")
	var t := registry.match_of(host)
	var code := t.code
	check(shell.net.hold_hidden and NetClient.hidden_too_long(599.0, true) == false and NetClient.hidden_too_long(601.0, true),
			"A hidden tab with a table stays connected ten minutes")
	check(controller.screen._note.text.contains("sang tab khác"), "The host is told that leaving the tab is fine")
	check_eq(int(_state().seconds), ServerMatchLobbies.HOLD, "The table waits ten minutes")
	now += 200
	_tab(true)
	check(await _wait(func() -> bool: return t.away[0]), "The hidden tab is told to the server")
	check_eq(t.expires, now + ServerMatchLobbies.HOLD, "and the table's time starts anew")
	check(registry.at(t.game, t.room, t.court) == null, "The others of the room may use the court meanwhile")
	now += 300
	var told := record(_wire(guest).received)
	registry._limit.forget(server.login.account_of(guest.net.api.get_unique_id()))
	_wire(guest).request(A.JOIN, code)
	check(await _wait(func() -> bool: return t.peers.size() == 2 and not told.is_empty()), "Five minutes later the friend's link still leads to the table")
	check(told[-1][0] == &"lobby" and told[-1][1].away == [true, false] and not told[-1][1].resumed, "which says that the host is away")
	shell.net.drop()
	check(await _wait(func() -> bool: return t.peers[0] == 0), "The host's connection is lost")
	check(registry.held(owner) and t.expires == now + 300 and registry._tables.has(t), "The seat stays held, for the rest of the ten minutes")
	_wire(guest).request(A.START)
	check(await _wait(func() -> bool: return registry.match_of(shell.net.api.get_unique_id() if shell.net.api != null else 0) == t), "The host's new connection gets the seat back")
	check(await _wait(func() -> bool: return _state().get("names", []).size() == 2), "and its page opens by itself")
	host = shell.net.api.get_unique_id()
	check(_state().away == [false, false] and _state().ready[1] and _state().code == code, "with the friend there, ready (%s)" % _state())
	check(t.round_id == 0, "Nothing started without the host")
	check(server.accounts.match_count() > 0 and registry._tables.filter(func(row: ServerMatchLobbies.Table) -> bool: return owner in row.ids).size() == 1, "One table per person")
	# The friend's connection drops too: the same hold for its seat, and the host can still put it out.
	guest.net.disconnect_from_server()
	check(await _wait(func() -> bool: return _state().away == [false, true]), "The friend's seat is held as well")
	check(controller.screen._note.text.contains("Đang chờ Ngọc Anh quay lại"), "and the host reads who is awaited")
	guest = await _client("Rejoined2", "Ngọc Anh", true)
	check(await _wait(func() -> bool: return _state().away == [false, false] and _state().ready[1]), "The friend is back in it")
	_press("Bắt đầu")
	check(await _wait(func() -> bool: return shell.minigames.pingpong.is_online_match()), "The two play")
	check(not shell.net.hold_hidden, "A match has its own rules for a hidden tab")
	shell.minigames.pingpong.close()
	check(await _wait(func() -> bool: return registry._tables.is_empty()), "The table is gone after the match")
	check(await NetTestSupport.walk_on_server(self, server, host, shell.gameplay.player.global_position, FLOOR), "The host is at the table again")


## PX-26: the shell comes by a link while the host is away, plays the computer, and is brought back when the host is.
func _guest_waits(court: StringName) -> void:
	var wire := _wire(rival)
	var peer: int = rival.net.api.get_unique_id()
	registry._limit.forget(server.login.account_of(peer))
	wire.request(A.CREATE, String(court), 0, NetMatchLobby.PP)
	check(await _wait(func() -> bool: return registry.match_of(peer) != null), "Another player's table")
	var t := registry.match_of(peer)
	wire.request(A.AWAY, "", 1)
	registry._limit.forget(owner)
	shell._match_link = t.code
	check(await _wait(func() -> bool: return _state().get("names", []).size() == 2), "The link takes the seat")
	check(shell._match_link.is_empty(), "and is done")
	check_eq(controller.screen._note.text, "Đang chờ Quang Minh quay lại. Phòng vẫn giữ chỗ.", "The page says who is awaited")
	_press("Chơi với máy trong lúc chờ")
	check(await _wait(func() -> bool: return shell.minigames.pingpong.screen is PingpongScreen and not t.ready[1]), "A game against the computer meanwhile, not ready")
	check(controller.screen == null and shell.net.hold_hidden and not shell.minigames.pingpong.is_online_match(), "with the seat kept")
	wire.request(A.START)
	await ticks(6)
	check(t.round_id == 0, "The match does not start without the player")
	wire.request(A.AWAY, "", 0)
	check(await _wait(func() -> bool: return controller.screen != null and t.ready[1]), "The host is back: so is the page, and the player is ready")
	check(shell.minigames.pingpong.screen == null and _state().away == [false, false], "The game against the computer is over")
	wire.request(A.START)
	check(await _wait(func() -> bool: return shell.minigames.pingpong.is_online_match()), "The two play")
	wire.request(A.LEAVE)
	check(await _wait(func() -> bool: return shell.minigames.pingpong.screen is VersusResult), "to the end")
	shell.minigames.pingpong.close()
	await ticks(5)


## PX-31: a notice board read in a room gets this week's boards from the real server.
func _news_boards() -> void:
	shell.news._on_read(null)
	check(shell.news_view.visible and shell.news.lines()[0].text == NewsWiring.WAITING, "The news opens at once and waits for the records")
	check(await _wait(func() -> bool: return shell.news.lines().all(func(line: Dictionary) -> bool: return line.text != NewsWiring.WAITING)), "Both records arrive")
	check_eq(shell.news.lines()[0], {"title": "Ném bóng tuần này", "text": NewsWiring.EMPTY}, "Nobody has played: the board says so")
	shell.news_view.close()
	check(shell.gameplay.modes.is_exploring(), "and gives the controls back")


## PX-28: a host nobody has come to yet plays the computer; what changes at the empty table leaves that game alone, and
## a guest who comes ends it with a word and no loss.
func _host_plays_on(court: StringName) -> void:
	registry._limit.forget(owner)
	controller.open(NetMatchLobby.PP, court)
	controller.screen.requested.emit(A.CREATE, String(court), 0)
	check(await _wait(func() -> bool: return not _state().is_empty()), "A table with nobody at it yet")
	var t := registry.match_of(shell.net.api.get_unique_id())
	var said := record(controller.notice)
	_press("Chơi với máy trong lúc chờ")
	check(await _wait(func() -> bool: return shell.minigames.pingpong.screen is PingpongScreen), "The host plays the computer while waiting")
	check(said.any(func(entry: Array) -> bool: return entry[0] == MatchLobbyWiring.MEANWHILE), "and reads that the room stays open")
	registry._lobby(t)
	await ticks(10)
	check(shell.minigames.pingpong.screen is PingpongScreen and controller.screen == null, "News of the empty table does not end the game")
	var finished := record(shell.minigames.pingpong.match_finished)
	var peer: int = rival.net.api.get_unique_id()
	registry._limit.forget(server.login.account_of(peer))
	_wire(rival).request(A.JOIN, t.code)
	check(await _wait(func() -> bool: return _state().get("names", []).size() == 2), "A guest comes: the page is back with both")
	check(shell.minigames.pingpong.screen == null and finished.is_empty(), "The game against the computer ends without a result")
	check(said.any(func(entry: Array) -> bool: return entry[0] == MatchLobbyWiring.ARRIVED % "Quang Minh"), "and the host reads why (%s)" % [said])
	check(_state().ready[1] and t.round_id == 0, "The match waits for the host's Bắt đầu")
	registry._limit.forget(owner)
	_press("Rời phòng")
	check(await _wait(func() -> bool: return registry._tables.is_empty() and controller.screen == null), "The table is closed again")
	if shell.minigames.pingpong.is_open():
		shell.minigames.pingpong.close()
	await ticks(5)


## PX-26: a link that came too late says whose room it was, not that a code is wrong; a wrong code still does.
func _link_gone(court: StringName) -> void:
	var wire := _wire(rival)
	var peer: int = rival.net.api.get_unique_id()
	registry._limit.forget(server.login.account_of(peer))
	wire.request(A.CREATE, String(court), 0, NetMatchLobby.PP)
	check(await _wait(func() -> bool: return registry.match_of(peer) != null), "One more table")
	var code := registry.match_of(peer).code
	now += ServerMatchLobbies.HOLD
	check(await _wait(func() -> bool: return registry.match_of(peer) == null), "Nobody came in ten minutes: it closes")
	var card := shell.return_card
	registry._limit.forget(owner)
	shell._match_link = code
	check(await _wait(func() -> bool: return card.visible), "The old link gets a card on the campus")
	check(controller.screen == null and shell.gameplay.modes.is_exploring(), "not an error page")
	check_eq(card.text(), "Phòng bóng bàn của Quang Minh đã đóng", "that says whose room it was")
	registry._limit.forget(owner)
	card.dismiss()
	var blocked := registry.blocked
	registry.blocked = func(_a: int, _b: int) -> bool: return true
	shell._match_link = code
	check(await _wait(func() -> bool: return controller.screen != null and controller.screen._note.text == ServerMatchLobbies.EXPIRED), "Between two who blocked each other only that it is over")
	registry.blocked = blocked
	_press("Quay lại")
	now += ServerMatchLobbies.REMEMBER
	registry._limit.forget(owner)
	shell._match_link = code
	check(await _wait(func() -> bool: return controller.screen != null and controller.screen._note.text == ServerMatchLobbies.EXPIRED), "and after a day nobody is named")
	_press("Quay lại")
	await ticks(2)


func _repeat_and_failure(court: StringName, flow: PingpongWiring, guest_id: int) -> void:
	var game := NetMatchLobby.PP
	var other := _wire(rival)
	var before := server.accounts.match_count()
	for fail in [false, true]:
		await _open(game, court, flow)
		registry._limit.forget(guest_id)
		_press("Xếp hạng")
		check(await _wait(func() -> bool: return registry.match_of(host) != null), "Another ranked match")
		other.request(A.RANKED, String(court), 0, game)
		check(await _wait(func() -> bool: return controller.screen.state.get("names", []).size() == 2), "Same opponent")
		await _start(rival, flow)
		var drl := server.accounts.drl_sum(owner)
		if fail:
			expect_error("SQL error: test")
			check(server.accounts._exec("CREATE TRIGGER refuse BEFORE INSERT ON match_players WHEN NEW.seat = 1 BEGIN SELECT RAISE(ABORT, 'test'); END"), "Simulate a failed second row")
		other.request(A.LEAVE)
		check(await _wait(func() -> bool: return flow.screen is VersusResult), "Repeat result")
		if fail:
			server.accounts._exec("DROP TRIGGER refuse")
			check_eq(server.accounts.drl_sum(owner), drl, "No payment on rollback")
			check_eq((flow.screen.get_node("%Unrated") as Label).text, VersusResult.UNSAVED, "Failure explained")
		check_eq(server.accounts.match_count(), before + 1, "Only successful write counted")
		check_eq(server.accounts.rating(owner, game, 1200), 1223, "K=16 on rematch, atomic rollback")
		check_eq(server.accounts.rating(guest_id, game, 1200), 1177, "Opponent Elo updated only once")
		check_eq(server.accounts.rating(owner, NetMatchLobby.POOL, 1200), 1216, "Other sports untouched")
		flow.close()
		await ticks(4)
