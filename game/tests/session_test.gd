extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/session_test.gd
## PD-088 in the shell against a real dev-login server: the session token saved after a login, a later start that
## goes straight back into the last room (ONB-02), Đổi phòng (Quay lại, and a join that leaves the old room, which closes at once),
## Đăng xuất asked twice in Cài đặt and once on the room screen (the session gone on both sides), and a refused saved
## token that opens the login screen quietly. On Android the token goes to the sign-in plugin instead (PD-100). Xóa tài khoản (PD-100): asked twice, the account gone, others untouched.
## SEC-L2: a remembered login saves the token that replaced the old one; Đăng xuất mọi nơi (Quyền riêng tư), asked twice,
## ends every session of the account, another device's too, and logs this device out.
## UI-02: a saved session waits on the connection screen, and with no answer its buttons come back (Thử lại logs in
## again); a join with no answer gives the room screen's buttons back. MENU-03: Cài đặt on the room screen opens the
## settings page over it, and Back closes the page, not the screen.
## PX-26: a room's link goes into that room, a match's link into the shared one, without the room screen.

const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_session_settings.cfg"


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var server := NetTestSupport.start_server(self)
	await _test_first_login_and_switch(server)
	await _test_no_answer(server)
	await _test_saved_session_and_logout(server)
	await _test_refused_token(server)
	await _test_logout_everywhere(server)
	await _test_account_deletion(server)
	await _test_android_store()
	await _test_links(server)
	server.stop()
	server.queue_free()
	await ticks(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _shell(server: NetServer) -> GameShell:
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.persist_session = true
	game.handle_navigation = false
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


## PX-26: a page opened with a room's link goes into that room after the login, before the last one; with a match's link,
## into the shared room. A link whose room has closed opens the room screen with the reason.
func _test_links(server: NetServer) -> void:
	server.empty_room_grace = 0.2
	var host := _shell(server)
	check(await NetTestSupport.login_shell(self, host, "Chu Phong"), "A player logs in")
	host.room_screen.create_requested.emit("Chu Phong", false)
	check(await NetTestSupport.wait_until(self, func() -> bool: return RoomRules.is_private_code(host.net.room_code)), "and makes a private room")
	var code := host.net.room_code
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var guest := _shell(server)
	guest.online.room_link = code
	check(await _log_in(guest, "Khach Moi"), "A friend opens the link and logs in")
	check(await NetTestSupport.wait_until(self, func() -> bool: return guest.net.room_code == code), "and is in the room")
	check(guest.online.room_link.is_empty() and not guest.room_screen.visible, "without the room screen, once")
	await _close(guest)
	await _close(host)
	check(await NetTestSupport.wait_until(self, func() -> bool: return server.lobby.room(code) == null), "The room closes")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	guest = _shell(server)
	guest.online.room_link = code
	check(await _log_in(guest, "Khach Moi"), "The link of a closed room")
	check(await NetTestSupport.wait_until(self, func() -> bool: return guest.room_screen.visible), "opens the room screen")
	check_eq((guest.room_screen.get_node("%Status") as Label).text, RoomRules.refusal_text(RoomRules.Refusal.NO_SUCH_ROOM), "which says why")
	await _close(guest)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	guest = _shell(server)
	guest.online.to_match = true
	check(await _log_in(guest, "Khach Moi"), "A match's link")
	check(await NetTestSupport.wait_until(self, func() -> bool: return guest.net.room_code == RoomRules.PUBLIC_CODE), "leads through the shared room")
	await _close(guest)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


## Logs in on the login screen, through the character creator for a new account.
func _log_in(game: GameShell, display_name: String) -> bool:
	if not await NetTestSupport.wait_until(self, func() -> bool: return game.login_screen.visible):
		return false
	(game.login_screen.get_node("%DevName") as LineEdit).text = display_name
	(game.login_screen.get_node("%DevLogin") as Button).pressed.emit()
	await NetTestSupport.wait_until(self, func() -> bool: return game.character_screen.visible or not game.net.room_code.is_empty() or game.room_screen.visible)
	if game.character_screen.visible:
		(game.character_screen.get_node("%Continue") as Button).pressed.emit()
	return not game.login_screen.visible


## The server's answers are held back by unhooking its handlers.
func _test_no_answer(server: NetServer) -> void:
	server.lobby.login_requested.disconnect(server._on_login_requested)
	var game := _shell(server)
	game.online.answer_seconds = 0.5
	game.online.quick_join = false
	var screen := game.connection_screen
	var retry := screen.get_node("%Retry") as Button
	var offline := screen.get_node("%Offline") as Button
	check(await NetTestSupport.wait_until(self, func() -> bool: return screen.visible and screen.title_text() == LoginScreen.WAITING),
			"A saved session waits on the connection screen")
	check(screen.title_text() == LoginScreen.WAITING and screen.status_text() == ConnectionScreen.WAITING and retry.disabled
			and not game.login_screen.visible, "which says Đang đăng nhập… while its buttons wait")
	check(await NetTestSupport.wait_until(self, func() -> bool:
			return screen.status_text() == OnlineScreensWiring.NO_ANSWER and not retry.disabled and not offline.disabled),
			"With no answer Thử lại and Xem thử trường come back, and the screen says so")
	server.lobby.login_requested.connect(server._on_login_requested)
	retry.pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.room_screen.visible and not screen.visible),
			"Thử lại connects again and logs in with the session")
	server.lobby.join_requested.disconnect(server._on_join_requested)
	var join := game.room_screen.get_node("%JoinPublic") as Button
	join.pressed.emit()
	check(game.room_screen.is_busy() and join.disabled, "A join waits for the server")
	check(await NetTestSupport.wait_until(self, func() -> bool:
			return (not game.room_screen.is_busy() and not join.disabled
					and (game.room_screen.get_node("%Status") as Label).text == OnlineScreensWiring.NO_ANSWER)),
			"With no answer the buttons come back and the screen says so")
	server.lobby.join_requested.connect(server._on_join_requested)
	(game.room_screen.get_node("%Settings") as Button).pressed.emit()
	await ticks(1)
	var page := game.game_menu.page(GameMenu.Tab.SETTINGS) as SettingsPage
	check(game.game_menu.visible and page.visible and not (game.game_menu.get_node("%Tabs") as Control).visible
			and game.room_screen.visible, "Cài đặt on the room screen opens the settings page over it")
	check(not (page.get_node("%SwitchRoom") as Control).visible, "without Đổi phòng before a room")
	check(game.handle_back_request() and not game.game_menu.visible and game.room_screen.visible
			and game.gameplay.modes.current() == ModeController.Mode.MENU, "Back closes the page and leaves the room screen")
	join.pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.net.room_code == RoomRules.PUBLIC_CODE), "and the join goes through")
	await _close(game)
	check(await NetTestSupport.wait_until(self, func() -> bool: return server.login._account_of.is_empty()), "The page leaves the server")


