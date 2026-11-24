extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/connection_screen_test.gd
## Audit 2026-11-24: the ConnectionScreen (texts, Thử lại, Xem thử trường, the waiting state) and the shell flow
## against a closed port and a real server. An unreachable server holds the controls and offers both ways on; Thử lại
## reaches the login screen; a lost connection asks again; Xem thử trường lets the player walk, with "Ngoại tuyến" where
## the room would show.

const SCREEN := "res://scenes/ui/connection_screen.tscn"
const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_connection_settings.cfg"
## Nothing listens here: the connection is refused at once.
const DEAD_URL := "ws://127.0.0.1:9"
const SAFE := Rect2(8, 8, 624, 344)


func run_tests() -> void:
	await _test_view()
	await _test_retry_and_lost()
	await _test_offline()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _wait(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)


func _start(url: String) -> GameShell:
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.net.server_url = url
	root.add_child(game)
	current_scene = game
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
	offline.pressed.emit()
	check_eq(offlines.size(), 1, "Xem thử trường asks once")
	screen.close()
	check(not screen.visible and not retry.has_focus(), "Closing hides it and drops the focus")
	ui.free()


func _test_retry_and_lost() -> void:
	var game := await _start(DEAD_URL)
	var screen := game.connection_screen
	var modes := game.gameplay.modes
	check(await _wait(func() -> bool: return screen.visible), "An unreachable server opens the screen")
	check_eq(screen.title_text(), NetClient.FAILED_TEXT, "It says the server could not be reached")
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


func _test_offline() -> void:
	var game := await _start(DEAD_URL)
	var screen := game.connection_screen
	check(await _wait(func() -> bool: return screen.visible), "An unreachable server opens the screen")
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
	game.queue_free()
	await ticks(2)
