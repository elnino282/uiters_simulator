extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/login_screen_test.gd
## G3 UI (student card, owner 2026-11-28): the login screen's layout and copy, its desktop modes (dev name or "Web only"), the Web
## mode without a client ID, refusals, and the shell flow against a real dev-login server: connect → login screen
## holding the controls → log in → room screen with the account's name.

const LOGIN_SCREEN := "res://scenes/ui/login_screen.tscn"
const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_login_settings.cfg"
const SAFE := Rect2(8, 8, 624, 344)
const CARD := "Panel/Rows/Body/Rows/"
## The copy around the student card (owner, 2026-11-28; the card itself is StudentCard, G12c); it replaces Figma 56:42.
const FIGMA_TEXT := {
	CARD + "Intro": "Đăng nhập để nhận thẻ sinh viên của bạn.",
	CARD + "Google": "Đăng nhập bằng Google", CARD + "FooterRow/Privacy": "Quyền riêng tư",
}
const UIT_BLUE := "0954d3"


func run_tests() -> void:
	await _test_screen()
	await _test_shell_flow()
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
	check(not (screen.get_node(CARD + "Guest") as Control).visible, "The guest button is hidden")
	check(not (screen.get_node("Settings") as Control).visible, "Cài đặt is hidden until G10")
	var devs := record(screen.dev_login_requested)

	screen.open(true, "", "Lan", false)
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
	check(card.text_of(&"name").is_empty() and card.text_of(&"mssv") == StudentCard.NO_MSSV, "with its fields empty before signing in")
	var photo := card.photo().get_node("Picture") as TextureRect
	check(photo.texture.resource_path.ends_with("ui_portrait_dau_dau_v01.png"), "The card's photo is Đậu Đậu, the UIT mascot (owner, 2026-11-28)")
	check(photo.visible and photo.size == card.photo().size, "filling the card's photo slot")
	check_eq((screen.get_node("Backdrop") as TextureRect).texture.get_size(), Vector2(640, 360), "Behind it is the Sân cờ key art, one screen exactly")
	for node in screen.find_children("*", "Control", true, false):
		var control := node as Control
		if control.is_visible_in_tree() and (control is Button or (control is Label and (control as Label).autowrap_mode == TextServer.AUTOWRAP_OFF)):
			check(_fits(control), "Text fits: %s '%s'" % [control.name, control.get("text")])
	check((screen.get_node(CARD + "Intro") as Label).get_line_count() <= 2, "The intro needs at most two lines")
	dev_name.text = "x"
	(screen.get_node("%DevLogin") as Button).pressed.emit()
	check(devs.is_empty() and screen.status_text() == LoginRules.refusal_text(LoginRules.Refusal.BAD_NAME), "A bad name is not sent")
	dev_name.text = "  Lan   Anh "
	(screen.get_node("%DevLogin") as Button).pressed.emit()
	check_eq(devs, [["Lan Anh"]], "Vào (dev) sends the cleaned name")
	check((screen.get_node("%DevLogin") as Button).disabled and screen.status_text() == LoginScreen.WAITING, "and waits for the answer")
	screen.show_refusal(LoginRules.Refusal.ALREADY_ONLINE)
	check(not (screen.get_node("%DevLogin") as Button).disabled and screen.status_text() == LoginRules.refusal_text(LoginRules.Refusal.ALREADY_ONLINE), "A refusal is shown and the button comes back")

	screen.open(false, "", "", false)
	await ticks(1)
	check(not (screen.get_node("%DevRow") as Control).visible and screen.status_text() == LoginScreen.WEB_ONLY, "Desktop without dev login says Google is Web only")
	screen.open(false, "", "", true)
	await ticks(1)
	check((screen.get_node("%Google") as Control).visible and screen.status_text() == LoginScreen.NO_CLIENT_ID, "Web without a client ID says so")
	screen.open(false, "abc.apps.googleusercontent.com", "", true)
	await ticks(1)
	check((screen.get_node("%Google") as Control).visible and screen.status_text().is_empty(), "Web with a client ID shows the Google slot")
	check(not (screen.get_node("%Status") as Control).visible, "An empty status takes no room")
	# The centred card grows with the status line and moves the Google slot: Google's own button follows the card.
	var slot := screen.get_node("%Google") as Control
	var slot_y := slot.get_global_rect().position.y
	var card_panel := screen.get_node("Panel") as Control
	var moves := record(card_panel.item_rect_changed)
	screen.show_refusal(LoginRules.Refusal.ALREADY_ONLINE)
	await ticks(3)
	check(slot.get_global_rect().position.y < slot_y and not moves.is_empty(), "A refusal line moves the Google slot up with the card")
	check(card_panel.item_rect_changed.is_connected(screen._place_google_button), "and Google's button is placed again when the card moves")
	# WEB-01: a click lands on Google's own button, so a press of the slot comes from a key: it asks the page for Google's
	# account chooser.
	var page_sign_in := screen._sign_in
	var fake := FakeWebSignIn.new()
	screen._sign_in = fake
	(screen.get_node("%Google") as Button).pressed.emit()
	check_eq(fake.prompts, 1, "Web: pressing the Google slot with a key asks Google for its account chooser")
	screen._sign_in = page_sign_in
	fake.free()
	screen.close()
	check(not screen.visible, "close() hides the screen")
	cell.free()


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
	game.login_screen.open(true, "", "Lan", false)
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

	func show_button(_client_id: String, _control: Control) -> void:
		pass

	func hide_button() -> void:
		pass

	func prompt() -> void:
		prompts += 1
