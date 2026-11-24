extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/boot_splash_test.gd
## Boot splash (PD-071): its config, the full and the short intro, the Web press gate, skipping, the title it hosts
## and the music it keeps playing over it, coming back in the same run, and the project's main scene.

const SPLASH := "res://scenes/boot/splash.tscn"
const CONFIG := "res://data/boot/boot_splash.tres"
const TEST_SETTINGS := "user://test_boot_settings.cfg"
const SCREEN_SIZE := Vector2(640, 360)
const SLOGAN := "Chọn UIT, chọn để dẫn đầu"

## A script error ends a coroutine silently, so the summary alone cannot prove the suite finished.
var _done: bool = false


func run_tests() -> void:
	_test_config()
	_test_project()
	await _test_full_intro()
	await _test_short_intro()
	await _test_web_gate()
	await _test_skip()
	await _test_title_and_music()
	await _test_return_in_the_same_run()
	await _test_preload()
	_forget()
	_done = true
	check(_done, "The suite ran to its end")


func _forget() -> void:
	BootSplash.intro_played = false
	if FileAccess.file_exists(TEST_SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


## A fresh device and a fresh run unless `keep` is set; no probe and no background loading unless asked.
func _mount(properties: Dictionary = {}, keep: bool = false) -> BootSplash:
	if not keep:
		_forget()
	var cell := Control.new()
	cell.size = SCREEN_SIZE
	root.add_child(cell)
	var splash := (load(SPLASH) as PackedScene).instantiate() as BootSplash
	splash.settings_path = TEST_SETTINGS
	splash.probe_url = ""
	splash.preload_scenes = false
	for key: String in properties:
		splash.set(key, properties[key])
	cell.add_child(splash)
	await ticks(2)
	return splash


func _unmount(splash: BootSplash) -> void:
	splash.get_parent().free()


func _seconds(count: float) -> void:
	await ticks(int(round(count * 60.0)))


func _key(keycode: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = keycode
		event.keycode = keycode
		event.pressed = pressed
		Input.parse_input_event(event)
		await ticks(1)


func _click() -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = Vector2(320, 180)
		event.pressed = pressed
		Input.parse_input_event(event)
		await ticks(1)


func _test_config() -> void:
	var config := load(CONFIG) as BootSplashConfig
	check(config != null, "The splash's values load from data/boot/boot_splash.tres")
	check_eq(config.problems(), PackedStringArray(), "and they are playable")
	check_eq(config.slogan(), SLOGAN, "The slogan is the owner's line")
	check_eq(config.slogan_parts.size(), 3, "in three parts, one for each phrase of the voice")
	check(config.voice != null and config.music != null, "The voice and the music are set")
	var broken := config.duplicate() as BootSplashConfig
	broken.slogan_cues = PackedFloat32Array([0.0, 0.5])
	broken.logo_blocks = PackedInt32Array([8, 4])
	check(broken.problems().size() >= 2, "A config with missing cues or a logo that never reaches 1 says so")


func _test_project() -> void:
	check_eq(ProjectSettings.get_setting("application/run/main_scene"), SPLASH, "The game starts on the boot splash")
	check_eq(PauseMenu.TITLE_SCENE, SPLASH, "Leaving the game comes back through it, for the title's music")
	check_eq(BootSplash.TITLE_SCENE, "res://scenes/ui/title_screen.tscn", "The splash opens the unchanged title screen")


## A desktop build on a new device: no press, the whole intro in its order, then the title.
func _test_full_intro() -> void:
	var splash := await _mount()
	check_eq(splash.state, BootSplash.State.INTRO, "Desktop: the intro starts without a press")
	check(not (splash.get_node("%Prompt") as Control).visible, "and shows no \"Nhấn để bắt đầu\"")
	check_eq((splash.get_node("%Anim") as AnimationPlayer).current_animation, "boot/full", "A new device gets the full intro")
	var config := splash.config
	await _seconds(config.shutter_seconds + 0.05)
	var top := splash.get_node("%ShutterTop") as ColorRect
	var slogan := splash.get_node("%Slogan") as Label
	check_eq(top.offset_bottom, 180.0, "A light screen closes over the picture first")
	check_eq(top.color.to_html(false), "eee5cf", "in the UI's paper colour, the logo's own ground: no frame round the logo")
	check_eq(slogan.get_theme_color(&"font_color").to_html(false), "0954d3", "The slogan is in the logo's blue")
	check(slogan.get_theme_font(&"font").resource_path.contains("uiters_pixel"), "and in Uiters Pixel")
	check(splash.logo_block > 1 and (splash.get_node("%Logo") as Control).modulate.a == 1.0, "Then the logo appears in large blocks")
	var first := splash.logo_block
	await _seconds(config.logo_step_seconds * float(config.logo_blocks.size()))
	check(splash.logo_block == 1 and first > 1, "and steps down to its own pixels")
	check_eq(splash.shown_slogan(), "", "No slogan before the voice")
	await _seconds(config.logo_hold_seconds + 0.1)
	check_eq(splash.shown_slogan(), "Chọn UIT,", "The first words show when the voice starts")
	check_eq(splash.voice_plays, 1, "and the voice itself was started")
	await _seconds(config.slogan_cues[1])
	check_eq(splash.shown_slogan(), "Chọn UIT, chọn", "the next with the second phrase")
	await _seconds(config.slogan_cues[2] - config.slogan_cues[1])
	check_eq(splash.shown_slogan(), SLOGAN, "and the whole line with the third")
	check(not splash.music_playing(), "The music waits for the end of the voice")
	await _seconds(config.voice_seconds - config.slogan_cues[2])
	check(splash.music_playing(), "The music comes in under the end of the voice")
	check(splash.music_db() < config.music_db, "from low")
	await _seconds(config.music_fade_seconds + config.end_hold_seconds + config.shutter_seconds + 0.3)
	check_eq(splash.state, BootSplash.State.TITLE, "The intro ends on the title")
	check(splash.title != null and splash.title.get_parent() == splash.get_node("%TitleHost"), "which the splash hosts under its light screen")
	check(top.offset_bottom == 0.0 and not (splash.get_node("%Dim") as Control).visible, "The light screen has opened and the picture is clear")
	check(splash.logo_block == 0 and splash.shown_slogan() == "", "The logo and the slogan are gone")
	check(splash.music_playing() and is_equal_approx(splash.music_db(), config.music_db), "The music plays on at its level")
	check(bool(LocalSettings.new(TEST_SETTINGS).value(BootSplash.SETTINGS_SECTION, BootSplash.SEEN_KEY, false)), "The device remembers that it saw the intro")
	check(BootSplash.intro_played, "and so does this run")
	_unmount(splash)


## A device that saw the intro: logo and music only.
func _test_short_intro() -> void:
	_forget()
	LocalSettings.new(TEST_SETTINGS).set_value(BootSplash.SETTINGS_SECTION, BootSplash.SEEN_KEY, true)
	var splash := await _mount({}, true)
	check_eq((splash.get_node("%Anim") as AnimationPlayer).current_animation, "boot/short", "A device that saw it gets the short intro")
	var spoke := [false]
	var config := splash.config
	var length := config.shutter_seconds + config.short_logo_step_seconds * float(config.short_logo_blocks.size()) \
			+ config.short_hold_seconds + config.music_fade_seconds + config.end_hold_seconds
	for i in int(length * 60.0) + 30:
		await ticks(1)
		spoke[0] = spoke[0] or not splash.shown_slogan().is_empty()
	check(not spoke[0] and splash.voice_plays == 0, "It shows no slogan and plays no voice")
	check(splash.state == BootSplash.State.TITLE and splash.music_playing(), "and reaches the title with the music")
	check(length < 3.0, "in under three seconds (%.2f)" % length)
	_unmount(splash)


## Web: nothing sounds before a press, and the press waits for the page's loading screen.
func _test_web_gate() -> void:
	var gate := [false]
	var splash := await _mount({"is_web": true, "opening_done": func() -> bool: return gate[0]})
	var prompt := splash.get_node("%Prompt") as Label
	check_eq(splash.state, BootSplash.State.WAIT_PAGE, "Web: the splash waits for the page's loading screen")
	check(not prompt.visible and not (splash.get_node("%Dim") as Control).visible, "showing the plain key art it settles on")
	await _key(KEY_SPACE)
	check_eq(splash.state, BootSplash.State.WAIT_PAGE, "A key under the loading screen starts nothing")
	gate[0] = true
	await ticks(2)
	check_eq(splash.state, BootSplash.State.PRESS, "Then it asks for a press")
	check(prompt.visible and prompt.text == "Nhấn để bắt đầu" and (splash.get_node("%Dim") as Control).visible, "with \"Nhấn để bắt đầu\" over the dimmed picture")
	check(prompt.get_theme_font(&"font").resource_path.contains("uiters_pixel"), "in Uiters Pixel")
	var blinked := false
	for i in 90:
		await ticks(1)
		blinked = blinked or not prompt.visible
	check(blinked, "The prompt blinks")
	check(splash.state == BootSplash.State.PRESS and not splash.music_playing(), "Without a press nothing starts and nothing sounds")
	var started := record(splash.intro_started)
	await _click()
	check_eq(splash.state, BootSplash.State.INTRO, "A click starts the intro")
	check_eq(started, [[&"full"]], "intro_started names the full intro")
	check(not prompt.visible, "and takes the prompt away")
	_unmount(splash)
	var keyed := await _mount({"is_web": true, "opening_done": func() -> bool: return true})
	await ticks(2)
	await _key(KEY_SPACE)
	check_eq(keyed.state, BootSplash.State.INTRO, "Any key starts it too")
	_unmount(keyed)


## A click, ui_accept or ui_cancel during the intro goes to the title, and the music still comes in.
func _test_skip() -> void:
	for way: String in ["click", "ui_accept", "ui_cancel"]:
		var splash := await _mount()
		await _seconds(1.0)
		check_eq(splash.state, BootSplash.State.INTRO, "Still in the intro after a second (%s)" % way)
		if way == "click":
			await _click()
		else:
			await tap_action(StringName(way))
		check_eq(splash.state, BootSplash.State.TITLE, "%s skips to the title" % way)
		check(splash.title != null and splash.music_playing(), "with the music (%s)" % way)
		await _seconds(splash.config.shutter_seconds + 0.2)
		check((splash.get_node("%ShutterTop") as Control).offset_bottom == 0.0 and not (splash.get_node("%Dim") as Control).visible, "The light screen opens and the picture is clear (%s)" % way)
		check_eq(splash.logo_block, 0, "and the logo is gone (%s)" % way)
		_unmount(splash)


## The hosted title is the real one, its buttons wait for the light screen to open, and Bắt đầu takes the music down.
func _test_title_and_music() -> void:
	var splash := await _mount()
	var shown := record(splash.title_shown)
	await _seconds(0.5)
	await tap_action(&"ui_cancel")
	var title := splash.title
	check(title is TitleScreen and title.scene_file_path == BootSplash.TITLE_SCENE, "The title under the splash is title_screen.tscn itself")
	title.handle_navigation = false
	var panel := title.get_node("%Panel") as Control
	check(panel.position.y >= SCREEN_SIZE.y and shown.is_empty(), "Its buttons wait below while the splash's screen is still closed")
	await _seconds(splash.config.shutter_seconds + 1.0)
	check_eq(shown.size(), 1, "title_shown says when the picture is clear")
	check(panel.position.y < SCREEN_SIZE.y, "and then the buttons rise")
	check((title.get_node("%Start") as Button).has_focus(), "Bắt đầu has the focus")
	await _seconds(splash.config.music_fade_seconds)
	check(is_equal_approx(splash.music_db(), splash.config.music_db), "The music is at its level on the title")
	title.start_requested.emit()
	await _seconds(splash.config.music_out_seconds + 0.1)
	check(is_equal_approx(splash.music_db(), splash.config.music_silent_db), "Bắt đầu takes the music down")
	_unmount(splash)


## Coming back from the game in the same run (Đăng xuất): no press, no logo, the title with its music.
func _test_return_in_the_same_run() -> void:
	_forget()
	BootSplash.intro_played = true
	var started := [0]
	var splash := await _mount({"is_web": true, "opening_done": func() -> bool: return true}, true)
	splash.intro_started.connect(func(_animation: StringName) -> void: started[0] += 1)
	check_eq(splash.state, BootSplash.State.TITLE, "Back in the same run: straight to the title, also on the Web")
	check(splash.title != null and splash.music_playing(), "with the music")
	await _seconds(1.0)
	check(started[0] == 0 and not (splash.get_node("%Prompt") as Control).visible, "No press and no intro again")
	_unmount(splash)


## Before it plays, the splash loads the title and the shell, and keeps them for the title's Bắt đầu.
func _test_preload() -> void:
	var splash := await _mount({"preload_scenes": true})
	check_eq(splash.preloaded(), PackedStringArray([BootSplash.TITLE_SCENE, TitleScreen.GAME_SCENE]), "The title and the shell are loaded ahead")
	check(ResourceLoader.has_cached(TitleScreen.GAME_SCENE), "so the title's own load of the shell is a cache hit")
	await tap_action(&"ui_cancel")
	check(splash.title != null, "The title comes from that load")
	_unmount(splash)
