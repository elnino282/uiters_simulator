extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/boot_splash_test.gd
## Boot splash (PD-071): its config, the look (light screen, unframed logo, blue text), the intro on a desktop build,
## the Web press gate that continues the page's loading screen, the press that goes into the game and the slogan on the
## first start on Web and desktop (ONB-02) and every cold start on Android, skipping, the hosted title and music,
## coming back in the same run, and the project's main scene.

const SPLASH := "res://scenes/boot/splash.tscn"
const CONFIG := "res://data/boot/boot_splash.tres"
const SHELL := "res://web/shell.html"
const TEST_SETTINGS := "user://test_boot_settings.cfg"
const SCREEN_SIZE := Vector2(640, 360)
const SLOGAN := "CHỌN UIT, CHỌN ĐỂ DẪN ĐẦU"
## White: the owner's choice for the splash and the loading page (2026-11-25), outside the UI palette on purpose.
const GROUND := "ffffff"
const LOGO_BLUE := "0954d3"
## Where the logo stands in the 640 x 360 view; the page's loading screen draws it at the same place.
const LOGO_RECT := Rect2(276, 104, 88, 88)

## A script error ends a coroutine silently, so the summary alone cannot prove the suite finished.
var _done: bool = false


func run_tests() -> void:
	_test_config()
	_test_project()
	_test_loading_page()
	await _test_look()
	await _test_desktop_intro()
	await _test_web_gate()
	await _test_press_into_the_game()
	await _test_slogan_once()
	await _test_android_slogan()
	await _test_android_loading_feedback()
	await _test_skip()
	await _test_title_and_music()
	await _test_return_in_the_same_run()
	await _test_preload()
	await _test_first_address()
	_forget()
	_done = true
	check(_done, "The suite ran to its end")


