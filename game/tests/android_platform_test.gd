extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/android_platform_test.gd
## Verifies Android native platform adaptations, system Back navigation routing,
## LoginScreen Android Google sign-in (PD-100) + offline fallback, safe-area inset math,
## and project configuration without breaking Desktop or Web behavior.

const TEST_SETTINGS := "user://test_android_platform_settings.cfg"


func run_tests() -> void:
	_test_web_safe_rect()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	TouchSettings.reset_session_touch()
	await _test_mobile_platform_and_safe_area()
	await _test_title_and_settings_platform()
	await _test_login_screen_android()
	await _test_android_google_sign_in()
	await _test_offline_logout()
	await _test_shell_back_navigation()
	await _test_shell_touch_focus_reset()
	TouchSettings.reset_session_touch()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _test_mobile_platform_and_safe_area() -> void:
	check(not MobilePlatform.is_android(), "Desktop/headless host is not reported as Android")
	check_eq(MobilePlatform.virtual_keyboard_height_px(), 0, "A headless display reports no virtual keyboard height")
	var insets := MobilePlatform.safe_area_insets(Vector2(640, 360), Vector2i(1280, 720))
	check_eq(insets, {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}, "Headless safe area insets stay zero")

	# Landscape notch on left/right (e.g. 2400x1080 display with safe rect inset 96 px on left, 48 px on right).
	var landscape_notch := MobilePlatform.safe_area_insets_for_rect(
		Vector2(640, 360), Vector2i(2400, 1080), Rect2i(96, 0, 2256, 1080))
	check_eq(landscape_notch, {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0},
			"Landscape 20:9 letterboxes symmetrically when 16:9 game is already inset past small bezel")
	var full_notch := MobilePlatform.safe_area_insets_for_rect(
		Vector2(640, 360), Vector2i(1920, 1080), Rect2i(90, 30, 1770, 1020))
	check_eq([full_notch["left"], full_notch["top"], full_notch["right"], full_notch["bottom"]],
			[30.0, 10.0, 20.0, 10.0],
			"16:9 notch maps cutout margins accurately to 640x360 viewport units")

	# Corner hole-punch camera in landscape (top-left cutout 60x30 in 1920x1080).
	var hole_punch := MobilePlatform.safe_area_insets_for_rect(
		Vector2(640, 360), Vector2i(1920, 1080), Rect2i(60, 30, 1860, 1050))
	check_eq([hole_punch["left"], hole_punch["top"], hole_punch["right"], hole_punch["bottom"]],
			[20.0, 10.0, 0.0, 0.0],
			"Corner hole-punch cutout maps only top-left inset")

	# At 1x the portrait side bars absorb the entire 54 px cutout.
	var portrait := MobilePlatform.safe_area_insets_for_rect(
		Vector2(640, 360), Vector2i(1080, 2400), Rect2i(54, 120, 972, 2160))
	check_eq(portrait, insets, "Portrait bars absorb the cutouts on all sides")
	var inset := MobilePlatform.safe_area_insets_for_rect(
		Vector2(640, 360), Vector2i(1366, 768), Rect2i(63, 44, 1240, 680))
	check_eq(inset, {"left": 10.0, "top": 10.0, "right": 10.0, "bottom": 10.0},
			"Only the part of a cutout inside the centred 2x stage affects the HUD")

	var hud := await mount_control("res://scenes/ui/touch/campus_touch_hud.tscn") as CampusTouchHud
	hud.apply_safe_area({"left": 14.0, "top": 4.0, "right": 10.0, "bottom": 2.0})
	hud.apply_safe_area({"left": 14.0, "top": 4.0, "right": 10.0, "bottom": 2.0})
	check_eq(hud.offset_left, 14.0, "CampusTouchHud shifts left offset by safe area without accumulating")
	check_eq(hud.offset_top, 4.0, "CampusTouchHud shifts top offset by safe area")
	check_eq(hud.offset_right, -10.0, "CampusTouchHud shifts right offset inward by safe area")
	check_eq(hud.offset_bottom, -2.0, "CampusTouchHud shifts bottom offset inward by safe area")
	hud.apply_safe_area({"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0})
	check_eq(hud.offset_left, 0.0, "CampusTouchHud restores zero offsets when safe area is empty")
	hud.get_parent().free()

	# All minigame touch HUDs handle repeated safe-area updates non-cumulatively, keeping Piano Pad centered.
	for path: String in [
		"res://scenes/minigames/basketball/versus_touch_hud.tscn",
		"res://scenes/minigames/head_football/football_touch_hud.tscn",
		"res://scenes/minigames/badminton/badminton_touch_hud.tscn",
		"res://scenes/minigames/basketball/shootout_hud.tscn",
	]:
		var mh := await mount_control(path)
		mh.call(&"apply_safe_area", full_notch)
		mh.call(&"apply_safe_area", full_notch)
		check_eq([mh.offset_left, mh.offset_top, mh.offset_right, mh.offset_bottom],
				[30.0, 10.0, -20.0, -10.0],
				"%s applies full-rect safe area non-cumulatively" % path.get_file())
		if mh.has_node("%PauseBtn"):
			var pause := mh.get_node("%PauseBtn") as Control
			check_eq(pause.get_global_rect(), Rect2(568, 18, 44, 44), "Upper right with insets: " + path.get_file())
		mh.call(&"apply_safe_area", {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0})
		check_eq([mh.offset_left, mh.offset_top, mh.offset_right, mh.offset_bottom], [0.0, 0.0, 0.0, 0.0],
				"%s restores zero offsets cleanly" % path.get_file())
		mh.get_parent().free()

	var phud := await mount_control("res://scenes/minigames/piano/piano_touch_hud.tscn") as PianoTouchHud
	var pad_before := (phud.get_node("%Pad") as Control).position
	var ppause := phud.get_node("%PauseBtn") as Control
	var ppause_base := ppause.offset_left
	phud.apply_safe_area(full_notch)
	phud.apply_safe_area(full_notch)
	check_eq((phud.get_node("%Pad") as Control).position, pad_before, "PianoTouchHud keeps 7-key Pad aligned under note lanes")
	check_eq(ppause.offset_left, ppause_base - 20.0, "PianoTouchHud shifts PauseBtn left by right cutout without accumulating")
	phud.apply_safe_area({"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0})
	check_eq(ppause.offset_left, ppause_base, "PianoTouchHud restores PauseBtn base offset cleanly")
	phud.get_parent().free()

	check_eq(
		ProjectSettings.get_setting("display/window/handheld/orientation"),
		DisplayServer.SCREEN_SENSOR_LANDSCAPE,
		"Project locks handheld orientation to sensor landscape"
	)
	check_eq(
		ProjectSettings.get_setting("display/window/energy_saving/keep_screen_on.mobile"),
		true,
		"Project keeps mobile screen awake during gameplay"
	)
	check_eq(
		ProjectSettings.get_setting("uiters/network/server_url.android_hosted"),
		"wss://uiters.vinci-048.tech/ws",
		"Hosted Android server URL override configured"
	)
	check_eq(
		NetConfig.pick_url(PackedStringArray(["--server=wss://lan.test/ws"]), "", NetConfig.DEFAULT_URL),
		"wss://lan.test/ws",
		"NetConfig picks --server CLI arg"
	)


func _test_title_and_settings_platform() -> void:
	var splash := (load("res://scenes/boot/splash.tscn") as PackedScene).instantiate() as BootSplash
	splash.settings_path = TEST_SETTINGS
	splash.probe_url = ""
	splash.preload_scenes = false
	var splash_cell := Control.new()
	splash_cell.size = Vector2(640, 360)
	root.add_child(splash_cell)
	splash_cell.add_child(splash)
	await ticks(2)
	check_eq(splash.state, BootSplash.State.INTRO, "BootSplash starts desktop/Android intro automatically")
	splash.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await ticks(2)
	check_eq(splash.state, BootSplash.State.TITLE, "Android Back during BootSplash intro skips cleanly to TitleScreen")
	splash_cell.free()

	# A phone's browser: the page's Back reaches the scenes as the system's Back (MobilePlatform.dispatch_web_back).
	var heard := BackProbe.new()
	root.add_child(heard)
	check(MobilePlatform.dispatch_web_back(self), "A Back from the page that nobody lets go of stays with the game")
	check_eq(heard.backs, 1, "The page's Back arrives as NOTIFICATION_WM_GO_BACK_REQUEST")
	heard.release = true
	check(not MobilePlatform.dispatch_web_back(self), "A screen with nothing behind it lets the next Back leave the page")
	heard.release = false
	check(MobilePlatform.dispatch_web_back(self), "The release lasts for one Back")
	heard.free()

	# An iPad's Safari calls itself a Mac: the page tells the game it is a tablet.
	TouchSettings.set_page_mobile(1)
	check(TouchSettings.is_mobile_platform(), "A page that found a phone or a tablet makes the platform mobile")
	TouchSettings.set_page_mobile(0)
	check(not TouchSettings.is_mobile_platform(), "A computer's page does not")
	TouchSettings.set_page_mobile(-1)

	var title := await mount_control("res://scenes/ui/title_screen.tscn") as TitleScreen
	title.animate = false
	title.handle_navigation = false
	check(title.get_node_or_null("%Fullscreen") == null, "Sân cờ TitleScreen has no Fullscreen button")
	title.apply_platform(false)
	check((title.get_node("%Quit") as CanvasItem).visible, "Android/Desktop TitleScreen keeps Quit button visible")
	var quits := record(title.quit_requested)
	title.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await ticks(1)
	check_eq(quits.size(), 1, "Android Back on TitleScreen emits quit_requested")

	title.apply_platform(true)
	check(not (title.get_node("%Quit") as CanvasItem).visible, "Web TitleScreen hides Quit button")
	title.get_parent().free()

	var menu := await mount_control("res://scenes/ui/game_menu.tscn") as GameMenu
	var settings := menu.page(GameMenu.Tab.SETTINGS) as SettingsPage
	settings.apply_platform(true)
	check(not (settings.get_node("%Columns/Left/FullscreenRow") as CanvasItem).visible, "Android SettingsPage hides FullscreenRow")
	settings.apply_platform(false, false)
	check(not (settings.get_node("%Columns/Left/FullscreenRow") as CanvasItem).visible, "A browser without fullscreen for a page (iPhone) hides FullscreenRow")
	settings.apply_platform(false)
	check((settings.get_node("%Columns/Left/FullscreenRow") as CanvasItem).visible, "Desktop SettingsPage keeps FullscreenRow")
	menu.get_parent().free()


func _test_login_screen_android() -> void:
	var login := await mount_control("res://scenes/ui/login_screen.tscn") as LoginScreen
	login.open(false, "client-id", "", "", false, true)
	await ticks(1)
	check(not (login.get_node("%Google") as CanvasItem).visible, "Android LoginScreen hides the Google button without the plugin")
	check(not (login.get_node("%DevRow") as CanvasItem).visible, "Android LoginScreen hides DevRow when server has dev_login=false")
	check((login.get_node("%Offline") as CanvasItem).visible, "Android LoginScreen shows offline fallback button")
	check_eq((login.get_node("%Status") as Label).text, LoginScreen.ANDROID_NO_PLUGIN, "Android LoginScreen without the plugin says so")
	var panel_rect := (login.get_node("Panel") as Control).get_global_rect()
	check(Rect2(Vector2.ZERO, Vector2(640, 360)).encloses(panel_rect), "Android StudentCard login panel fits inside 640x360 (%s)" % panel_rect)

	var offline_clicks := record(login.offline_requested)
	(login.get_node("%Offline") as Button).pressed.emit()
	await ticks(1)
	check_eq(offline_clicks.size(), 1, "Tapping Offline on Android LoginScreen emits offline_requested")

	login.open(true, "client-id", "", "Lan", false, true)
	check((login.get_node("%DevRow") as CanvasItem).visible, "Android LoginScreen keeps DevRow when server enables dev_login")
	check(not (login.get_node("%Offline") as CanvasItem).visible, "Android LoginScreen hides Offline when DevRow is available")
	check_eq((login.get_node("%Status") as Label).text, "", "Android + dev_login leaves status clean for dev login")

	login.open(false, "client-id", "", "", false, false)
	check(not (login.get_node("%Offline") as CanvasItem).visible, "Desktop LoginScreen keeps Offline button hidden")
	check_eq((login.get_node("%Status") as Label).text, LoginScreen.WEB_ONLY, "Desktop LoginScreen preserves WEB_ONLY message")

	login.open(false, "client-id", "", "", true, false)
	check((login.get_node("%Google") as CanvasItem).visible, "Web LoginScreen shows Google button")
	check(not (login.get_node("%Offline") as CanvasItem).visible, "Web LoginScreen hides Android offline fallback")
	login.get_parent().free()


## PD-100: the slot opens Google's account sheet through the plugin (a stand-in here), and shows how it ended.
func _test_android_google_sign_in() -> void:
	check(not AndroidSignIn.is_installed() and AndroidSignIn.find() == null, "A desktop build has no sign-in plugin")
	var login := await mount_control("res://scenes/ui/login_screen.tscn") as LoginScreen
	var plugin := AndroidSignInStandIn.new()
	login.use_android_sign_in(AndroidSignIn.new(plugin))
	var google := login.get_node("%Google") as Button
	var tokens := record(login.token_received)

	login.open(false, "client-id", "nonce-1", "", false, true)
	login.set_touch_enabled(true)
	await ticks(2)
	check(google.visible, "Android LoginScreen with the plugin shows the Google button")
	check_eq(login.status_text(), "", "with no message")
	var panel_rect := (login.get_node("Panel") as Control).get_global_rect()
	check(Rect2(Vector2.ZERO, Vector2(640, 360)).encloses(panel_rect), "and the panel still fits inside 640x360 (%s)" % panel_rect)

	google.pressed.emit()
	check_eq(plugin.asked, ["client-id"] as Array[String], "The button opens Google's sheet for the server's Web client")
	check_eq(plugin.nonces, ["nonce-1"] as Array[String], "with the connection's nonce (PD-109)")
	check(google.disabled and login.status_text() == LoginScreen.WAITING, "and waits")
	plugin.sign_in_failed.emit("cancelled")
	await ticks(2)
	check(not google.disabled and login.status_text().is_empty(), "Closing the sheet brings the button back quietly")
	google.pressed.emit()
	plugin.sign_in_failed.emit("cancelled_away")
	await ticks(2)
	check(not google.disabled and login.status_text() == LoginScreen.SIGN_IN_AGAIN, "Coming back from Google's own pages (adding an account) asks to sign in again")
	google.pressed.emit()
	plugin.sign_in_failed.emit("no_account")
	await ticks(2)
	check_eq(login.status_text(), LoginScreen.NO_ACCOUNT, "A phone without a Google account is told so")
	google.pressed.emit()
	plugin.sign_in_failed.emit("unavailable")
	await ticks(2)
	check(not google.disabled and login.status_text() == LoginScreen.SIGN_IN_FAILED, "Any other failure can be tried again")
	google.pressed.emit()
	plugin.token_received.emit("id-token")
	await ticks(2)
	check_eq(tokens, [["id-token"]], "The ID token goes the same way as on the Web")
	check(google.disabled, "and the button waits for the server")
	login.show_refusal(LoginRules.Refusal.BAD_TOKEN)
	check(not google.disabled, "A refusal brings it back")

	plugin.asked.clear()
	login.open(false, "", "", "", false, true)
	check_eq(login.status_text(), LoginScreen.NO_CLIENT_ID, "A server without Google sign-in says so on Android too")
	google.pressed.emit()
	check(plugin.asked.is_empty(), "and the button asks for nothing")
	login.open(false, "client-id", "", "", false, false)
	check(not google.visible, "The plugin changes nothing off Android")
	login.get_parent().free()


func _test_offline_logout() -> void:
	var game := (load("res://scenes/main/game.tscn") as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.handle_navigation = false
	root.add_child(game)
	await ticks(3)
	game.login_screen.open(false, "client-id", "", "", false, true)
	(game.login_screen.get_node("%Offline") as Button).pressed.emit()
	await ticks(2)
	check(game.net.offline and game.menu.open(GameMenu.Tab.SETTINGS), "Open settings while exploring without saving")
	await ticks(1)
	var titles := record(game.back_to_title_requested)
	var logins := record(game.online.login_requested)
	var logout := game.game_menu.page(GameMenu.Tab.SETTINGS).get_node("%Logout") as Button
	check(logout.is_visible_in_tree(), "Offline exploration offers logout")
	logout.pressed.emit()
	check(logout.text == SettingsPage.LOGOUT_CONFIRM and titles.is_empty() and logins.is_empty(),
			"The first press only asks for confirmation")
	logout.pressed.emit()
	await ticks(1)
	check(titles.size() == 1 and logins.is_empty() and not game.game_menu.visible,
			"Confirmed offline logout returns directly to the title")
	game.queue_free()
	await ticks(2)


func _test_shell_back_navigation() -> void:
	TouchSettings.set_mode(LocalSettings.new(TEST_SETTINGS), TouchSettings.Mode.ON)
	var game := (load("res://scenes/main/game.tscn") as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.handle_navigation = false
	root.add_child(game)
	current_scene = game
	await ticks(3)

	check_eq(game.touch_hud.offset_left, 0.0, "GameShell keeps CampusTouchHud offset at zero on headless")

	# 1. Back dismisses an active TouchComposeBar before exiting onboarding screens.
	game.login_screen.open(true, "client-id", "", "", false, true)
	game.gameplay.modes.request(ModeController.Mode.MENU)
	await ticks(1)
	var dev_name := game.login_screen.get_node("%DevName") as LineEdit
	var bar := game.login_screen.get_node("TouchComposeBar") as TouchComposeBar
	bar.open_for(dev_name)
	await ticks(1)
	check(bar.visible, "Opening compose bar on DevName shows TouchComposeBar in shell")
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await ticks(1)
	check(not bar.visible, "First Back dismisses active TouchComposeBar")
	check(game.login_screen.visible, "Dismissing TouchComposeBar keeps LoginScreen open")

	# 2. Second Back while on onboarding screen returns to TitleScreen.
	var backs := record(game.back_to_title_requested)
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await ticks(1)
	check_eq(backs.size(), 1, "Back on LoginScreen requests return to TitleScreen")

	# 3. Android offline fallback enters campus exploration cleanly.
	game.login_screen.open(false, "client-id", "", "", false, true)
	await ticks(1)
	(game.login_screen.get_node("%Offline") as Button).pressed.emit()
	await ticks(2)
	check(not game.login_screen.visible, "Offline button closes LoginScreen")
	check(game.gameplay.modes.is_exploring(), "Offline fallback unlocks EXPLORE mode")
	(game.quest_hud as QuestHud).view = QuestHud.View.CHIP
	await ticks(1)
	check(game.room_panel.visible, "Offline fallback shows offline RoomPanel status when quest card is folded")

	# 4. Back while freely exploring opens WardrobeScreen (Tab 0 of Esc menu), Back again closes it, and Back closes GameMenu page.
	check(not game.wardrobe_screen.visible and not game.game_menu.visible, "Esc menus start closed while exploring")
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await ticks(2)
	check(game.wardrobe_screen.visible, "Back while freely exploring opens Esc menu (Wardrobe tab)")
	check(not game.gameplay.modes.is_exploring(), "Open WardrobeScreen holds MENU mode")
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await ticks(2)
	check(not game.wardrobe_screen.visible and game.gameplay.modes.is_exploring(), "Second Back closes WardrobeScreen back to EXPLORE")

	# Opening via toggle_bag (I) must fire once via MenuWiring onto Wardrobe tab without duplicate handling.
	await tap_action(&"toggle_bag")
	await ticks(1)
	check(game.wardrobe_screen.visible and game.wardrobe_screen.page == WardrobeScreen.Page.WARDROBE,
			"toggle_bag opens WardrobeScreen on WARDROBE tab via MenuWiring")
	await tap_action(&"toggle_bag")
	await ticks(1)
	check(not game.wardrobe_screen.visible and game.gameplay.modes.is_exploring(), "Second toggle_bag closes WardrobeScreen")

	game.menu.open(GameMenu.Tab.SETTINGS)
	await ticks(1)
	check(game.game_menu.visible, "GameMenu opens on Settings tab")
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await ticks(2)
	check(not game.game_menu.visible and game.gameplay.modes.is_exploring(), "Back closes GameMenu page back to EXPLORE")

	# 5. Back closes CampusPixelMap when open.
	var map := game.level_host.facade().campus_map
	map.locked = false
	await tap_action(&"toggle_map")
	check(map.visible, "Map opens via toggle_map action")
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await ticks(2)
	check(not map.visible and game.gameplay.modes.is_exploring(), "Back closes CampusPixelMap")

	# 6. Back closes SignView when open.
	var tex := ImageTexture.create_from_image(Image.create(32, 16, false, Image.FORMAT_RGBA8))
	game.gameplay.sign_view.show_sign(tex)
	await ticks(1)
	check(game.gameplay.sign_view.visible, "SignView opens")
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await ticks(2)
	check(not game.gameplay.sign_view.visible and game.gameplay.modes.is_exploring(), "Back closes SignView")

	# 7. Back closes Đổi phòng (OnlineScreensWiring.close_room_switch) instead of exiting to TitleScreen.
	game._in_room = true
	game.online.switch_room()
	await ticks(1)
	check(game.room_screen.visible and game.online.is_switching_room(), "Đổi phòng opens RoomScreen in room-switch mode")
	game.room_screen._set_busy(true)
	var backs_before := backs.size()
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await ticks(1)
	check(game.room_screen.visible and game.online.is_switching_room() and backs.size() == backs_before, "Back does nothing while the new room is being joined")
	game.room_screen._set_busy(false)
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await ticks(1)
	check(not game.room_screen.visible and not game.online.is_switching_room(), "Back closes Đổi phòng RoomScreen")
	check(game.gameplay.modes.is_exploring(), "Back from Đổi phòng restores EXPLORE mode")
	check_eq(backs.size(), 1, "Back from Đổi phòng stays in shell instead of emitting back_to_title_requested")
	game._in_room = false

	# 8. Back hides an open MiniCard without opening Esc menus.
	game.mini_card.show()
	await ticks(1)
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await ticks(1)
	check(not game.mini_card.visible and game.gameplay.modes.is_exploring(), "Back hides open MiniCard cleanly")
	check(not game.wardrobe_screen.visible and not game.game_menu.visible, "Hiding MiniCard does not open Esc menu")

	# 9. Back does not interrupt active NPC dialogue.
	var data := DialogueData.new()
	var line := DialogueLine.new()
	line.speaker = "An"
	line.text = "Xin chào"
	data.lines.append(line)
	game.gameplay.dialogue.start(data, &"npc_test")
	game.gameplay.modes.request(ModeController.Mode.DIALOGUE)
	await ticks(2)
	check(game.gameplay.dialogue_box.visible, "DialogueBox opens for dialogue check")
	check(not game.handle_back_request(), "Back is ignored while DialogueBox is visible")
	await ticks(1)
	check(game.gameplay.dialogue_box.visible and not game.game_menu.visible and not game.wardrobe_screen.visible, "Dialogue remains active without opening menu")
	game.gameplay.dialogue.advance()
	await ticks(1)

	# 10. GameShell syncs badminton settings, hides/releases touch HUD during SceneTransition, and absorbs Back.
	check(game.minigames.badminton.settings != null, "GameShell syncs active LocalSettings to BadmintonWiring")
	game.touch_hud._interact._set_pressed(true)
	game.touch_hud._jump._set_pressed(true)
	await ticks(15)
	check(game.touch_hud._interact.is_pressed() and Input.is_action_pressed(&"campus_sprint")
			and Input.is_action_pressed(&"campus_jump") and not Input.is_action_pressed(&"interact"),
			"Holding the hand and arrow before SceneTransition requests sprint and jump without a tap")
	game.gameplay.set_transition_locked(true)
	game._refresh_bottom_hud()
	var flags := {"mid": false, "done": false}
	game.scene_transition.play(func() -> void: flags["mid"] = true, func() -> void:
		flags["done"] = true
		game.gameplay.set_transition_locked(false)
		game._refresh_bottom_hud())
	await ticks(1)
	check(game.scene_transition.is_playing(), "SceneTransition starts playing")
	check(not game.touch_hud.visible and not game.touch_hud._interact.is_pressed() and not Input.is_action_pressed(&"interact")
			and not game.touch_hud._jump.is_pressed() and not Input.is_action_pressed(&"campus_jump")
			and not Input.is_action_pressed(&"campus_sprint"),
			"CampusTouchHud hides and releases held buttons while transition_locked")
	check(game.handle_back_request(), "Back during active SceneTransition is absorbed cleanly")
	await ticks(1)
	check(not game.wardrobe_screen.visible and not game.game_menu.visible, "Back during SceneTransition does not open pause menu")
	await ticks(32)
	check(not game.scene_transition.is_playing() and bool(flags["mid"]) and bool(flags["done"]), "SceneTransition finishes cleanly")
	check(game.touch_hud.visible, "CampusTouchHud restores once transition finishes")

	# 11. Top shell chips (RoomPanel, QuestHud, ClockPanel) adapt to safe-area without accumulating across resizes.
	var room_w := game.room_panel.size.x
	var notch := {"left": 18.0, "top": 6.0, "right": 14.0, "bottom": 4.0}
	game.apply_safe_area(notch)
	game.apply_safe_area(notch)
	await ticks(1)
	check_eq(game.room_panel.offset_left, 26.0, "RoomPanel shifts right from 8 by safe-area left without accumulating")
	check_eq(game.room_panel.offset_top, 14.0, "RoomPanel shifts down from 8 by safe-area top")
	check_eq(game.room_panel.size.x, room_w, "RoomPanel preserves its width when shifted by safe-area")
	var menu_button := game.touch_hud.get_node("%MenuBtn") as Control
	var clock_right := -8.0 - menu_button.size.x - 6.0
	check_eq(game.clock_panel.offset_right, clock_right - 14.0, "ClockPanel clears Menu and the right inset")
	check_eq(menu_button.get_global_rect().position.x - game.clock_panel.get_global_rect().end.x,
			6.0, "The clock stays six pixels clear of Menu under the notch")
	check_eq(game.clock_panel.offset_top, 14.0, "ClockPanel shifts down by safe-area top")
	check_eq(game.quest_hud.offset_left, 26.0, "QuestHud aligns horizontally with RoomPanel under safe-area")
	check(game.quest_hud.offset_top >= game.room_panel.bottom(), "QuestHud stays below shifted RoomPanel")
	# The quest card sizes itself (320 px card, a chip as wide as its label): safe-area moves it, never resizes it.
	var quest := game.quest_hud as QuestHud
	quest.text = "Nhiệm vụ\nĐi tới Tòa A\nBước một"
	quest.view = QuestHud.View.CARD
	game.apply_safe_area(notch)
	await ticks(1)
	check_eq(quest.size.x, QuestHud.CARD_WIDTH, "QuestHud card keeps its 320 px width under safe-area")
	quest.view = QuestHud.View.CHIP
	await ticks(1)
	var chip_w := quest.size.x
	check(chip_w < QuestHud.CARD_WIDTH, "Folded QuestHud chip shrinks to its label")
	game.apply_safe_area(notch)
	await ticks(1)
	check_eq(quest.size.x, chip_w, "Safe-area keeps the folded chip's own width")
	check_eq(quest.offset_left, 26.0, "Folded QuestHud chip still shifts by safe-area left")
	game.call(&"_refresh_bottom_hud")  # re-applies the real (headless: zero) insets
	await ticks(1)
	check_eq(quest.size.x, chip_w, "The bottom HUD refresh keeps the folded chip's own width")
	# Toast, InviteCard, and ClapCard also respect safe-area insets without accumulating or overlapping.
	game.apply_safe_area(notch)
	game.apply_safe_area(notch)
	game.toast.show_message(Toast.MAP_LOCKED)
	await ticks(2)
	check_eq(game.invite_card.offset_right, -22.0, "InviteCard shifts left by safe-area right without accumulating")
	check_eq(game.invite_card.offset_top, 82.0, "InviteCard shifts down by safe-area top")
	check_eq(game.clap_card.offset_top, 14.0, "ClapCard shifts down by safe-area top")
	check(not game.toast.get_global_rect().intersects(game.clock_panel.get_global_rect()), "Toast stays clear of ClockPanel under safe-area")
	game.clock_panel.show_place("Tòa A tầng 2")
	await ticks(1)
	check(not game.toast.get_global_rect().intersects(game.clock_panel.get_global_rect()), "Toast stays clear when ClockPanel shows indoor floor line")
	game.toast.hide()
	game.hud.on_invites_waiting(2)
	game.gameplay.modes.request(ModeController.Mode.MINIGAME)
	game.call(&"_refresh_bottom_hud")
	game.apply_safe_area(notch)
	game.apply_safe_area(notch)
	await ticks(1)
	check(game.invite_badge.visible and game.invite_badge.offset_right == -22.0 and game.invite_badge.offset_bottom == -38.0,
			"InviteBadge shifts inward by right/bottom safe-area without accumulating while busy")
	game.gameplay.modes.release(ModeController.Mode.MINIGAME)
	game.hud.on_invites_waiting(0)
	game.apply_safe_area({"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0})
	await ticks(1)
	check_eq([game.room_panel.offset_left, game.room_panel.offset_top, game.clock_panel.offset_right, game.clock_panel.offset_top,
			game.invite_card.offset_right, game.invite_card.offset_top, game.clap_card.offset_top,
			game.invite_badge.offset_right, game.invite_badge.offset_bottom],
			[8.0, 8.0, clock_right, 8.0, -8.0, 76.0, 8.0, -8.0, -34.0], "GameShell restores touch chip/card/badge offsets when safe area clears")

	game.queue_free()
	await ticks(1)

	# 12. Android Back configuration disables SceneTree auto-quit on Back so hardware Back never force-exits mid-game.
	var tree := root.get_tree()
	var prev_auto_quit: bool = tree.auto_accept_quit
	var prev_back_quit: bool = tree.quit_on_go_back
	MobilePlatform.configure_back_handling(tree, true)
	check(not tree.auto_accept_quit and not tree.quit_on_go_back,
			"MobilePlatform.configure_back_handling disables auto_accept_quit and quit_on_go_back on Android")
	tree.auto_accept_quit = prev_auto_quit
	tree.quit_on_go_back = prev_back_quit

	# 13. Android OS WM_GO_BACK_REQUEST debounce absorbs duplicate same-press dispatches while allowing real second presses.
	MobilePlatform.reset_back_debounce()
	check(MobilePlatform.claim_go_back_request(1000, MobilePlatform.OS_BACK_DEBOUNCE_MS, true),
			"First Android Back request at t=1000 is claimed")
	check(not MobilePlatform.claim_go_back_request(1005, MobilePlatform.OS_BACK_DEBOUNCE_MS, true),
			"Duplicate Android Back request 5ms later is coalesced")
	check(not MobilePlatform.claim_go_back_request(1150, MobilePlatform.OS_BACK_DEBOUNCE_MS, true),
			"Duplicate Android Back request inside 200ms window is coalesced")
	check(MobilePlatform.claim_go_back_request(1250, MobilePlatform.OS_BACK_DEBOUNCE_MS, true),
			"Subsequent Android Back request after 200ms window is claimed")
	MobilePlatform.reset_back_debounce()


func _test_shell_touch_focus_reset() -> void:
	TouchSettings.set_mode(LocalSettings.new(TEST_SETTINGS), TouchSettings.Mode.ON)
	var game := (load("res://scenes/main/game.tscn") as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.handle_navigation = false
	root.add_child(game)
	current_scene = game
	await ticks(3)

	var facade := game.level_host.facade()
	var interact_btn := game.touch_hud.get_node("%InteractBtn") as TouchActionButton
	check(facade != null and not interact_btn.accent, "InteractBtn starts unaccented without focus")

	var toa_b_f1 := game.level_host.load_level(load("res://scenes/levels/toa_b/toa_b_f1.tscn") as PackedScene)
	await ticks(4)
	var stage_exit: Interactable = null
	for exit_door: LevelExit in toa_b_f1.exits:
		if exit_door.name == &"ExitStageCourt":
			stage_exit = exit_door
			break
	check(stage_exit != null, "Toa B F1 has ExitStageCourt interact_alt exit")
	if stage_exit != null:
		toa_b_f1.player.global_position = stage_exit.global_position
		await ticks(6)
		check(interact_btn.accent, "InteractBtn highlights when focusing ExitStageCourt before level change")
		check(interact_btn.label_text != "O" and interact_btn.action == &"interact_alt",
				"InteractBtn keeps the alternate exit action with a touch label")

	var toa_a := game.level_host.load_level(load("res://scenes/levels/toa_a/toa_a_f1.tscn") as PackedScene)
	await ticks(4)
	check(toa_a != null and toa_a.level_id == &"level_toa_a", "Loading Toa A switches level to level_toa_a")
	check(not interact_btn.accent, "InteractBtn clears focus highlight after level transition when unfocused")
	check_eq(interact_btn.label_text, "Tương tác", "InteractBtn restores its touch label after leaving")

	game.queue_free()
	await ticks(2)


## Counts the Backs it hears and, when asked, lets go of the next one like a screen with nothing behind it.
class BackProbe extends Node:
	var backs: int = 0
	var release: bool = false

	func _notification(what: int) -> void:
		if what == NOTIFICATION_WM_GO_BACK_REQUEST:
			backs += 1
			if release:
				MobilePlatform.release_web_back()


## The page gives a browser's cutouts as text (window.uitersSafeArea); the game makes the safe rect of them.
func _test_web_safe_rect() -> void:
	var window := Vector2i(2532, 1170)
	check_eq(MobilePlatform.safe_rect_from_edges(window, "141,0,141,63"), Rect2i(141, 0, 2250, 1107),
			"A notch on both sides and a home bar leave the rect between them")
	check_eq(MobilePlatform.safe_rect_from_edges(window, "0,0,0,0"), Rect2i(Vector2i.ZERO, window), "No cutout is the whole window")
	check_eq(MobilePlatform.safe_rect_from_edges(window, ""), Rect2i(Vector2i.ZERO, window), "A page that says nothing is no cutout")
	check_eq(MobilePlatform.safe_rect_from_edges(window, "null"), Rect2i(Vector2i.ZERO, window), "nor is an answer that is no four numbers")
	var view := WindowFit.stage_size(window, true)
	check_eq(view, Vector2i(844, 390), "The campus uses the full phone at 3x")
	var insets := MobilePlatform.safe_area_insets_for_rect(Vector2(view), window, MobilePlatform.safe_rect_from_edges(window, "141,0,141,63"))
	check_eq(insets, {"left": 47.0, "right": 47.0, "top": 0.0, "bottom": 21.0},
			"The wide view accounts for both notches and the home bar at 3x")
