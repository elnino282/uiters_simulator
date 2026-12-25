class_name BootSplash
extends Control
## The game's first scene (PD-071): a white screen with the UIT logo in its middle, no
## frame; a voice reads the slogan while its words show under the logo in the logo's blue; the music comes in under
## the voice; the screen opens on the title. What plays and when is in BootSplashConfig (data/boot/boot_splash.tres);
## the AnimationPlayer's animations are built from it.
## Web: this screen is the continuation of the page's loading screen (web/shell.html), which shows the same logo at
## the same place and lets it resolve from blocks with the download. So here the logo is already whole, and since the
## browser plays no sound before a press, "Nhấn để bắt đầu" blinks where the slogan will be. Android also starts
## with the complete logo after its launch screen. The logo resolves here on desktop.
## The press is also the title's Bắt đầu (ONB-02, owner 2026-12-11): the intro ends in the game, not on the title. The
## slogan plays on the first start on Web and desktop (SEEN_KEY in LocalSettings). Android plays it once per process.
## A later Web press goes straight into the game. On a native build a click or ui_accept during the intro goes into
## the game too, ui_cancel (and Back) skips to the title, and an intro nobody pressed in ends on the title.
## Later desktop launches open on the title.
## The title screen is not changed: it is loaded here and added under TitleHost, so the music this scene owns plays
## on over it without an autoload. Bắt đầu on the title takes the music down; the title then changes the scene and
## this one goes with it. Coming back in the same run (Đăng xuất) skips the press and the intro.
## Web and desktop load the title and the game shell before the intro, after this screen's first frame: the load holds
## the main thread for seconds. Android loads each scene when entering it
## so the logo and voice can start while the heavier scenes are still unloaded. The splash also opens a short
## connection to wake up the server route; NetClient owns the real connection.

signal intro_started(animation: StringName)
signal title_shown
## The press went for the game (ONB-02): the shell loads next, without the title.
signal game_requested

enum State { WAIT_PAGE, PRESS, INTRO, TITLE, GAME }

const WINDOW_TITLE := "UITERS"
const TITLE_SCENE := "res://scenes/ui/title_screen.tscn"
## Full desktop intro and the voice-led intro after a Web or Android launch screen.
const INTRO := &"intro"
const INTRO_WEB := &"intro_web"
const LIBRARY := &"boot"
## True in the page once its loading screen (web/shell.html) is gone; a page without one counts as done. Asked as
## 1 or 0: JavaScriptBridge.eval hands a JavaScript boolean back as an integer, so comparing it with `true` never holds.
const PAGE_DONE_JS := "(window.uitersOpening === undefined || window.uitersOpeningDone === true) ? 1 : 0"
## The light screen closes in steps of this many pixels, as the title's ink shutter does.
const SHUTTER_STEP := 20.0
## Web, in the prompt's place while the scenes load: the line the page's loading screen ends on (web/shell.html).
const LOADING_TEXT := "Đang khởi động…"
## The load starts in this frame of the run: the engine draws its first one inside the page's own start-up, so on the Web
## only the second reaches the screen.
const FRAMES_BEFORE_LOAD := 3
## Seconds the prompt is shown, then hidden, while it waits for the press.
const PROMPT_BLINK := 0.6
## A gap this long between two frames (a tab in the background, a slow load) hides which probe opened first, or outlasts
## them: they start again, up to PROBE_TRIES times in all.
const PROBE_STALL_MS := 250
const PROBE_TRIES := 3
## Set on Web and desktop once the intro has started on this device (ONB-02).
const SEEN_SECTION := "boot"
const SEEN_KEY := "intro_seen"

## True once the intro has played in this run of the game: coming back from the game skips it.
static var intro_played: bool = false

@export var config: BootSplashConfig
## Where the saved volumes are (tests use their own file).
@export var settings_path: String = LocalSettings.DEFAULT_PATH
## Off: the title and shell load on entry as on Android (tests).
@export var preload_scenes: bool = true
## Off: game_requested is only emitted; the scene stays (tests).
@export var handle_navigation: bool = true