func _forget() -> void:
	BootSplash.intro_played = false
	if FileAccess.file_exists(TEST_SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


## A fresh run unless `keep` is set; no probe and no loading ahead unless asked.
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
	splash.handle_navigation = false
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
	check_eq(BootSplash.WINDOW_TITLE, "UITERS", "The window and the browser tab are titled with the game's name")
	check_eq(config.slogan_parts.size(), 3, "in three parts, one for each phrase of the voice")
	check(config.voice != null and config.music != null, "The voice and the music are set")
	check(config.music.get_length() > 240.0, "The music is the whole song")
	var broken := config.duplicate() as BootSplashConfig
	broken.slogan_cues = PackedFloat32Array([0.0, 0.5])
	broken.logo_blocks = PackedInt32Array([8, 4])
	check(broken.problems().size() >= 2, "A config with missing cues or a logo that never reaches 1 says so")


func _test_project() -> void:
	check_eq(ProjectSettings.get_setting("application/run/main_scene"), SPLASH, "The game starts on the boot splash")
	check_eq(PauseMenu.TITLE_SCENE, SPLASH, "Leaving the game comes back through it, for the title's music")
	check_eq(BootSplash.TITLE_SCENE, "res://scenes/ui/title_screen.tscn", "The splash opens the unchanged title screen")


## The page's loading screen is the same picture: the same logo place, ground colour and block sizes.
func _test_loading_page() -> void:
	var page := FileAccess.get_file_as_string(SHELL)
	var config := load(CONFIG) as BootSplashConfig
	check(page.contains("const LOGO = { x: %d, y: %d, size: %d };" % [int(LOGO_RECT.position.x), int(LOGO_RECT.position.y), int(LOGO_RECT.size.x)]), "The loading page draws the logo where the splash has it")
	var blocks := ", ".join(Array(config.logo_blocks).map(func(block: int) -> String: return str(block)))
	check(page.contains("const BLOCKS = [%s];" % blocks), "in the splash's block sizes")
	check(page.contains("#" + GROUND) and page.contains("#" + LOGO_BLUE), "on the same ground, with the same blue")
	check(not page.contains("hero.webp"), "The photo is gone from the loading page")


func _test_look() -> void:
	var splash := await _mount({"is_web": true, "opening_done": func() -> bool: return false})
	var top := splash.get_node("%ShutterTop") as ColorRect
	var logo := splash.get_node("%Logo") as Control
	var slogan := splash.get_node("%Slogan") as Label
	var prompt := splash.get_node("%Prompt") as Label
	check(top.offset_bottom == 180.0 and (splash.get_node("%ShutterBottom") as ColorRect).offset_top == -180.0, "A light screen covers everything from the first frame")
	check_eq(top.color.to_html(false), GROUND, "in white, the logo's own ground: no frame round the logo")
	check_eq(logo.get_global_rect(), LOGO_RECT, "The logo stands in the middle, a little above the centre")
	check(splash.get_node_or_null("%Dim") == null and splash.get_node_or_null("Backdrop") == null, "No photo, no key art and no dark layer in the splash")
	for label: Label in [slogan, prompt]:
		check_eq(label.get_theme_color(&"font_color").to_html(false), LOGO_BLUE, "%s is in the logo's blue" % label.name)
		check(label.get_theme_font(&"font").resource_path.contains("uiters_pixel_bold") and label.get_theme_font_size(&"font_size") == 16, "%s is in the pixel display font at 16 px, like the logo's letters" % label.name)
	check_eq(prompt.get_rect(), slogan.get_rect(), "The press prompt stands where the slogan will be")
	_unmount(splash)


## A desktop build: no loading page and no press; the logo resolves here, then the voice, the music and the title.
func _test_desktop_intro() -> void:
	var splash := await _mount()
	var config := splash.config
	check_eq(splash.state, BootSplash.State.INTRO, "Desktop: the intro starts without a press")
	check(not (splash.get_node("%Prompt") as Control).visible, "and shows no \"Nhấn để bắt đầu\"")
	check_eq((splash.get_node("%Anim") as AnimationPlayer).current_animation, "boot/intro", "It plays the whole intro")
	check(splash.logo_block > 1 and (splash.get_node("%Logo") as Control).modulate.a == 1.0, "The logo appears in large blocks")
	var first := splash.logo_block
	await _seconds(config.logo_step_seconds * float(config.logo_blocks.size()))
	check(splash.logo_block == 1 and first > 1, "and steps down to its own pixels")
	check(splash.shown_slogan() == "" and splash.voice_plays == 0, "No slogan and no voice yet")
	await _seconds(config.logo_hold_seconds + 0.1)
	check_eq(splash.shown_slogan(), "CHỌN UIT,", "The first words show when the voice starts")
	check_eq(splash.voice_plays, 1, "and the voice itself was started")
	await _seconds(config.slogan_cues[1])
	check_eq(splash.shown_slogan(), "CHỌN UIT, CHỌN", "the next with the second phrase")
	await _seconds(config.slogan_cues[2] - config.slogan_cues[1])
	check_eq(splash.shown_slogan(), SLOGAN, "and the whole line with the third")
	check(not splash.music_playing(), "The music waits for the end of the voice")
	await _seconds(config.voice_seconds - config.slogan_cues[2])
	check(splash.music_playing(), "The music comes in under the end of the voice")
	check(splash.music_db() < config.music_db, "from low")
	await _seconds(config.music_fade_seconds + config.end_hold_seconds + config.shutter_seconds + 0.3)
	check_eq(splash.state, BootSplash.State.TITLE, "The intro ends on the title")
	check(splash.title != null and splash.title.get_parent() == splash.get_node("%TitleHost"), "which the splash hosts under its light screen")
	check_eq((splash.get_node("%ShutterTop") as Control).offset_bottom, 0.0, "The light screen has opened on it")
	check(splash.logo_block == 0 and splash.shown_slogan() == "", "The logo and the slogan are gone")
	check(splash.music_playing() and is_equal_approx(splash.music_db(), config.music_db), "The music plays on at its level")
	check(BootSplash.intro_played, "This run remembers that the intro played")
	check(splash.intro_seen(), "and the device that it was seen (ONB-02)")
	_unmount(splash)


## Web: the splash continues the page's loading screen (logo already whole), and nothing sounds before a press.
func _test_web_gate() -> void:
	var gate := [false]
	var splash := await _mount({"is_web": true, "opening_done": func() -> bool: return gate[0]})
	var prompt := splash.get_node("%Prompt") as Label
	check_eq(splash.state, BootSplash.State.WAIT_PAGE, "Web: the splash waits for the page's loading screen")
	check(splash.logo_block == 1 and (splash.get_node("%Logo") as Control).modulate.a == 1.0, "with the logo already whole, as the loading page leaves it")
	check(not prompt.visible, "and no prompt yet")
	await _key(KEY_SPACE)
	check_eq(splash.state, BootSplash.State.WAIT_PAGE, "A key under the loading screen starts nothing")
	gate[0] = true
	await ticks(2)
	check_eq(splash.state, BootSplash.State.PRESS, "Then it asks for a press")
	check(prompt.visible and prompt.text == "NHẤN ĐỂ BẮT ĐẦU", "with \"Nhấn để bắt đầu\" under the logo")
	var blinked := false
	for i in 90:
		await ticks(1)
		blinked = blinked or not prompt.visible
	check(blinked, "The prompt blinks")
	check(splash.state == BootSplash.State.PRESS and not splash.music_playing() and splash.voice_plays == 0, "Without a press nothing starts and nothing sounds")
	var started := record(splash.intro_started)
	await _click()
	check_eq(splash.state, BootSplash.State.INTRO, "A click starts the intro")
	check_eq(started, [[&"intro_web"]], "the one without the logo's blocks")
	check(not prompt.visible and splash.logo_block == 1, "The prompt goes and the logo stays as it is")
	await _seconds(splash.config.logo_hold_seconds + 0.1)
	check(splash.voice_plays == 1 and splash.shown_slogan() == "CHỌN UIT,", "The voice and the slogan start in the prompt's place")
	_unmount(splash)
	var keyed := await _mount({"is_web": true, "opening_done": func() -> bool: return true})
	await ticks(2)
	await _key(KEY_SPACE)
	check_eq(keyed.state, BootSplash.State.INTRO, "Any key starts it too")
	_unmount(keyed)


## ONB-02: on the Web the press is the start of the game: the first start plays the whole intro, then the shell loads
## without the title.
func _test_press_into_the_game() -> void:
	var splash := await _mount({"is_web": true, "opening_done": func() -> bool: return true})
	await ticks(2)
	var games := record(splash.game_requested)
	await _click()
	check_eq(splash.state, BootSplash.State.INTRO, "The first press on the device plays the intro")
	check(splash.intro_seen(), "and the device remembers it")
	var animation := (splash.get_node("%Anim") as AnimationPlayer).get_animation(&"boot/intro_web")
	await _seconds(animation.length * 0.5)
	check(games.is_empty(), "The intro is not cut short")
	await _seconds(animation.length * 0.5 + 0.3)
	check(splash.voice_plays == 1 and splash.state == BootSplash.State.GAME, "It ends in the game")
	check(games.size() == 1 and splash.title == null, "without the title and its Bắt đầu")
	_unmount(splash)


## ONB-02: Web and desktop play the slogan in full on the first start. Later the Web press goes into the game
## and a desktop build opens on the title.
func _test_slogan_once() -> void:
	var first := await _mount({"is_web": true, "opening_done": func() -> bool: return true})
	await ticks(2)
	await _click()
	await _seconds(first.config.logo_hold_seconds + 0.2)
	check_eq(first.voice_plays, 1, "The first start plays the voice")
	_unmount(first)
	check_eq(LocalSettings.new(TEST_SETTINGS).value(BootSplash.SEEN_SECTION, BootSplash.SEEN_KEY, false), true, "A \"seen\" flag is kept on the device")
	BootSplash.intro_played = false
	var later := await _mount({"is_web": true, "opening_done": func() -> bool: return true}, true)
	await ticks(2)
	check_eq(later.state, BootSplash.State.PRESS, "A later start still waits for the press, for the sound")
	var games := record(later.game_requested)
	var started := record(later.intro_started)
	await _click()
	check(later.state == BootSplash.State.GAME and games.size() == 1, "and that one press goes into the game")
	await _seconds(later.config.logo_hold_seconds + 0.2)
	check(started.is_empty() and later.voice_plays == 0 and later.shown_slogan() == "", "without the intro, the voice or the slogan")
	_unmount(later)
	BootSplash.intro_played = false
	var desktop := await _mount({}, true)
	check(desktop.state == BootSplash.State.TITLE and desktop.title != null, "A later desktop start opens on the title")
	check(desktop.voice_plays == 0, "without the voice")
	_unmount(desktop)


func _test_android_slogan() -> void:
	_forget()
	# An older Android APK may already have saved this flag.
	LocalSettings.new(TEST_SETTINGS).set_value(BootSplash.SEEN_SECTION, BootSplash.SEEN_KEY, true)
	var splash := await _mount({"is_android": true, "preload_scenes": true}, true)
	check(splash.preloaded().is_empty(), "Android does not preload the title or shell before the first frame")
	check_eq(splash.state, BootSplash.State.INTRO, "Android cold start plays the intro even with a saved seen flag")
	check_eq(splash.logo_block, 1, "Android starts the intro with the complete logo")
	var player := splash.get_node("%Anim") as AnimationPlayer
	check_eq(player.current_animation, &"boot/intro_web", "Android uses the intro without the repeated logo animation")
	var config := splash.config
	check_eq(splash.shown_slogan(), "CHỌN UIT,", "The first words are visible from the opening frames on Android")
	check_eq(splash.voice_plays, 1, "The voice starts with the first words on Android")
	await _seconds(config.slogan_cues[config.slogan_cues.size() - 1] + 0.1)
	check_eq(splash.shown_slogan(), SLOGAN, "The Android cold start displays the complete slogan")
	check_eq(splash.voice_plays, 1, "The Android cold start plays the voice once")
	var intro := player.get_animation(&"boot/intro_web")
	await _seconds(intro.length)
	check(splash.state == BootSplash.State.TITLE and splash.title != null, "Android loads the title when the intro finishes")
	_unmount(splash)

	var returned := await _mount({"is_android": true}, true)
	check_eq(returned.state, BootSplash.State.TITLE, "Returning to the Android title in the same run skips the intro")
	check_eq(returned.voice_plays, 0, "Returning to the Android title does not replay the voice")
	_unmount(returned)


func _test_android_loading_feedback() -> void:
	var splash := await _mount({"is_android": true, "handle_navigation": true})
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	splash._input(touch)
	var prompt := splash.get_node("%Prompt") as Label
	check(splash.state == BootSplash.State.GAME and prompt.visible, "An Android tap to skip shows loading before entering the game")
	_unmount(splash)

	var titled := await _mount({"is_android": true})
	titled.skip()
	var title := titled.title
	title.is_android = true
	title.animate = false
	title._on_start_pressed()
	check((title.get_node("%Loading") as Label).visible, "Android Bắt đầu shows a loading label before loading the shell")
	_unmount(titled)


## A click or ui_accept during a desktop intro goes into the game (ONB-02); ui_cancel skips to the title, and the music
## still comes in.
func _test_skip() -> void:
	for way: String in ["click", "ui_accept"]:
		var splash := await _mount()
		var games := record(splash.game_requested)
		await _seconds(1.0)
		if way == "click":
			await _click()
		else:
			await tap_action(StringName(way))
		check(splash.state == BootSplash.State.GAME and games.size() == 1 and splash.title == null, "%s during the intro goes into the game" % way)
		_unmount(splash)
	for way: String in ["ui_cancel"]:
		var splash := await _mount()
		await _seconds(1.0)
		check_eq(splash.state, BootSplash.State.INTRO, "Still in the intro after a second (%s)" % way)
		await tap_action(StringName(way))
		check_eq(splash.state, BootSplash.State.TITLE, "%s skips to the title" % way)
		check(splash.title != null and splash.music_playing(), "with the music (%s)" % way)
		await _seconds(splash.config.shutter_seconds + 0.2)
		check_eq((splash.get_node("%ShutterTop") as Control).offset_bottom, 0.0, "The light screen opens on the title (%s)" % way)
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
	title.apply_platform(true)
	title.set_touch_enabled(true)
	await _seconds(splash.config.shutter_seconds + 1.0)
	check_eq(shown.size(), 1, "title_shown says when the picture is clear")
	check(panel.position.y < SCREEN_SIZE.y, "and then the buttons rise")
	check_eq(panel.get_rect().end.y, SCREEN_SIZE.y - 8.0, "Web title keeps its bottom margin after buttons grow for touch during the opening")
	check((title.get_node("%Start") as Button).has_focus(), "Bắt đầu has the focus")
	await _seconds(splash.config.music_fade_seconds)
	check(is_equal_approx(splash.music_db(), splash.config.music_db), "The music is at its level on the title")
	check((splash.get_node("%Music") as AudioStreamPlayer).finished.is_connected((splash.get_node("%Music") as AudioStreamPlayer).play), "When the music ends it starts again")
	check_eq((splash.get_node("%Music") as AudioStreamPlayer).playback_type, AudioServer.PLAYBACK_TYPE_STREAM, "The Web build does not unpack the whole song into memory")
	title.start_requested.emit()
	await _seconds(splash.config.music_out_seconds + 0.1)
	check(is_equal_approx(splash.music_db(), splash.config.music_silent_db), "Bắt đầu takes the music down")
	_unmount(splash)


## Coming back from the game in the same run (Đăng xuất): no press, no voice, the title with its music.
func _test_return_in_the_same_run() -> void:
	_forget()
	BootSplash.intro_played = true
	var started := [0]
	var splash := await _mount({"is_web": true, "opening_done": func() -> bool: return true}, true)
	splash.intro_started.connect(func(_animation: StringName) -> void: started[0] += 1)
	check_eq(splash.state, BootSplash.State.TITLE, "Back in the same run: straight to the title, also on the Web")
	check(splash.title != null and splash.music_playing(), "with the music")
	await _seconds(1.0)
	check(started[0] == 0 and splash.voice_plays == 0 and not (splash.get_node("%Prompt") as Control).visible, "No press, no intro and no voice again")
	check_eq((splash.get_node("%ShutterTop") as Control).offset_bottom, 0.0, "The light screen has opened")
	_unmount(splash)


## Before it plays, the splash loads the title and the shell, and keeps them for the title's Bắt đầu.
func _test_preload() -> void:
	var splash := await _mount({"preload_scenes": true})
	await ticks(2)
	check_eq(splash.preloaded(), PackedStringArray([BootSplash.TITLE_SCENE, TitleScreen.GAME_SCENE]), "The title and the shell are loaded ahead")
	check(ResourceLoader.has_cached(TitleScreen.GAME_SCENE), "so the title's own load of the shell is a cache hit")
	await tap_action(&"ui_cancel")
	check(splash.title != null, "The title comes from that load")
	_unmount(splash)


## PD-126: both addresses of the server are probed, and the first to open is the way the game goes.
func _test_first_address() -> void:
	var kept := [ProjectSettings.get_setting(NetConfig.FAST_SETTING), ProjectSettings.get_setting(NetConfig.FAST_OF_SETTING)]
	var server := NetTestSupport.start_server(self)
	var own := NetTestSupport.url(server)
	ProjectSettings.set_setting(NetConfig.FAST_OF_SETTING, own)
	ProjectSettings.set_setting(NetConfig.FAST_SETTING, "ws://127.0.0.1:1")
	var splash := await _mount({"probe_url": own})
	check(await NetTestSupport.wait_until(self, func() -> bool: return splash.server_seen), "One of the two addresses opens")
	check(NetConfig.own_address_first, "The server's own one, as the second leads nowhere")
	_unmount(splash)
	var client := NetTestSupport.make_client(self, "Own")
	var net := client.net as NetClient
	net.connect_to(own)
	check(not net._on_fast, "NetClient then goes by it at once")
	net.disconnect_from_server()
	ProjectSettings.set_setting(NetConfig.FAST_SETTING, own.replace("127.0.0.1", "localhost"))
	ProjectSettings.set_setting(NetConfig.FAST_OF_SETTING, "ws://127.0.0.1:1")
	splash = await _mount({"probe_url": "ws://127.0.0.1:1"})
	check(await NetTestSupport.wait_until(self, func() -> bool: return splash.server_seen), "The other way round one opens too")
	check(not NetConfig.own_address_first, "The second one, and the game goes by it")
	_unmount(splash)
	# Frames that stop, as in a tab in the background: the probes of before tell nothing.
	var silent := TCPServer.new()
	silent.listen(0, "127.0.0.1")
	var silent_url := "ws://127.0.0.1:%d" % silent.get_local_port()
	ProjectSettings.set_setting(NetConfig.FAST_SETTING, silent_url)
	ProjectSettings.set_setting(NetConfig.FAST_OF_SETTING, own)
	splash = await _mount({"probe_url": silent_url})
	check(splash._probe_tries == 1 and not splash.server_seen, "Without an answer and without a stall the probe goes on")
	splash.probe_url = own
	splash._polled_at_ms -= BootSplash.PROBE_STALL_MS * 4
	check(await NetTestSupport.wait_until(self, func() -> bool: return splash.server_seen), "After a stall it starts again")
	check(NetConfig.own_address_first and splash._probe_tries == 2, "And finds the address that opens")
	splash._polled_at_ms -= BootSplash.PROBE_STALL_MS * 4
	await ticks(2)
	check(splash._probe_tries == 2, "A stall after the answer changes nothing")
	_unmount(splash)
	splash = await _mount({"probe_url": silent_url})
	for i in BootSplash.PROBE_TRIES + 2:
		splash._polled_at_ms -= BootSplash.PROBE_STALL_MS * 4
		await ticks(1)
	check(splash._probe_tries == BootSplash.PROBE_TRIES, "It does not start again for ever")
	_unmount(splash)
	silent.stop()
	NetTestSupport.cleanup(server, [client])
	NetConfig.own_address_first = false
	ProjectSettings.set_setting(NetConfig.FAST_SETTING, kept[0])
	ProjectSettings.set_setting(NetConfig.FAST_OF_SETTING, kept[1])
	await process_frame