## Đăng xuất mọi nơi in Cài đặt's Quyền riêng tư (SEC-L2): asked twice, every session of the account ends on the server
## (another device's too, not another account's); this device forgets its token and closes the connection as a logout.
func _test_logout_everywhere(server: NetServer) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var game := _shell(server)
	check(await NetTestSupport.login_shell(self, game, "Moi Noi"), "A player logs in")
	game.room_screen.join_requested.emit("Moi Noi", RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.net.room_code == RoomRules.PUBLIC_CODE), "and joins a room")
	var account := server.login.account_of(game.net.api.get_unique_id())
	var now := int(Time.get_unix_time_from_system())
	var other_device := "other-device".sha256_text()
	server.accounts.create_session(account, other_device, now + 3600, now)
	var stranger := int(server.accounts.find_or_create("dev:nguoi la", "Nguoi La").id)
	var stranger_session := "stranger".sha256_text()
	server.accounts.create_session(stranger, stranger_session, now + 3600, now)
	var settings := game.game_menu.page(GameMenu.Tab.SETTINGS) as SettingsPage
	game.menu.open(GameMenu.Tab.SETTINGS)
	await ticks(2)
	(settings.get_node("%Privacy") as Button).pressed.emit()
	await ticks(1)
	var everywhere := settings.get_node("%LogoutEverywhere") as Button
	var logins := record(game.online.login_requested)
	check(everywhere.is_visible_in_tree(), "Quyền riêng tư offers Đăng xuất mọi nơi in a room")
	everywhere.pressed.emit()
	check(everywhere.text == SettingsPage.EVERYWHERE_CONFIRM and game.net.is_online()
			and server.accounts.session_player(other_device, now) == account, "whose first press only asks again")
	(settings.get_node("%PrivacyBack") as Button).pressed.emit()
	(settings.get_node("%Privacy") as Button).pressed.emit()
	check_eq(everywhere.text, SettingsPage.EVERYWHERE, "Leaving the page forgets the first press")
	everywhere.pressed.emit()
	everywhere.pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return not game.net.is_online()), "The second press closes the connection")
	check(await NetTestSupport.wait_until(self, func() -> bool: return logins.size() == 1), "Logout everywhere requests a fresh login")
	check(server.accounts.session_player(other_device, now) == 0
			and server.accounts._select("SELECT token_hash FROM sessions WHERE player_id = ?", [account]).is_empty(),
			"and ends every session of the account, another device's too")
	check_eq(server.accounts.session_player(stranger_session, now), stranger, "Another account's session stays")
	check(_saved_token().is_empty(), "The token is gone from this device")
	check(not game.connection_screen.visible, "A logout is not a lost connection")
	await _close(game)
	server.accounts.delete_sessions_of(stranger)


