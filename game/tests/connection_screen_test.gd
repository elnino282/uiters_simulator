extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/connection_screen_test.gd
## Audit 2026-11-24: the ConnectionScreen (texts, Thử lại, Xem thử trường, the waiting state) and the shell flow
## against a closed port and a real server. An unreachable server holds the controls and offers both ways on; Thử lại
## reaches the login screen; a lost connection asks again; Xem thử trường lets the player walk, with "Ngoại tuyến" where
## the room would show. Leaving the page frees the account at once. A ban that ends the session ends at the login screen,
## which says why (OPS-02). A connection lost on Tòa C floor 2 is picked up on that floor, where the player stood.
## A connection lost mid Ném bóng round pauses the round, and its open round is the new connection's once picked up; a
## match against the computer pauses too (NET-06).

const SCREEN := "res://scenes/ui/connection_screen.tscn"
const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_connection_settings.cfg"
## Nothing listens here. Windows may wait for the WebSocket handshake timeout.
const DEAD_URL := "ws://127.0.0.1:9"
const DEAD_TIMEOUT := NetClient.CONNECT_TIMEOUT + NetTestSupport.TIMEOUT
const SAFE := Rect2(8, 8, 624, 344)
## The accounts of the servers that take over from each other in _test_resume.
const RESUME_DB := "user://test_connection_resume.db"
const FLOOR_2 := &"level_toa_c_f2"
const COURT := &"loc_basketball_court_1"
const COURT_AT := Vector2(478, -1886)


func run_tests() -> void:
	await _test_view()
	await _test_retry_and_lost()
	await _test_resume()
	await _test_resume_private()
	await _test_resume_banned()
	await _test_resume_indoors()
	await _test_page_left()
	await _test_lost_mid_round()
	await _test_offline()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _wait(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)


func _mount_game(url: String) -> GameShell:
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.net.server_url = url
	root.add_child(game)
	current_scene = game
	return game


func _start(url: String) -> GameShell:
	var game := _mount_game(url)
	await ticks(3)
	return game


func _test_view() -> void:
	var ui := Control.new()
	ui.size = Vector2(640, 360)
	root.add_child(ui)
	var screen := (load(SCREEN) as PackedScene).instantiate() as ConnectionScreen
	ui.add_child(screen)
	await ticks(2)
	check(not screen.visible, "Starts hidden")
	var retries := record(screen.retry_requested)
	var offlines := record(screen.offline_requested)
	var retry := screen.get_node("%Retry") as Button
	var offline := screen.get_node("%Offline") as Button
	screen.open(NetClient.FAILED_TEXT)
	await ticks(2)
	check(screen.visible and screen.title_text() == NetClient.FAILED_TEXT, "Opens under what went wrong")
	var card := (screen.get_node("Card") as Control).get_global_rect()
	check(SAFE.encloses(card) and card.position == card.position.round(), "The card is inside the safe margin on whole pixels (%s)" % card)
	check_eq(card.size.x, 300.0, "The body wraps inside the card, which keeps its width")
	check((screen.get_node("%Body") as Label).get_line_count() <= 3, "The explanation is three rows at most")
	check(retry.has_focus(), "Thử lại has the keyboard")
	for button: Button in [retry, offline]:
		check(text_width(button.text, true) <= button.size.x - 16.0, "The label fits its button: " + button.text)
	check(text_width(NetClient.FAILED_TEXT, true) <= 272.0 and text_width(NetClient.LOST_TEXT, true) <= 272.0, "Both titles fit one row")
	retry.pressed.emit()
	check_eq(retries.size(), 1, "Thử lại asks once")
	check(retry.disabled and offline.disabled and screen.status_text() == ConnectionScreen.WAITING, "and the buttons wait while it connects")
	screen.open(NetClient.LOST_TEXT)
	check(screen.title_text() == NetClient.LOST_TEXT and not retry.disabled and screen.status_text() == "", "Opening again shows the new reason and frees the buttons")
	# A build older than the server (PD-082): the page is loaded again, an installed app downloads the new build.
	for app: bool in [false, true]:
		screen.app_update = app
		screen.open(NetClient.OUTDATED_TEXT, true, true)
		await ticks(2)
		var wanted := ConnectionScreen.UPDATE if app else ConnectionScreen.RELOAD
		check(retry.text == wanted and text_width(wanted, true) <= retry.size.x - 16.0, "An old build's button fits: " + wanted)
		check((screen.get_node("%Body") as Label).text == (ConnectionScreen.UPDATE_BODY if app else ConnectionScreen.RELOAD_BODY)
				and (screen.get_node("%Body") as Label).get_line_count() <= 3, "and its explanation is three rows at most: " + wanted)
		check(text_width(NetClient.OUTDATED_TEXT, true) <= 272.0, "under a title of one row")
	screen.app_update = false
	screen.open(NetClient.LOST_TEXT)
	offline.pressed.emit()
	check_eq(offlines.size(), 1, "Xem thử trường asks once")
	screen.close()
	check(not screen.visible and not retry.has_focus(), "Closing hides it and drops the focus")
	ui.free()


