extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/session_test.gd
## PD-088 in the shell against a real dev-login server: the session token saved after a login, a later start that
## goes straight to the room screen, Đổi phòng (Quay lại, and a join that leaves the old room, which closes at once),
## Đăng xuất asked twice in Cài đặt and once on the room screen (the session gone on both sides), and a refused saved
## token that opens the login screen quietly.

const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_session_settings.cfg"


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var server := NetTestSupport.start_server(self)
	await _test_first_login_and_switch(server)
	await _test_saved_session_and_logout(server)
	await _test_refused_token(server)
	server.stop()
	server.queue_free()
	await ticks(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _shell(server: NetServer) -> GameShell:
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.persist_session = true
	game.logout_scene = ""
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	return game


func _saved_token() -> String:
	return str(LocalSettings.new(TEST_SETTINGS).value(SessionWiring.SECTION, SessionWiring.KEY, ""))


func _close(game: GameShell) -> void:
	game.queue_free()
	await ticks(2)


func _test_first_login_and_switch(server: NetServer) -> void:
	var game := _shell(server)
	check(await NetTestSupport.login_shell(self, game, "Minh Anh"), "The first login goes through the login screen")
	check(await NetTestSupport.wait_until(self, func() -> bool: return not _saved_token().is_empty()), "The session token is saved on this device")
	check_eq(server.accounts.session_count(), 1, "and the server keeps its hash")
	check(not (game.room_screen.get_node("%Back") as Control).visible, "The room screen after login has no Quay lại")
	check((game.room_screen.get_node("%Logout") as Control).visible, "but has Đăng xuất")
	game.room_screen.create_requested.emit("Minh Anh", false)
	check(await NetTestSupport.wait_until(self, func() -> bool: return RoomRules.is_private_code(game.net.room_code)), "A new private room is joined")
	var private_code := game.net.room_code
	var settings := game.game_menu.page(GameMenu.Tab.SETTINGS) as SettingsPage
	game.menu_pages.fill(GameMenu.Tab.SETTINGS)
	check((settings.get_node("%SwitchRoom") as Control).visible, "Cài đặt offers Đổi phòng in a room")
	settings.switch_room_requested.emit()
	await ticks(1)
	check(game.room_screen.visible and (game.room_screen.get_node("%Back") as Control).visible, "Đổi phòng opens the room screen with Quay lại")
	check_eq(game.gameplay.modes.current(), ModeController.Mode.MENU, "which holds the controls")
	check_eq(server.members(private_code).size(), 1, "The player is still in its room meanwhile")
	(game.room_screen.get_node("%Back") as Button).pressed.emit()
	await ticks(1)
	check(not game.room_screen.visible and game.gameplay.modes.is_exploring(), "Quay lại closes it and gives the controls back")
	settings.switch_room_requested.emit()
	await ticks(1)
	game.room_screen.join_requested.emit("Minh Anh", RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.net.room_code == RoomRules.PUBLIC_CODE), "Joining another room switches rooms")
	check(not game.room_screen.visible and game.gameplay.modes.is_exploring(), "and closes the room screen")
	check(await NetTestSupport.wait_until(self, func() -> bool: return server.lobby.room(private_code) == null), "The emptied private room closes at once")
	await _close(game)
	check(await NetTestSupport.wait_until(self, func() -> bool: return server.login._account_of.is_empty()), "Closing the page leaves the server")


func _test_saved_session_and_logout(server: NetServer) -> void:
	var game := _shell(server)
	var login_seen := [false]
	var watch := func() -> void: login_seen[0] = login_seen[0] or game.login_screen.visible
	process_frame.connect(watch)
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.room_screen.visible), "With a saved session the game goes straight to the room screen")
	process_frame.disconnect(watch)
	check(not login_seen[0], "without showing the login screen")
	check_eq((game.room_screen.get_node("%NameInput") as LineEdit).text, "Minh Anh", "as the same account")
	check_eq(server.accounts.count(), 1, "No new account")
	game.room_screen.join_requested.emit("Minh Anh", RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.net.room_code == RoomRules.PUBLIC_CODE), "The player joins a room")
	var settings := game.game_menu.page(GameMenu.Tab.SETTINGS) as SettingsPage
	game.menu_pages.fill(GameMenu.Tab.SETTINGS)
	var logout := settings.get_node("%Logout") as Button
	logout.pressed.emit()
	await ticks(1)
	check_eq(logout.text, SettingsPage.LOGOUT_CONFIRM, "The first Đăng xuất only asks again")
	check(game.net.is_online() and not _saved_token().is_empty(), "and logs nobody out")
	game.menu_pages.fill(GameMenu.Tab.SETTINGS)
	check_eq(logout.text, SettingsPage.LOGOUT, "Opening the page again forgets the first press")
	logout.pressed.emit()
	logout.pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return server.accounts.session_count() == 0), "The second press deletes the session on the server")
	check(await NetTestSupport.wait_until(self, func() -> bool: return not game.net.is_online()), "and the connection closes")
	check(_saved_token().is_empty(), "The token is gone from this device")
	check(not game.connection_screen.visible, "A logout is not a lost connection")
	await _close(game)
	# Logged out: the next start asks for a login; then the room screen's own Đăng xuất.
	game = _shell(server)
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.login_screen.visible), "After a logout the login screen opens")
	check(await NetTestSupport.login_shell(self, game, "Minh Anh"), "Logging in again")
	check(await NetTestSupport.wait_until(self, func() -> bool: return not _saved_token().is_empty()), "saves a new session")
	(game.room_screen.get_node("%Logout") as Button).pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return server.accounts.session_count() == 0), "Đăng xuất on the room screen ends it too")
	check(_saved_token().is_empty(), "on both sides")
	await _close(game)


func _test_refused_token(server: NetServer) -> void:
	LocalSettings.new(TEST_SETTINGS).set_value(SessionWiring.SECTION, SessionWiring.KEY, "expired-or-unknown")
	var game := _shell(server)
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.login_screen.visible), "A refused saved session opens the login screen")
	check_eq(game.login_screen.status_text(), "", "without an error line")
	check(_saved_token().is_empty(), "and the bad token is forgotten")
	await _close(game)