## A Web build waits for a press before any sound (tests set it).
var is_web: bool = OS.has_feature("web")
## Android plays the intro on each fresh launch (tests set it).
var is_android: bool = MobilePlatform.is_android()
## Tells whether the page's loading screen is gone; _ready sets page_opening_done unless a test gave its own.
var opening_done: Callable
## The server to probe; empty probes nothing. Set from NetConfig in _ready unless a test set it first.
var probe_url: String = "?"
var state: State = State.WAIT_PAGE
## True once a probe connection opened. When the server has a second address (PD-126) both are probed, and the first to
## open tells NetClient which way to go (NetConfig.own_address_first).
var server_seen: bool = false
var title: TitleScreen
## How many times the voice was started (tests).
var voice_plays: int = 0

## 0 open … 1 closed: two white bars from the top and the bottom, in SHUTTER_STEP steps.
var shutter: float = 0.0:
	set(value):
		shutter = value
		if is_node_ready():
			var half := ceilf(size.y / 2.0 / SHUTTER_STEP) * SHUTTER_STEP
			var stepped := snappedf(clampf(value, 0.0, 1.0) * half, SHUTTER_STEP)
			_shutter_top.offset_bottom = stepped
			_shutter_bottom.offset_top = -stepped
## The logo's block size in texels; 0 hides it.
var logo_block: int = 0:
	set(value):
		logo_block = value
		if is_node_ready():
			_logo.modulate = Color.WHITE if value > 0 else Color.TRANSPARENT
			(_logo.material as ShaderMaterial).set_shader_parameter(&"block", float(maxi(value, 1)))

## The title and the shell are loading ahead: no press yet.
var _loading: bool = false
var _blink: float = 0.0
var _title_revealed: bool = false
## True once the player pressed for the game: the intro then ends in it.
var _to_game: bool = false
## The probes still open, by address; the second address comes first, so it wins a draw.
var _probes: Dictionary[String, WebSocketPeer] = {}
var _probe_time: float = 0.0
var _probe_tries: int = 0
var _polled_at_ms: int = 0
## Kept so that the title's own load of the shell at Bắt đầu is a cache hit.
var _preloaded: Dictionary[String, PackedScene] = {}

@onready var _prompt: Label = %Prompt
@onready var _title_host: Control = %TitleHost
@onready var _shutter_top: ColorRect = %ShutterTop
@onready var _shutter_bottom: ColorRect = %ShutterBottom
@onready var _logo: TextureRect = %Logo
@onready var _slogan: Label = %Slogan
@onready var _player: AnimationPlayer = %Anim
@onready var _voice: AudioStreamPlayer = %Voice
@onready var _music: AudioStreamPlayer = %Music


func _ready() -> void:
	# The window and the browser tab carry the game's name; `application/config/name` stays as it is, because the
	# user-data folder is named after it.
	get_window().title = WINDOW_TITLE
	MobilePlatform.configure_back_handling(get_tree())
	WindowFit.apply(get_window())
	SettingsPage.apply_saved(LocalSettings.new(settings_path))
	_prompt.text = config.press_text
	_slogan.text = config.slogan()
	_slogan.visible_characters = 0
	_voice.stream = config.voice
	_music.stream = config.music
	# Loops by starting again. The scene plays it as a stream: a Web sample would unpack the whole song into memory.
	_music.finished.connect(_music.play)
	_music.volume_db = config.music_silent_db
	logo_block = 0
	shutter = 1.0
	_build_animations()
	if not opening_done.is_valid():
		opening_done = page_opening_done
	if preload_scenes and not is_android:
		await _load_ahead()
	if probe_url == "?":
		# A headless run has no player to warm a route up for.
		probe_url = "" if DisplayServer.get_name() == "headless" else NetConfig.server_url()
	_start_probe()
	if intro_played:
		_finish()
	elif is_web:
		logo_block = 1
	elif not is_android and intro_seen():
		_finish()
	else:
		begin_intro()


## Loads the title and the shell once the screen has been drawn.
func _load_ahead() -> void:
	_loading = true
	if is_web and not intro_played:
		logo_block = 1
		_prompt.text = LOADING_TEXT
		_prompt.show()
	for i in FRAMES_BEFORE_LOAD:
		await get_tree().process_frame
	for path: String in [TITLE_SCENE, TitleScreen.GAME_SCENE]:
		_preloaded[path] = load(path) as PackedScene
	_prompt.hide()
	_prompt.text = config.press_text
	_loading = false