func _test_retry_and_lost() -> void:
	TouchSettings.set_mode(LocalSettings.new(TEST_SETTINGS), TouchSettings.Mode.ON)
	# A refused local connection can already be on the error card after one tick.
	var game := _mount_game(DEAD_URL)
	var screen := game.connection_screen
	var modes := game.gameplay.modes
	check(screen.visible and (screen.get_node("Startup") as Label).text == ConnectionScreen.WAITING
			and (screen.get_node("Startup") as Label).is_visible_in_tree(), "The first frame shows the connection status")
	check_eq((screen.get_node("Overlay") as ColorRect).color.a, 1.0, "The first frame covers the campus")
	check(not game.touch_hud.visible and not game.gameplay.player.controls_enabled, "Touch controls stay off before login")
	var error_card := screen.get_node("Card") as Control
	check(await NetTestSupport.wait_until(self, error_card.is_visible_in_tree, DEAD_TIMEOUT),
			"An unreachable server opens the screen")
	check_eq(screen.title_text(), NetClient.FAILED_TEXT, "It says the server could not be reached")
	check(not (screen.get_node("Startup") as Label).visible, "The error replaces the startup status")
	check(modes.current() == ModeController.Mode.MENU and not game.gameplay.player.controls_enabled, "It holds the controls")
	check(not game.toast.visible, "No short notice stands in for it")
	var server := NetTestSupport.start_server(self)
	game.net.server_url = NetTestSupport.url(server)
	(screen.get_node("%Retry") as Button).pressed.emit()
	check(await _wait(func() -> bool: return game.login_screen.visible), "Thử lại reaches the login screen")
	check(not screen.visible and modes.current() == ModeController.Mode.MENU, "The screen is gone and the login screen holds the controls")
	check(await NetTestSupport.login_shell(self, game, "Minh Khoa"), "The player logs in")
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	check(await _wait(func() -> bool: return modes.is_exploring() and game.room_panel.visible), "and joins a room")
	server.stop()
	check(await _wait(func() -> bool: return screen.visible), "A lost connection opens the screen again")
	check_eq(screen.title_text(), NetClient.LOST_TEXT, "It says the connection was lost")
	check(modes.current() == ModeController.Mode.MENU and not game.room_panel.visible, "The player stops and the room is gone")
	(screen.get_node("%Offline") as Button).pressed.emit()
	await ticks(2)
	check(not screen.visible and modes.is_exploring(), "Xem thử trường gives the controls back")
	check((game.room_panel.get_node("%RoomTitle") as Label).text == RoomPanel.OFFLINE_TITLE, "The room's place says Ngoại tuyến")
	game.queue_free()
	server.free()
	await ticks(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


## A server on `port` that keeps its accounts in a file, so that a second one can take over from it.
func _server(port: int, dev_login: bool = true) -> NetServer:
	var server := (load("res://scenes/net/server_main.tscn") as PackedScene).instantiate() as NetServer
	server.start_on_ready = false
	server.port = port
	server.dev_login = dev_login
	server.db_path = RESUME_DB
	root.add_child(server)
	server.start()
	return server


## A lost connection is picked up without asking: connect again, log in again, join the same room again.
func _test_resume() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RESUME_DB))
	var port := 20000 + randi() % 20000
	var server := _server(port)
	var game := await _start("ws://127.0.0.1:%d" % port)
	var screen := game.connection_screen
	var modes := game.gameplay.modes
	check(await NetTestSupport.login_shell(self, game, "Minh Khoa"), "The player logs in")
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	check(await _wait(func() -> bool: return modes.is_exploring() and game.room_panel.visible), "and joins the shared room")
	check(game.net.can_resume(), "The session can be picked up from here")
	var logins := record(game.login_screen.visibility_changed)
	var rooms := record(game.room_screen.visibility_changed)
	server.stop()
	server.free()
	check(await _wait(func() -> bool: return screen.visible), "A lost connection opens the screen")
	check(screen.title_text() == NetClient.LOST_TEXT and screen.status_text() == ConnectionScreen.RECONNECT_IN % [1, 1, ConnectionWiring.RETRY_DELAYS.size()],
			"It says when the game connects again (%s)" % screen.status_text())
	check((screen.get_node("%Retry") as Button).disabled and not (screen.get_node("%Offline") as Button).disabled, "Thử lại waits; Xem thử trường stays open")
	check(game.connection.is_resuming() and modes.current() == ModeController.Mode.MENU, "The player stands still meanwhile")
	server = _server(port)
	check(await _wait(func() -> bool: return game.room_panel.visible and not screen.visible), "The server is back: the player is in the room again")
	check(modes.is_exploring() and game.gameplay.player.controls_enabled and not game.connection.is_resuming(), "with the controls")
	check(logins.is_empty() and rooms.is_empty(), "without the login screen or the room screen")
	check_eq(server.members(RoomRules.PUBLIC_CODE).size(), 1, "The server has the player in the shared room")
	check_eq(str(server.accounts.player(server.login.account_of(game.net.api.get_unique_id())).name), "Minh Khoa", "as the same account")

	# The session cannot log in again (here: a server without dev login): the login screen takes over.
	server.stop()
	server.free()
	check(await _wait(func() -> bool: return screen.visible and game.connection.is_resuming()), "Lost again: picking it up starts again")
	server = _server(port, false)
	check(await _wait(func() -> bool: return game.login_screen.visible), "A login the server refuses ends at the login screen")
	check(not screen.visible and not game.connection.is_resuming() and modes.current() == ModeController.Mode.MENU, "which holds the controls; the connection screen is gone")

	# Nobody answers: after the last attempt the screen offers Thử lại again (shorter delays than the two minutes).
	server.stop()
	server.free()
	game.queue_free()
	await ticks(2)
	server = _server(port)
	game = await _start("ws://127.0.0.1:%d" % port)
	game.connection.delays = [0.5, 0.5, 0.5, 0.5]
	screen = game.connection_screen
	check(await NetTestSupport.login_shell(self, game, "Minh Khoa"), "A new session logs in")
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	check(await _wait(func() -> bool: return game.room_panel.visible), "and joins")
	server.stop()
	server.free()
	check(await _wait(func() -> bool: return screen.visible and game.connection.is_resuming()), "The server goes away for good")
	# Wait on real wall clock (and tick frames) so Windows loopback TCP refusals finish all RETRY_DELAYS.
	var retry_seconds := NetTestSupport.TIMEOUT
	for delay: float in game.connection.delays:
		retry_seconds += delay + NetClient.CONNECT_TIMEOUT
	var deadline := Time.get_ticks_msec() + int(retry_seconds * 1000.0)
	while game.connection.is_resuming() and Time.get_ticks_msec() < deadline:
		await ticks(1)
	check(not game.connection.is_resuming() and screen.visible and screen.title_text() == NetClient.FAILED_TEXT, "After the last attempt the screen says the server cannot be reached")
	check(not (screen.get_node("%Retry") as Button).disabled, "and Thử lại is the player's again")
	server = _server(port)
	logins = record(game.login_screen.visibility_changed)
	rooms = record(game.room_screen.visibility_changed)
	(screen.get_node("%Retry") as Button).pressed.emit()
	check(game.connection.is_resuming(), "Thử lại picks the session up (NET-08)")
	check(await _wait(func() -> bool: return game.room_panel.visible and not screen.visible and not game.connection.is_resuming()),
			"and the player is in the room again")
	check(logins.is_empty() and rooms.is_empty(), "without the login screen or the room screen")
	server.stop()
	server.free()
	check(await _wait(func() -> bool: return screen.visible and game.connection.is_resuming()), "Lost once more")
	(screen.get_node("%Offline") as Button).pressed.emit()
	await ticks(2)
	check(not game.net.can_resume() and game.gameplay.modes.is_exploring(), "Xem thử trường forgets the session")
	game.queue_free()
	await ticks(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RESUME_DB))