## Xóa tài khoản in Cài đặt's Quyền riêng tư: the account is erased on the server, a friend keeps theirs, and the next login
## of the same name starts a new account.
func _test_account_deletion(server: NetServer) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var game := _shell(server)
	check(await NetTestSupport.login_shell(self, game, "Xoa Toi"), "A player logs in")
	game.room_screen.join_requested.emit("Xoa Toi", RoomRules.PUBLIC_CODE)
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.net.room_code == RoomRules.PUBLIC_CODE), "and joins a room")
	var account := server.login.account_of(game.net.api.get_unique_id())
	var token := _saved_token()
	var friend := int(server.accounts.find_or_create("dev:ban", "Ban").id)
	server.accounts.add_friend_request(account, friend, 1)
	server.accounts.accept_friend(account, friend)
	server.accounts.add_score(account, "test", 10, 1.0, "{}", 1)
	server.accounts.add_score(friend, "test", 5, 1.0, "{}", 1)
	var settings := game.game_menu.page(GameMenu.Tab.SETTINGS) as SettingsPage
	game.menu.open(GameMenu.Tab.SETTINGS)
	await ticks(2)
	(settings.get_node("%Privacy") as Button).pressed.emit()
	await ticks(1)
	check((settings.get_node("%PrivacyInfo") as Control).is_visible_in_tree() and not (settings.get_node("%Columns") as Control).visible,
			"Quyền riêng tư says what the game keeps")
	(settings.get_node("%PrivacyBack") as Button).pressed.emit()
	check((settings.get_node("%Columns") as Control).visible, "Quay lại shows the settings again")
	(settings.get_node("%Privacy") as Button).pressed.emit()
	var delete := settings.get_node("%DeleteAccount") as Button
	var titles := record(game.back_to_title_requested)
	check(delete.visible, "It offers Xóa tài khoản in a room")
	delete.pressed.emit()
	check(delete.text == SettingsPage.DELETE_CONFIRM and game.net.is_online(), "whose first press only asks again")
	delete.pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return not game.net.is_online()), "The second closes the connection")
	check(await NetTestSupport.wait_until(self, func() -> bool: return titles.size() == 1), "Deletion still returns to the title")
	var row := server.accounts.player(account)
	check(server.accounts.is_deleted(account) and str(row.name) == AccountStore.DELETED_NAME and str(row.avatar_json).is_empty()
			and str(row.mssv).is_empty() and str(row.progress_json).is_empty(), "The account keeps nothing of the player")
	check_eq(server.accounts.best_score(account, "test"), -1, "nor their scores")
	check(server.accounts.friends_of(friend).is_empty(), "nor their friendships")
	check_eq(server.accounts.best_score(friend, "test"), 5, "The friend's own scores stay")
	check(_saved_token().is_empty(), "The saved session is forgotten on this device")
	check_eq(server.accounts.session_player(token.sha256_text(), 0), 0, "and refused by the server")
	await _close(game)
	check(not server.accounts.is_deleted(int(server.accounts.find_or_create("dev:xoa toi", "Xoa Toi").id)), "The next login is a new account")


