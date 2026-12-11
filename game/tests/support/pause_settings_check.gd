class_name PauseSettingsCheck
extends RefCounted
## MENU-02: Cài đặt in the pause of a match (VersusPause) opens the shell's Cài đặt page over the match. Shared by the
## match suites that run the shell (basketball, head football, badminton, pool, table tennis).


## Presses Cài đặt on `pause`, open over a match in `game`'s minigame host, and checks that the page shows alone above
## the match without the account's buttons, that Hiệu ứng at 0 mutes the SFX bus at once, that keys 1–6 change nothing,
## and that Esc closes it back to the pause with the keyboard on Cài đặt. `what` names the game in the messages.
static func check_over_match(test: SceneTreeTest, game: GameShell, pause: Control, what: String) -> void:
	var menu := game.game_menu
	var home := menu.get_index()
	var button := pause.get_node("%Settings") as Button
	button.grab_focus()
	button.pressed.emit()
	await test.ticks(2)
	var page := menu.page(GameMenu.Tab.SETTINGS) as SettingsPage
	test.check(menu.visible and page.visible and menu.is_alone() and menu.get_index() > game.minigame_host.get_index(),
			"%s: Cài đặt in the pause opens the settings page over the match" % what)
	test.check(pause.visible and not (page.get_node("%Logout") as Control).visible,
			"%s: the pause stays under it, and the account's buttons are not offered" % what)
	var slider := page.get_node("%SfxSlider") as HSlider
	var before := slider.value
	slider.value = 0
	test.check(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX")), "%s: Hiệu ứng at 0 mutes the sounds at once" % what)
	slider.value = before
	for action: StringName in [&"menu_tab_1", &"menu_tab_4", &"menu_tab_6"]:
		await test.tap_action(action)
	test.check(menu.visible and page.visible and menu.is_alone() and menu.current_tab() == GameMenu.Tab.SETTINGS
			and pause.visible, "%s: keys 1, 4 and 6 leave the page over the match as it is (MENU-01)" % what)
	await test.tap_action(&"pause")
	test.check(not menu.visible and pause.visible and menu.get_index() == home and not menu.is_alone(),
			"%s: Esc closes the page back to the pause, and the menu to its place" % what)
	test.check(button.has_focus(), "%s: the keyboard is back on Cài đặt" % what)