## The connection drops while the player is alone in a private room and the server stays up (seen on the live site
## 2026-12-02): the server keeps the emptied room a while (NetServer.empty_room_grace), so picking the connection up
## puts the player back in it. A room nobody came back to in time is closed; the room screen then says why.
func _test_resume_private() -> void:
	var server := NetTestSupport.start_server(self)
	var game := await _start(NetTestSupport.url(server))
	var screen := game.connection_screen
	check(await NetTestSupport.login_shell(self, game, "Minh Khoa"), "The player logs in")
	(game.room_screen.get_node("%Create") as Button).pressed.emit()
	check(await _wait(func() -> bool: return game.room_panel.visible and game.gameplay.modes.is_exploring()), "and makes a private room")
	var code := game.net.room_code
	check(RoomRules.is_private_code(code) and server.members(code).size() == 1, "and is alone in it (%s)" % code)
	var rooms := record(game.room_screen.visibility_changed)
	server.api.multiplayer_peer.disconnect_peer(game.net.api.get_unique_id())
	check(await _wait(func() -> bool: return screen.visible and server.members(code).is_empty()), "The connection drops; the server stays up")
	check(server.lobby.room(code) != null, "The server keeps the emptied private room")
	check(await _wait(func() -> bool: return game.room_panel.visible and not screen.visible), "The player is in a room again")
	check(game.net.room_code == code and server.members(code).size() == 1, "the same private room")
	check(rooms.is_empty(), "without the room screen")

	# The grace ends before the game connects again: the room is gone and the room screen says so.
	server.empty_room_grace = 0.5
	server.api.multiplayer_peer.disconnect_peer(game.net.api.get_unique_id())
	check(await _wait(func() -> bool: return game.room_screen.visible), "Too late: the room screen takes over")
	check(server.lobby.room(code) == null, "The room was closed after its grace")
	check_eq((game.room_screen.get_node("%Status") as Label).text, RoomRules.refusal_text(RoomRules.Refusal.NO_SUCH_ROOM),
			"The room screen says why")
	check(not screen.visible and not game.connection.is_resuming(), "The connection screen is gone")
	game.queue_free()
	server.free()
	await ticks(2)


