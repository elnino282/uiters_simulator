extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/login_screen_test.gd
## G3 UI (student card, owner 2026-11-28): the login screen's layout and copy, its desktop modes (dev name or "Web only"), the Web
## mode without a client ID, refusals, and the shell flow against a real dev-login server: connect → login screen
## holding the controls → log in → room screen with the account's name. Against a server that does not answer, the
## login and the new character give their buttons back with a line that says so (UI-02); Cài đặt opens the settings page
## over the login screen, which is still there once it closes (MENU-03).

const LOGIN_SCREEN := "res://scenes/ui/login_screen.tscn"
const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_login_settings.cfg"
const SAFE := Rect2(8, 8, 624, 344)
const CARD := "Panel/Rows/Body/Rows/"
## The copy around the student card (owner, 2026-11-28; the card itself is StudentCard, G12c; the game's name, line and
## pictures: PX-07); it replaces Figma 56:42.
const FIGMA_TEXT := {
	CARD + "Top/About/Title/GameName": "UITERS SIMULATOR",
	CARD + "Top/About/Title/Tagline": "Đi học ở UIT, phiên bản pixel",
	CARD + "Top/About/Features/Ball/Name": "Chơi bóng", CARD + "Top/About/Features/Piano/Name": "Đánh đàn",
	CARD + "Top/About/Features/Friends/Name": "Gặp bạn",
	CARD + "Google": "Đăng nhập bằng Google", CARD + "FooterRow/Privacy": "Quyền riêng tư",
}
const UIT_BLUE := "0954d3"


func run_tests() -> void:
	await _test_screen()
	await _test_back()
	await _test_shell_flow()
	await _test_no_answer_and_settings()
	await _test_connected_in_dialogue()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _fits(control: Control) -> bool:
	var width := text_width(control.get("text"), control is Button or control.theme_type_variation in [&"OnlineTitle", &"OnlineOnDark"])
	if control.get_parent() is StudentCard:  # the card's labels have their own fonts and sizes
		width = control.get_theme_font(&"font").get_string_size(control.get("text"), HORIZONTAL_ALIGNMENT_LEFT, -1,
				control.get_theme_font_size(&"font_size")).x
	var room := control.size.x
	if control is Button:
		room -= control.get_theme_stylebox(&"normal").get_minimum_size().x
	return width <= room + 0.5


## PX-07: the first screen says what the game is: its name, one line and three framed pictures of one size, each
## with its label, beside the student card.
func _check_about(screen: LoginScreen, panel: Rect2) -> void:
	var about := screen.get_node(CARD + "Top/About") as Control
	var card := screen.get_node("%Card") as Control
	check(about.is_visible_in_tree() and panel.encloses(about.get_global_rect())
			and not about.get_global_rect().intersects(card.get_global_rect()), "The game's name stands beside the student card")
	check(about.size.y <= card.size.y, "and is no taller than it")
	var left := about.get_global_rect().position.x
	for feature: Node in about.get_node("Features").get_children():
		var picture := feature.get_node("Picture") as Control
		check(picture.size == Vector2(64, 48) and picture.clip_contents and panel.encloses(picture.get_global_rect()),
				"%s: a picture of 64x48 inside the panel" % feature.name)
		check_eq(picture.get_global_rect().position.x, left, "%s: the three stand in even steps from the title's left edge" % feature.name)
		left += 68.0
		for layer: TextureRect in picture.find_children("*", "TextureRect", false, false):
			check(layer.texture != null and layer.size == layer.texture.get_size() and layer.position == layer.position.round(),
					"%s/%s shows at its own pixels" % [feature.name, layer.name])
	var people: Array[Paperdoll] = [screen.get_node("%An") as Paperdoll, screen.get_node("%Huy") as Paperdoll]
	check(people[0].look.equals(AvatarLook.from_json(LoginScreen.AN.avatar_json, people[0].catalog))
			and not people[0].look.equals(people[1].look), "and two people of the campus stand there")
	check(not people[0].can_process(), "who keep still")