func _process(delta: float) -> void:
	WindowFit.apply(get_window())
	_poll_probe(delta)
	match state:
		State.WAIT_PAGE:
			if is_web and not _loading and opening_done.call():
				state = State.PRESS
				_prompt.show()
				_blink = 0.0
		State.PRESS:
			_blink += delta
			_prompt.visible = fmod(_blink, PROMPT_BLINK * 2.0) < PROMPT_BLINK


func _input(event: InputEvent) -> void:
	if state == State.PRESS and _is_press(event):
		get_viewport().set_input_as_handled()
		_to_game = true
		if intro_seen():
			_finish()
		else:
			begin_intro()
	elif state == State.INTRO and (_is_click(event) or event.is_action_pressed(&"ui_accept")):
		get_viewport().set_input_as_handled()
		_to_game = true
		skip()
	elif state == State.INTRO and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		skip()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready() and state != State.TITLE:
		if not MobilePlatform.claim_go_back_request():
			return
		if state == State.INTRO:
			skip()
		elif OS.has_feature("web"):
			MobilePlatform.release_web_back()
		else:
			get_tree().quit()


## Starts the intro with a full logo when the launch screen showed it already.
func begin_intro() -> void:
	if state == State.INTRO or state == State.TITLE:
		return
	state = State.INTRO
	_prompt.hide()
	if not is_android:
		LocalSettings.new(settings_path).set_value(SEEN_SECTION, SEEN_KEY, true)
	var show_complete_logo := is_web or is_android
	if show_complete_logo:
		logo_block = 1
	var animation := INTRO_WEB if show_complete_logo else INTRO
	_player.play(LIBRARY + &"/" + animation)
	intro_started.emit(animation)


## Leaves the intro for the title now; the music still comes in.
func skip() -> void:
	if state == State.INTRO:
		# pause(), not stop(): stop() puts the tracks back to their first values, and the screen must open from where it is.
		_player.pause()
		_voice.stop()
		_finish()


## True once the intro has started on this device (ONB-02).
func intro_seen() -> bool:
	return bool(LocalSettings.new(settings_path).value(SEEN_SECTION, SEEN_KEY, false))


func music_playing() -> bool:
	return _music.playing


func music_db() -> float:
	return _music.volume_db


func shown_slogan() -> String:
	return _slogan.text.substr(0, maxi(_slogan.visible_characters, 0))


func preloaded() -> PackedStringArray:
	return PackedStringArray(_preloaded.keys())


func page_opening_done() -> bool:
	return not is_web or int(JavaScriptBridge.eval(PAGE_DONE_JS, true)) == 1


static func _is_click(event: InputEvent) -> bool:
	return (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)


static func _is_press(event: InputEvent) -> bool:
	return _is_click(event) or (event is InputEventKey and event.pressed and not event.echo) \
			or event.is_action_pressed(&"ui_accept")


## Both animations from the config: a track on this node's `logo_block`, one on the music's volume, and calls for
## the voice, the slogan's parts, the music and the end.
func _build_animations() -> void:
	var library := AnimationLibrary.new()
	library.add_animation(INTRO, _build(config.logo_blocks, config.logo_hold_seconds))
	var complete_logo_hold := 0.0 if is_android else config.logo_hold_seconds
	library.add_animation(INTRO_WEB, _build(PackedInt32Array(), complete_logo_hold))
	_player.add_animation_library(LIBRARY, library)


func _build(blocks: PackedInt32Array, logo_hold_seconds: float) -> Animation:
	var animation := Animation.new()
	var here := NodePath(".")
	var time := 0.0
	if not blocks.is_empty():
		var logo_track := animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(logo_track, ^".:logo_block")
		animation.value_track_set_update_mode(logo_track, Animation.UPDATE_DISCRETE)
		for block in blocks:
			animation.track_insert_key(logo_track, time, block)
			time += config.logo_step_seconds
	time += logo_hold_seconds
	# A track of its own: the slogan's first part has the same time, and a track holds one key per time.
	var voice_track := animation.add_track(Animation.TYPE_METHOD)
	animation.track_set_path(voice_track, here)
	animation.track_insert_key(voice_track, time, {"method": &"_play_voice", "args": []})
	var calls := animation.add_track(Animation.TYPE_METHOD)
	animation.track_set_path(calls, here)
	var shown := 0
	for index in config.slogan_parts.size():
		shown += config.slogan_parts[index].length()
		animation.track_insert_key(calls, time + config.slogan_cues[index], {"method": &"_show_slogan", "args": [shown]})
	var music_at := time + maxf(config.voice_seconds - config.music_lead_seconds, 0.0)
	animation.track_insert_key(calls, music_at, {"method": &"_start_music", "args": []})
	var volume := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(volume, ^"Music:volume_db")
	animation.track_insert_key(volume, 0.0, config.music_silent_db)
	animation.track_insert_key(volume, music_at, config.music_silent_db)
	animation.track_insert_key(volume, music_at + config.music_fade_seconds, config.music_db)
	var end := music_at + config.music_fade_seconds + config.end_hold_seconds
	animation.track_insert_key(calls, end, {"method": &"_finish", "args": []})
	animation.length = end + 0.1
	return animation