## OPS-02: the owner bans a player who is in a room. The server's next ban check ends the connection; picking it up is
## refused, and the login screen says why.
func _test_resume_banned() -> void:
	var server := NetTestSupport.start_server(self)
	var game := await _start(NetTestSupport.url(server))
	check(await NetTestSupport.login_shell(self, game, "Minh Khoa"), "The player logs in")
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	check(await _wait(func() -> bool: return game.room_panel.visible and game.gameplay.modes.is_exploring()), "and joins the shared room")
	var account := server.login.account_of(game.net.api.get_unique_id())
	server.accounts.set_banned_until(account, int(Time.get_unix_time_from_system()) + 86400)
	server.moderation.uptime = func() -> float: return 1.0e9  # the next ban check is due now
	check(await _wait(func() -> bool: return game.login_screen.visible), "The ban check ends the connection; the login screen takes over")
	check_eq(game.login_screen.status_text(), LoginRules.refusal_text(LoginRules.Refusal.BANNED), "and says the account is banned")
	check(not game.connection_screen.visible and not game.connection.is_resuming(), "The connection screen is gone")
	game.queue_free()
	server.free()
	await ticks(2)


## The player leaves the page (Web) and the browser keeps it: the connection must not stay open, or the account is in the
## game until the browser lets go and a new page cannot log in. A page that comes back goes on where it was.
func _test_page_left() -> void:
	var server := NetTestSupport.start_server(self)
	var game := await _start(NetTestSupport.url(server))
	check(await NetTestSupport.login_shell(self, game, "Minh Khoa"), "The player logs in")
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	check(await _wait(func() -> bool: return game.room_panel.visible), "and joins the room")
	var account := server.login.account_of(game.net.api.get_unique_id())
	var left := record(server.peer_left)
	game.net.drop()
	check(await _wait(func() -> bool: return left.size() == 1), "Leaving the page closes the connection at once")
	check(server.members(RoomRules.PUBLIC_CODE).is_empty() and server.login.peer_of(account) == 0, "The account is free for another page")
	check(await _wait(func() -> bool: return game.room_panel.visible and server.login.peer_of(account) != 0 and not game.connection_screen.visible), "The page that comes back joins again by itself")
	game.queue_free()
	server.free()
	await ticks(2)