func _test_screen() -> void:
	var cell := Control.new()
	cell.size = Vector2(640, 360)
	root.add_child(cell)
	var screen := (load(LOGIN_SCREEN) as PackedScene).instantiate() as LoginScreen
	cell.add_child(screen)
	await ticks(2)
	check(not screen.visible, "The login screen starts hidden")
	for path: String in FIGMA_TEXT:
		check_eq(screen.get_node(path).get("text"), FIGMA_TEXT[path], "Card copy: " + path)
	check(screen.get_node_or_null("Version") == null, "No version tag on the production screen")
	check(screen.get_node_or_null(CARD + "Guest") == null, "No guest button (guest mode is postponed)")
	var settings_button := screen.get_node("Settings") as Button
	var back := screen.get_node("Back") as Button
	var settings_asked := record(screen.settings_requested)
	var devs := record(screen.dev_login_requested)

	screen.open(true, "", "", "Lan", false)
	await ticks(2)
	var dev_name := screen.get_node("%DevName") as LineEdit
	check(screen.visible and (screen.get_node("%DevRow") as Control).visible, "Desktop + dev server: the name row shows")
	check(not (screen.get_node("%Google") as Control).visible, "Desktop: no Google button")
	check(dev_name.has_focus() and dev_name.text == "Lan", "The saved name is filled in and focused")
	var panel := (screen.get_node("Panel") as Control).get_global_rect()
	check(SAFE.encloses(panel), "The panel stays in the safe margin (%s)" % panel)
	check_eq(panel.position, panel.position.round(), "The panel sits on whole pixels")
	check_eq(panel.get_center().x, 320.0, "The card is centred")
	var footer := screen.get_node(CARD + "FooterRow") as Control
	var privacy := screen.get_node("%Privacy") as Control
	check_eq(footer.get_child_count(), 1, "The footer holds the privacy link alone (owner, 2026-12-08)")
	check(privacy.is_visible_in_tree() and absf(privacy.get_global_rect().get_center().x - 320.0) <= 1.0, "centred under the card")
	var card := screen.get_node("%Card") as StudentCard
	check(card != null and card.text_of(&"title") == StudentCard.TITLE, "The card is the shared student card (G12c)")
	check_eq(StudentCard.UIT_BLUE.to_html(false), UIT_BLUE, "its band is the UIT blue")
	check_eq(card.text_of(&"name"), "ĐẬU ĐẬU", "It is the mascot's card before signing in (owner, 2026-12-25)")
	check(card.text_of(&"mssv") == StudentCard.NO_MSSV and card.text_of(&"cohort").is_empty() and card.text_of(&"major").is_empty(),
			"with the student's own fields empty")
	var photo := card.photo().get_node("Picture") as TextureRect
	check(photo.texture.resource_path.ends_with("ui_portrait_dau_dau_v01.png"), "The card's photo is Đậu Đậu, the UIT mascot (owner, 2026-11-28)")
	check(photo.visible and photo.size == card.photo().size, "filling the card's photo slot")
	check_eq((screen.get_node("Backdrop") as TextureRect).texture.get_size(), Vector2(640, 360), "Behind it is the Sân cờ key art, one screen exactly")
	for node in screen.find_children("*", "Control", true, false):
		var control := node as Control
		if control.is_visible_in_tree() and (control is Button or (control is Label and (control as Label).autowrap_mode == TextServer.AUTOWRAP_OFF)):
			check(_fits(control), "Text fits: %s '%s'" % [control.name, control.get("text")])
	_check_about(screen, panel)
	check(settings_button.is_visible_in_tree() and SAFE.encloses(settings_button.get_global_rect())
			and not settings_button.get_global_rect().intersects(panel), "Cài đặt shows beside the card (MENU-03)")
	check(back.size == settings_button.size and back.position.y == settings_button.position.y
			and back.position.x == screen.size.x - settings_button.get_rect().end.x, "Quay lại mirrors Cài đặt")
	settings_button.pressed.emit()
	check_eq(settings_asked.size(), 1, "and asks for the settings")
	dev_name.text = "x"
	(screen.get_node("%DevLogin") as Button).pressed.emit()
	check(devs.is_empty() and screen.status_text() == LoginRules.refusal_text(LoginRules.Refusal.BAD_NAME), "A bad name is not sent")
	dev_name.text = "  Lan   Anh "
	(screen.get_node("%DevLogin") as Button).pressed.emit()
	check_eq(devs, [["Lan Anh"]], "Vào (dev) sends the cleaned name")
	check((screen.get_node("%DevLogin") as Button).disabled and screen.status_text() == LoginScreen.WAITING, "and waits for the answer")
	screen.show_no_answer(OnlineScreensWiring.NO_ANSWER)
	check(not (screen.get_node("%DevLogin") as Button).disabled and screen.status_text() == OnlineScreensWiring.NO_ANSWER,
			"No answer in time: the button comes back with a line that says so (UI-02)")
	(screen.get_node("%DevLogin") as Button).pressed.emit()
	screen.show_refusal(LoginRules.Refusal.ALREADY_ONLINE)
	check(not (screen.get_node("%DevLogin") as Button).disabled and screen.status_text() == LoginRules.refusal_text(LoginRules.Refusal.ALREADY_ONLINE), "A refusal is shown and the button comes back")

	screen.open(false, "", "", "", false)
	await ticks(1)
	check(not (screen.get_node("%DevRow") as Control).visible and screen.status_text() == LoginScreen.WEB_ONLY, "Desktop without dev login says Google is Web only")
	screen.open(false, "", "", "", true)
	await ticks(1)
	check((screen.get_node("%Google") as Control).visible and screen.status_text() == LoginScreen.NO_CLIENT_ID, "Web without a client ID says so")
	check(not (screen.get_node("%Google") as Button).flat, "and the slot, which Google's button does not cover, is a button of the game")
	screen.open(false, "abc.apps.googleusercontent.com", "nonce-1", "", true)
	await ticks(1)
	check((screen.get_node("%Google") as Control).visible and screen.status_text().is_empty(), "Web with a client ID shows the Google slot")
	check(not (screen.get_node("%Status") as Control).visible, "An empty status takes no room")
	check((screen.get_node("%Google") as Button).flat, "without a frame of its own around Google's button")
	# The centred card grows with the status line and moves the Google slot: Google's own button follows the card.
	var slot := screen.get_node("%Google") as Control
	var slot_y := slot.get_global_rect().position.y
	var card_panel := screen.get_node("Panel") as Control
	var moves := record(card_panel.item_rect_changed)
	screen.show_refusal(LoginRules.Refusal.ALREADY_ONLINE)
	await ticks(3)
	check(slot.get_global_rect().position.y < slot_y and not moves.is_empty(), "A refusal line moves the Google slot up with the card")
	check(card_panel.item_rect_changed.is_connected(screen._place_google_button), "and Google's button is placed again when the card moves")
	# The tallest the card gets: a phone's buttons and a status line.
	screen.set_touch_enabled(true)
	await ticks(2)
	check(SAFE.encloses(card_panel.get_global_rect()) and not settings_button.get_global_rect().intersects(card_panel.get_global_rect()),
			"With a phone's taller buttons and a status line the card still fits, clear of Cài đặt (%s)" % card_panel.get_global_rect())
	check(back.size == settings_button.size and back.size.y >= 44 and SAFE.encloses(back.get_global_rect())
			and not back.get_global_rect().intersects(card_panel.get_global_rect()), "Touch Back fits beside the card")
	screen.set_touch_enabled(false)
	# WEB-01: a click lands on Google's own button, so a press of the slot comes from a key: it asks the page for Google's
	# account chooser.
	var page_sign_in := screen._sign_in
	var fake := FakeWebSignIn.new()
	screen._sign_in = fake
	(screen.get_node("%Google") as Button).pressed.emit()
	check_eq(fake.prompts, 1, "Web: pressing the Google slot with a key asks Google for its account chooser")
	screen._place_google_button()
	check_eq(fake.shown, [["abc.apps.googleusercontent.com", "nonce-1"]], "Google's button is drawn for the client and the connection's nonce (PD-109)")
	# Cài đặt covers the screen: a resize of the page (address bar, rotation, keyboard) must not draw Google's button
	# over the settings page.
	(screen.get_node("Settings") as Button).pressed.emit()
	check_eq(fake.hidden, 1, "Cài đặt hides Google's button")
	root.size_changed.emit()
	card_panel.item_rect_changed.emit()
	check_eq(fake.shown.size(), 1, "A resize under the settings page does not draw Google's button again")
	check(fake.hidden >= 2, "and keeps it hidden")
	screen.settings_closed()
	check_eq(fake.shown.size(), 2, "Closing the settings draws it again")
	root.size_changed.emit()
	check_eq(fake.shown.size(), 3, "and a resize then places it as before")
	screen._on_token("token")
	check((screen.get_node("%Google") as Button).disabled and not (screen.get_node("%Google") as Button).flat,
			"While the login waits, Google's button is away and the slot is a disabled button")
	screen.show_refusal(LoginRules.Refusal.ALREADY_ONLINE)
	check((screen.get_node("%Google") as Button).flat, "A refusal brings Google's button back, without the frame")
	screen._sign_in = page_sign_in
	fake.free()
	screen.close()
	check(not screen.visible, "close() hides the screen")
	cell.free()