func _test_saved_session_and_logout(server: NetServer) -> void:
	var first_token := _saved_token()
	var game := _shell(server)
	var screens_seen := [false]
	var watch := func() -> void: screens_seen[0] = screens_seen[0] or game.login_screen.visible or game.room_screen.visible
	process_frame.connect(watch)
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.net.room_code == RoomRules.PUBLIC_CODE), "With a saved session the game goes straight back into the last room (ONB-02)")
	process_frame.disconnect(watch)
	check(not screens_seen[0], "without showing the login screen or the room screen")
	check_eq(game.online.display_name, "Minh Anh", "as the same account")
	check_eq(server.accounts.count(), 1, "No new account")
	check(await NetTestSupport.wait_until(self, func() -> bool: return _saved_token() != first_token), "and saves the token that replaced the saved one (SEC-L2)")
	check_eq(server.login.session_of(game.net.api.get_unique_id()), _saved_token().sha256_text(), "which is the server's current session")
	var settings := game.game_menu.page(GameMenu.Tab.SETTINGS) as SettingsPage
	game.menu_pages.fill(GameMenu.Tab.SETTINGS)
	var logout := settings.get_node("%Logout") as Button
	var logins := record(game.online.login_requested)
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
	check(await NetTestSupport.wait_until(self, func() -> bool: return logins.size() == 1), "Settings logout requests a fresh login")
	check_eq(str(LocalSettings.new(TEST_SETTINGS).value(SessionWiring.SECTION, SessionWiring.ROOM_KEY, "")), "", "and so is the last room")
	check(not game.connection_screen.visible, "A logout is not a lost connection")
	await _close(game)
	# Logged out: the next start asks for a login; then the room screen's own Đăng xuất.
	game = _shell(server)
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.login_screen.visible), "After a logout the login screen opens")
	check(await NetTestSupport.login_shell(self, game, "Minh Anh"), "Logging in again")
	check(await NetTestSupport.wait_until(self, func() -> bool: return not _saved_token().is_empty()), "saves a new session")
	logins = record(game.online.login_requested)
	(game.room_screen.get_node("%Logout") as Button).pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return logins.size() == 1), "Room logout requests a fresh login")
	check(await NetTestSupport.wait_until(self, func() -> bool: return server.accounts.session_count() == 0), "Đăng xuất on the room screen ends it too")
	check(_saved_token().is_empty(), "on both sides")
	check(await NetTestSupport.wait_until(self, func() -> bool: return not game.net.is_online()), "and the connection closes")
	await _close(game)


func _test_refused_token(server: NetServer) -> void:
	LocalSettings.new(TEST_SETTINGS).set_value(SessionWiring.SECTION, SessionWiring.KEY, "expired-or-unknown")
	var game := _shell(server)
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.login_screen.visible), "A refused saved session opens the login screen")
	check_eq(game.login_screen.status_text(), "", "without an error line")
	check(_saved_token().is_empty(), "and the bad token is forgotten")
	await _close(game)


## PD-100: with the Android plugin the token is kept by it, never in the settings file.
func _test_android_store() -> void:
	var plugin := AndroidSignInStandIn.new()
	var net := NetClient.new()
	var session := SessionWiring.new(net, LocalSettings.new(TEST_SETTINGS), true, AndroidSignIn.new(plugin))
	net.session_received.emit("android-token")
	check_eq(plugin.stored, "android-token", "The Android plugin keeps the session token")
	check_eq(session.saved_token(), "android-token", "and gives it back")
	check(_saved_token().is_empty(), "The settings file has no copy")
	session.refused(LoginRules.Refusal.ALREADY_ONLINE)
	check_eq(plugin.stored, "android-token", "An account online elsewhere keeps it")
	session.refused(LoginRules.Refusal.NO_DATABASE)
	check_eq(plugin.stored, "android-token", "A temporary database refusal keeps it (TB-07)")
	session.refused(LoginRules.Refusal.SESSION_EXPIRED)
	check(plugin.stored.is_empty(), "An expired session erases it")
	net.session_received.emit("android-token")
	session.refused(LoginRules.Refusal.BAD_TOKEN)
	check(plugin.stored.is_empty(), "A refused token is erased")
	net.session_received.emit("android-token")
	session.forget()
	check(plugin.stored.is_empty(), "So is a logout's")
	net.free()