## NET-06: the connection drops mid Ném bóng round and the server stays up. The round pauses under the connection screen,
## so its clock stands; picked up again, the round is still on show and the server's open round is the new connection's.
## A match against the computer pauses as well: the computer cannot score while the player cannot play.
func _test_lost_mid_round() -> void:
	var server := NetTestSupport.start_server(self)
	var game := await _start(NetTestSupport.url(server))
	var screen := game.connection_screen
	check(await NetTestSupport.login_shell(self, game, "Minh Khoa"), "The player logs in")
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	check(await _wait(func() -> bool: return game.gameplay.modes.is_exploring() and game.room_panel.visible), "and joins the room")
	var peer := game.net.api.get_unique_id()
	var account := server.login.account_of(peer)
	var node := func() -> RemotePlayer: return server.lobby.room(RoomRules.PUBLIC_CODE).player_node(peer)
	check(await _wait(func() -> bool: return node.call() != null), "The server has the player")
	game.gameplay.player.global_position = COURT_AT
	(node.call() as RemotePlayer).net_position = COURT_AT
	await ticks(5)
	var basketball := game.minigames.basketball
	check(basketball.open(COURT), "The court menu opens")
	(basketball.screen.get_node("%PlayShootout") as Button).pressed.emit()
	check(await _wait(func() -> bool: return server.scores._rounds.has(account)), "Ném bóng opens a round on the server")
	var shootout := basketball.screen as ShootoutScreen
	shootout.rules.clock_started = true
	await ticks(10)
	check(shootout.rules.time_left < shootout.params.duration and not shootout.paused, "The round's clock runs")
	game.net.drop()
	check(await _wait(func() -> bool: return screen.visible), "The connection is lost")
	check(shootout.paused, "The round pauses under the connection screen")
	var left := shootout.rules.time_left
	await ticks(30)
	check_eq(shootout.rules.time_left, left, "and its clock stands")
	var back := func() -> bool:
		return not game.connection.is_resuming() and not screen.visible and server.members(RoomRules.PUBLIC_CODE).size() == 1
	check(await _wait(back), "The connection is picked up")
	check(basketball.screen == shootout and shootout.paused, "The round is still on show, paused")
	check_eq(server.scores.open_place(game.net.api.get_unique_id(), ShootoutRules.GAME_ID, ""), String(COURT),
			"and open on the server for the new connection")
	basketball.close()
	await ticks(2)
	check(basketball.open(COURT), "The court menu opens again")
	basketball.versus.mode = &"npc_1v1"
	basketball.versus._start_match()
	var versus := basketball.screen as VersusScreen
	await ticks(10)
	check(versus != null and not versus.paused, "A match against the computer plays")
	game.net.drop()
	check(await _wait(func() -> bool: return screen.visible), "The connection is lost again")
	check(versus.paused, "The match pauses: the computer does not score meanwhile")
	game.queue_free()
	server.free()
	await ticks(2)