## UI-02 and MENU-03 in the shell, against a server whose answers the test holds back.
func _test_no_answer_and_settings() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	check(OnlineScreensWiring.ANSWER_SECONDS <= 20.0, "A screen waits at most 20 seconds for the server")
	var server := NetTestSupport.start_server(self)
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	game.online.answer_seconds = 0.5
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.login_screen.visible), "The login screen opens")
	# Cài đặt over the login screen (MENU-03).
	(game.login_screen.get_node("Settings") as Button).pressed.emit()
	await ticks(1)
	var page := game.game_menu.page(GameMenu.Tab.SETTINGS) as SettingsPage
	check(game.game_menu.visible and page.visible and not (game.game_menu.get_node("%Tabs") as Control).visible,
			"Cài đặt on the login screen opens the settings page alone, without the other tabs")
	check(game.login_screen.visible and game.gameplay.modes.current() == ModeController.Mode.MENU,
			"over the login screen, which keeps the controls")
	check(game.game_menu.is_alone() and not (page.get_node("%Logout") as Control).visible
			and not (page.get_node("%SwitchRoom") as Control).visible and not (page.get_node("%DeleteAccount") as Control).visible,
			"Before signing in it offers no Đăng xuất, Đổi phòng or Xóa tài khoản")
	for keycode: Key in [KEY_1, KEY_4]:
		for pressed: bool in [true, false]:
			var key := InputEventKey.new()
			key.physical_keycode = keycode
			key.keycode = keycode
			key.pressed = pressed
			Input.parse_input_event(key)
			await ticks(1)
	check(game.game_menu.visible and page.visible and game.game_menu.current_tab() == GameMenu.Tab.SETTINGS
			and not game.wardrobe_screen.visible and game.login_screen.visible, "Keys 1 and 4 leave the page as it is")
	var music := page.get_node("%MusicSlider") as HSlider
	music.value = 40
	music.drag_ended.emit(true)
	check_eq(int(LocalSettings.new(TEST_SETTINGS).value(SettingsPage.SECTION, "music", -1)), 40, "Nhạc can be changed there")
	(game.game_menu.get_node("%Close") as Button).pressed.emit()
	await ticks(1)
	check(not game.game_menu.visible and game.login_screen.visible and game.gameplay.modes.current() == ModeController.Mode.MENU,
			"Closing it leaves the player on the login screen")
	# A login the server does not answer (UI-02).
	server.lobby.login_requested.disconnect(server._on_login_requested)
	var dev_login := game.login_screen.get_node("%DevLogin") as Button
	(game.login_screen.get_node("%DevName") as LineEdit).text = "Minh Anh"
	dev_login.pressed.emit()
	check(dev_login.disabled and game.login_screen.status_text() == LoginScreen.WAITING, "The login waits for the server")
	check(await NetTestSupport.wait_until(self, func() -> bool:
			return not dev_login.disabled and game.login_screen.status_text() == OnlineScreensWiring.NO_ANSWER),
			"With no answer the button comes back and the screen says so")
	server.lobby.login_requested.connect(server._on_login_requested)
	# A new character the server does not answer.
	var saves := server.lobby.profile_save_requested.get_connections()
	for connection: Dictionary in saves:
		server.lobby.profile_save_requested.disconnect(connection.callable)
	dev_login.pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.character_screen.visible), "Vào again logs in: a new account makes its character")
	var go_on := game.character_screen.get_node("%Continue") as Button
	go_on.pressed.emit()
	check(go_on.disabled, "Tiếp tục waits for the server")
	check(await NetTestSupport.wait_until(self, func() -> bool:
			return not go_on.disabled and (game.character_screen.get_node("%Status") as Label).text == OnlineScreensWiring.NO_ANSWER),
			"With no answer Tiếp tục comes back and the screen says so")
	for connection: Dictionary in saves:
		server.lobby.profile_save_requested.connect(connection.callable)
	go_on.pressed.emit()
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.net.room_code == RoomRules.PUBLIC_CODE),
			"and pressed again it goes into UIT (ONB-02)")
	game.queue_free()
	server.stop()
	server.queue_free()
	await ticks(2)