func _play_voice() -> void:
	voice_plays += 1
	_voice.play()


func _show_slogan(characters: int) -> void:
	_slogan.visible_characters = characters


func _start_music() -> void:
	if not _music.playing:
		_music.play()


## The title goes under the closed light screen, the logo and the slogan leave, and the screen opens on it.
func _finish() -> void:
	if state == State.TITLE or state == State.GAME:
		return
	intro_played = true
	if _to_game:
		_enter_game()
		return
	state = State.TITLE
	_prompt.hide()
	logo_block = 0
	_slogan.visible_characters = 0
	_start_music()
	create_tween().tween_property(_music, ^"volume_db", config.music_db, config.music_fade_seconds * 0.5)
	var packed: PackedScene = _preloaded.get(TITLE_SCENE, null)
	if packed == null:
		packed = load(TITLE_SCENE) as PackedScene
	title = packed.instantiate() as TitleScreen
	# The title's buttons rise only when the light screen has opened on them.
	title.opening_done = func() -> bool: return _title_revealed
	title.start_requested.connect(_on_title_start)
	_title_host.add_child(title)
	# From where it is: a skip in the first moments finds it half closed.
	var opening := create_tween()
	opening.tween_property(self, ^"shutter", 0.0, config.shutter_seconds * shutter)
	opening.tween_callback(func() -> void:
		_title_revealed = true
		title_shown.emit())


## The press was for the game (ONB-02): the shell loads under the closed light screen, without the title.
func _enter_game() -> void:
	state = State.GAME
	_prompt.hide()
	game_requested.emit()
	if handle_navigation:
		if is_android:
			shutter = 1.0
			logo_block = 1
			_slogan.visible_characters = 0
			_prompt.text = "Đang tải game…"
			_prompt.show()
			await get_tree().process_frame
			await get_tree().process_frame
		TitleScreen.enter_game(get_tree())


## Bắt đầu: the music goes down while the title's shutter closes.
func _on_title_start() -> void:
	create_tween().tween_property(_music, ^"volume_db", config.music_silent_db, config.music_out_seconds)


## One short WebSocket connection to each address of the game server: it wakes DNS and TLS up before NetClient's own
## connection, and finds the shorter way.
func _start_probe() -> void:
	if probe_url.is_empty():
		return
	NetConfig.own_address_first = false
	_probe_tries += 1
	_probe_time = 0.0
	_polled_at_ms = Time.get_ticks_msec()
	for url: String in [NetConfig.fast_url(probe_url), probe_url]:
		var probe := WebSocketPeer.new()
		if not url.is_empty() and probe.connect_to_url(url) == OK:
			_probes[url] = probe


func _poll_probe(delta: float) -> void:
	var now := Time.get_ticks_msec()
	var stalled := now - _polled_at_ms > PROBE_STALL_MS
	_polled_at_ms = now
	if stalled and not server_seen and not _probes.is_empty() and _probe_tries < PROBE_TRIES:
		for probe: WebSocketPeer in _probes.values():
			probe.close()
		_probes.clear()
		_start_probe()
		return
	_probe_time += delta
	for url: String in _probes.keys():
		var probe := _probes[url]
		probe.poll()
		match probe.get_ready_state():
			WebSocketPeer.STATE_OPEN:
				if not server_seen:
					server_seen = true
					NetConfig.own_address_first = url == probe_url
				probe.close()
			WebSocketPeer.STATE_CLOSED:
				_probes.erase(url)
				continue
		if _probe_time > config.probe_timeout_seconds:
			probe.close()
			_probes.erase(url)