## The connection drops while the player is upstairs in Tòa C and the server stays up (improvement review, item 20):
## picking it up puts the player back in the same room, still on floor 2 where they stood, and the server knows the
## floor and the spot (the first report after a level is taken as it is, NetServer._arriving), not the floor's entry.
func _test_resume_indoors() -> void:
	var server := NetTestSupport.start_server(self)
	var game := await _start(NetTestSupport.url(server))
	var screen := game.connection_screen
	check(await NetTestSupport.login_shell(self, game, "Minh Khoa"), "The player logs in")
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	check(await _wait(func() -> bool: return game.room_panel.visible and game.gameplay.modes.is_exploring()), "and joins the shared room")
	# The café door, then stair C: floor 2 at stair C, far from the floor's entry at stair A.
	var campus := game.level_host.facade()
	for door in campus.exits:
		if door.name == "ToaCCafeDoor":
			door.interact(campus.player)
	await through_door(game.scene_transition)
	var lobby := game.level_host.facade()
	for door in lobby.exits:
		if door.name == "StairC":
			door.interact(lobby.player)
	await through_door(game.scene_transition)
	var floor := game.level_host.facade()
	check(floor != null and floor.level_id == FLOOR_2 and game.net.level_id == FLOOR_2, "and climbs stair C to Tòa C floor 2")
	if floor == null or floor.level_id != FLOOR_2:
		game.queue_free()
		server.free()
		await ticks(2)
		return
	var spot := (floor.get_parent() as Node2D).to_local(floor.player.global_position)
	var entry := (load("res://data/net/shared_levels.tres") as SharedLevels).entry(FLOOR_2)
	var on_server := func() -> RemotePlayer:
		var room := server.lobby.room(RoomRules.PUBLIC_CODE)
		return room.player_node(game.net.api.get_unique_id()) if room != null and game.net.is_online() else null
	var stands_there := func() -> bool:
		var node: RemotePlayer = on_server.call()
		return node != null and node.level_id == FLOOR_2 and node.net_position.distance_to(spot) <= 2.0
	check(await _wait(stands_there), "The server has the player on floor 2 at stair C")
	check(spot.distance_to(entry) > 100.0, "which is not the floor's entry (%s, %s)" % [spot, entry])

	var rooms := record(game.room_screen.visibility_changed)
	var logins := record(game.login_screen.visibility_changed)
	server.api.multiplayer_peer.disconnect_peer(game.net.api.get_unique_id())
	check(await _wait(func() -> bool: return screen.visible), "The connection drops on floor 2; the server stays up")
	check(await _wait(func() -> bool: return game.room_panel.visible and not screen.visible), "The player is in a room again")
	check(game.net.room_code == RoomRules.PUBLIC_CODE and server.members(RoomRules.PUBLIC_CODE).size() == 1, "the same shared room")
	check(rooms.is_empty() and logins.is_empty(), "without the room screen or the login screen")
	var here := game.level_host.facade()
	check(here != null and here.level_id == FLOOR_2 and game.net.level_id == FLOOR_2, "still on floor 2, not back on the campus")
	check(here != null and (here.get_parent() as Node2D).to_local(here.player.global_position) == spot, "where the player stood")
	check(game.gameplay.modes.is_exploring() and game.gameplay.player.controls_enabled, "with the controls")
	check(await _wait(stands_there), "and the server has the player on floor 2 at that spot again, not at the entry")
	game.queue_free()
	server.free()
	await ticks(2)


func _test_offline() -> void:
	var game := await _start(DEAD_URL)
	var screen := game.connection_screen
	check(await NetTestSupport.wait_until(self, func() -> bool: return (screen.get_node("Card") as Control).is_visible_in_tree(),
			DEAD_TIMEOUT),
			"An unreachable server opens the screen")
	(screen.get_node("%Offline") as Button).pressed.emit()
	await ticks(2)
	check(not screen.visible and game.gameplay.modes.is_exploring() and game.gameplay.player.controls_enabled, "Xem thử trường lets the player walk")
	check(not game.net.is_online(), "without a server")
	var panel := game.room_panel
	# The open quest card has the corner first; folded to its chip, the room's place shows.
	var tracker := game.quest_hud as QuestHud
	if tracker.view != QuestHud.View.CARD:
		tracker.toggle()
	await ticks(1)
	check(not panel.visible, "While the quest card is open the corner is its own")
	tracker.toggle()
	await ticks(1)
	check(panel.visible and (panel.get_node("%RoomTitle") as Label).text == RoomPanel.OFFLINE_TITLE, "The room's place says Ngoại tuyến")
	check_eq((panel.get_node("%RoomCount") as Label).text, RoomPanel.OFFLINE_NOTE, "and that nothing is saved")
	check(not (panel.get_node("%CopyCode") as Button).visible, "with no code to copy")
	check(text_width(RoomPanel.OFFLINE_NOTE) <= 170.0, "The note fits the panel")
	check(game.quest_hud.visible and game.quest_hud.get_global_rect().position.y >= panel.get_global_rect().end.y, "The quest chip sits under it")
	check(not game.chat_panel.visible, "No chat without a room")
	# Entering an interior offline must keep NetClient offline instead of auto-reconnecting and popping ConnectionScreen.
	var campus := game.level_host.facade()
	for door in campus.exits:
		if door.name == "ToaADoor":
			door.interact(campus.player)
			break
	await through_door(game.scene_transition)
	check(game.level_host.facade() != null and game.level_host.facade().level_id == &"level_toa_a",
			"Entering Tòa A loads level_toa_a in offline mode")
	check(game.net.offline and not game.net.is_online() and not screen.visible,
			"Entering an interior while offline does not auto-reconnect or reopen ConnectionScreen")
	check(game.gameplay.modes.is_exploring() and game.gameplay.player.controls_enabled,
			"Controls remain active inside Tòa A offline")
	game.queue_free()
	await ticks(2)