func _test_back() -> void:
	var server := NetTestSupport.start_server(self)
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.handle_navigation = false
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	var titles := record(game.back_to_title_requested)
	var login := game.login_screen
	check(await NetTestSupport.wait_until(self, func() -> bool: return login.visible), "Back starts on a connected login")
	var lost := record(game.net.connection_lost)
	var old_api := game.net.api
	await ticks(2)
	await tap_gui((login.get_node("Back") as Button).get_global_rect().get_center())
	check(titles.size() == 1 and not login.visible, "Quay lại leaves login for the title")
	old_api.server_disconnected.emit()
	check(lost.is_empty() and not game.net.is_online(), "Late disconnect after Back cannot start recovery")
	login.open(true, "", "")
	await tap_action(&"pause")
	check(titles.size() == 2 and not login.visible, "Esc follows Back even with the dev field focused")
	game.queue_free()
	server.stop()
	server.queue_free()
	await ticks(2)


func _test_shell_flow() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var server := NetTestSupport.start_server(self)
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	check(await NetTestSupport.wait_until(self, func() -> bool: return game.login_screen.visible), "Connecting opens the login screen")
	check(not game.room_screen.visible, "The room screen waits for the login")
	check_eq(game.gameplay.modes.current(), ModeController.Mode.MENU, "The login screen holds the controls")
	check((game.login_screen.get_node("%DevRow") as Control).visible, "A dev-login server offers the name row on desktop")
	check(await NetTestSupport.login_shell(self, game, "Minh Anh"), "Logging in opens the room screen")
	check(not game.login_screen.visible, "and closes the login screen")
	check_eq((game.room_screen.get_node("%NameInput") as LineEdit).text, "Minh Anh", "The room screen shows the account's name")
	check_eq(server.accounts.count(), 1, "The server made one account")
	var focus := game.get_viewport().gui_get_focus_owner()
	check(focus == null or not game.login_screen.is_ancestor_of(focus), "No field of the login screen keeps the keyboard")
	server.stop()
	check(await NetTestSupport.wait_until(self, func() -> bool: return not game.room_screen.visible), "Losing the server closes the screens")
	# A lost connection asks what to do (ConnectionScreen, audit 2026-11-24) before the player walks on.
	check(game.connection_screen.visible and game.gameplay.modes.current() == ModeController.Mode.MENU, "and asks whether to try again")
	(game.connection_screen.get_node("%Offline") as Button).pressed.emit()
	await ticks(1)
	check(game.gameplay.modes.is_exploring(), "and gives the controls back")
	game.queue_free()
	server.queue_free()
	await ticks(2)


