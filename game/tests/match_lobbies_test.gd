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
	await _sport(NetMatchLobby.BADMINTON, &"loc_badminton_court_1", Vector2(-2081, -1992), &"", shell.minigames.badminton)
	shell.level_host.enter(FLOOR, &"stair_3")
	rival.player.position = (load("res://data/net/shared_levels.tres") as SharedLevels).entry(FLOOR)
	rival.net.set_level(FLOOR)
	await ticks(6)
	await _sport(NetMatchLobby.POOL, &"loc_pool_toa_a_1", Vector2(272, 604), FLOOR, shell.minigames.pool)
	var table := &"loc_pingpong_toa_a_1"
	await _sport(NetMatchLobby.PP, table, PingpongScoreGame.PLACES.areas[table].get_center(), FLOOR, shell.minigames.pingpong)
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
	menu.close_offer()
	(menu.get_node("%Friend1v1" if game == NetMatchLobby.PP else "Matches") as Button).pressed.emit()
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
	var incoming := record(_wire(guest).received)
	controller.request(A.INVITE, "", account)
	check(await _wait(func() -> bool: return not incoming.is_empty()), "Friend invitation")
	check(incoming[0][1].game == game and incoming[0][1].code == t.code, "Correct sport on invite")
	var observations := record(_court(rival, game).snapshot_received)
	var refusals := record(_court(rival, game).refused)
	_court(rival, game).open(court, &"friend_1v1")
	check(await _wait(func() -> bool: return not refusals.is_empty()), "Private court cannot be taken by local lobby")
	_wire(guest).request(A.ACCEPT, t.code)
	check(await _wait(func() -> bool: return controller.screen.state.names.size() == 2), "Joined from remote room")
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
	_court(guest, game).leave()
	check(await _wait(func() -> bool: return flow.screen is VersusResult), "Friendly result " + game)
	check_eq(server.accounts.match_count(), count + 1, "Saved once " + game)
	check_eq(server.accounts.rating_rank(owner, game), 0, "No friendly Elo " + game)
	check((flow.screen.get_node("%Rematch") as Button).disabled, "Opponent left")
	flow.close()
	await ticks(5)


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