## ONB-05: connecting while a dialogue holds the controls (a slow network): the login screen takes them as soon as the
## dialogue closes, so the player does not walk under it.
func _test_connected_in_dialogue() -> void:
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	root.add_child(game)
	await ticks(3)
	var modes := game.gameplay.modes
	check(modes.request(ModeController.Mode.DIALOGUE), "A dialogue holds the controls")
	game.net.connected.emit()
	game.login_screen.open(true, "", "", "Lan", false)
	await ticks(1)
	check_eq(modes.current(), ModeController.Mode.DIALOGUE, "Connecting does not take them from the dialogue")
	modes.release(ModeController.Mode.DIALOGUE)
	await ticks(1)
	check(game.login_screen.visible and not modes.is_exploring(), "The dialogue closed: the login screen holds the controls")
	check_eq(modes.current(), ModeController.Mode.MENU, "in MENU")
	check(not game.gameplay.player.controls_enabled, "and the player stands still")
	# Once in a room nothing waits for the controls any more: a later dialogue gives them back as usual.
	game._on_room_joined("ABC123")
	await ticks(1)
	check(modes.is_exploring(), "Joining a room gives the controls back")
	check(modes.request(ModeController.Mode.DIALOGUE), "Another dialogue")
	modes.release(ModeController.Mode.DIALOGUE)
	check(modes.is_exploring(), "ends in EXPLORE")
	game.queue_free()
	await ticks(2)


## The page's Google bridge, as the Web build has it.
class FakeWebSignIn extends GoogleSignInWeb:
	var prompts: int = 0

	func is_available() -> bool:
		return true

	## The [client_id, nonce] of each show_button().
	var shown: Array = []

	func show_button(client_id: String, nonce: String, _control: Control) -> void:
		shown.append([client_id, nonce])

	var hidden: int = 0

	func hide_button() -> void:
		hidden += 1

	func prompt() -> void:
		prompts += 1
