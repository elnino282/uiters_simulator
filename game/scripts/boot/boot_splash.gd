class_name BootSplash
extends Control
## The game's first scene (PD-071): a light screen closes over the key art, the UIT logo appears on it in pixel
## blocks, a voice reads the slogan while its words show in time, the music comes in under the voice, and the screen
## opens on the title. The look is the owner's choice after two reviews (2026-11-25): a bright, plain screen in the
## UI's paper colour, the logo with no frame around it, and the slogan in the logo's own blue. What plays and when is in
## BootSplashConfig (data/boot/boot_splash.tres); the AnimationPlayer's two animations, "full" and "short", are built
## from it.
## Web: the browser plays no sound before a press, so the splash first shows "Nhấn để bắt đầu" over the dimmed key
## art, once the page's loading screen (web/shell.html) has settled its photo on it. A desktop build starts at once.
## A press, ui_accept or ui_cancel during the intro goes straight to the title, with the music.
## A device that has seen the intro (LocalSettings boot/intro_seen) gets the short one: logo and music.
## The title screen is not changed: it is loaded here and added under TitleHost, so the music this scene owns plays
## on over it without an autoload. Bắt đầu on the title takes the music down; the title then changes the scene and
## this one goes with it. Coming back in the same run (Đăng xuất) skips the press and the intro.
## Before it plays, the splash loads the title and the game shell, so that neither Bắt đầu nor the end of the intro
## stops for a load, and while it plays it opens one short connection to the game server to wake the route up; the
## real connection is still NetClient's. The loads are plain load() calls in _ready, before the first frame: on the
## Web the page's loading screen is still up then. ResourceLoader's threaded load was tried and dropped: loading the
## shell's scripts on a thread failed to resolve their classes ("Could not resolve external class member").

signal intro_started(animation: StringName)
signal title_shown

enum State { WAIT_PAGE, PRESS, INTRO, TITLE }

const TITLE_SCENE := "res://scenes/ui/title_screen.tscn"
const SETTINGS_SECTION := "boot"
const SEEN_KEY := "intro_seen"
const FULL := &"full"
const SHORT := &"short"
const LIBRARY := &"boot"
## True in the page once its loading screen (web/shell.html) is gone; a page without one counts as done. Asked as
## 1 or 0: JavaScriptBridge.eval hands a JavaScript boolean back as an integer, so comparing it with `true` never holds.
const PAGE_DONE_JS := "(window.uitersOpening === undefined || window.uitersOpeningDone === true) ? 1 : 0"
## The light screen closes in steps of this many pixels, as the title's ink shutter does.
const SHUTTER_STEP := 20.0
## Seconds the prompt is shown, then hidden, while it waits for the press.
const PROMPT_BLINK := 0.6

## True once the intro has played in this run of the game: coming back from the game skips it.
static var intro_played: bool = false

@export var config: BootSplashConfig
## Where the "seen" flag and the saved volumes are (tests use their own file).
@export var settings_path: String = LocalSettings.DEFAULT_PATH
## Off: the title is loaded when the intro ends and the shell when the title asks for it (tests).
@export var preload_scenes: bool = true

## A Web build waits for a press before any sound (tests set it).
var is_web: bool = OS.has_feature("web")
## Tells whether the page's loading screen is gone; _ready sets page_opening_done unless a test gave its own.
var opening_done: Callable
## The server to probe; empty probes nothing. Set from NetConfig in _ready unless a test set it first.
var probe_url: String = "?"
var state: State = State.WAIT_PAGE
## True once a probe connection opened.
var server_seen: bool = false
var title: TitleScreen
## How many times the voice was started (tests).
var voice_plays: int = 0

## 0 open … 1 closed: two paper-coloured bars from the top and the bottom, in SHUTTER_STEP steps.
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

var _blink: float = 0.0
var _title_revealed: bool = false
var _probe: WebSocketPeer
var _probe_time: float = 0.0
## Kept so that the title's own load of the shell at Bắt đầu is a cache hit.
var _preloaded: Dictionary[String, PackedScene] = {}

@onready var _dim: ColorRect = %Dim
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
	PixelScale.apply(get_window())
	SettingsPage.apply_saved(LocalSettings.new(settings_path))
	_prompt.text = config.press_text
	_slogan.text = config.slogan()
	_slogan.visible_characters = 0
	_voice.stream = config.voice
	_music.stream = config.music
	if config.music is AudioStreamOggVorbis:
		(config.music as AudioStreamOggVorbis).loop = true
	_music.volume_db = config.music_silent_db
	logo_block = 0
	shutter = 0.0
	_build_animations()
	if preload_scenes:
		for path: String in [TITLE_SCENE, TitleScreen.GAME_SCENE]:
			_preloaded[path] = load(path) as PackedScene
	if not opening_done.is_valid():
		opening_done = page_opening_done
	if probe_url == "?":
		# A headless run has no player to warm a route up for.
		probe_url = "" if DisplayServer.get_name() == "headless" else NetConfig.server_url()
	_start_probe()
	if intro_played:
		shutter = 1.0
		_finish()
	elif not is_web:
		begin_intro()


func _process(delta: float) -> void:
	PixelScale.apply(get_window())
	_poll_probe(delta)
	match state:
		State.WAIT_PAGE:
			if is_web and opening_done.call():
				state = State.PRESS
				_dim.show()
				_prompt.show()
				_blink = 0.0
		State.PRESS:
			_blink += delta
			_prompt.visible = fmod(_blink, PROMPT_BLINK * 2.0) < PROMPT_BLINK


func _input(event: InputEvent) -> void:
	if state == State.PRESS and _is_press(event):
		get_viewport().set_input_as_handled()
		begin_intro()
	elif state == State.INTRO and (_is_click(event) or event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		skip()


## Starts the intro: the short one on a device that has seen the full one.
func begin_intro() -> void:
	if state == State.INTRO or state == State.TITLE:
		return
	state = State.INTRO
	_dim.show()
	_prompt.hide()
	var seen := bool(LocalSettings.new(settings_path).value(SETTINGS_SECTION, SEEN_KEY, false))
	var animation := SHORT if seen else FULL
	_player.play(LIBRARY + &"/" + animation)
	intro_started.emit(animation)


## Leaves the intro for the title now; the music still comes in.
func skip() -> void:
	if state == State.INTRO:
		# pause(), not stop(): stop() puts the tracks back to their first values, and the screen must open from where it is.
		_player.pause()
		_voice.stop()
		_finish()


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


## Both animations from the config: tracks on this node's `shutter` and `logo_block`, on the music's volume, and
## calls for the voice, the slogan's parts, the music and the end.
func _build_animations() -> void:
	var library := AnimationLibrary.new()
	library.add_animation(FULL, _build(config.logo_blocks, config.logo_step_seconds, config.logo_hold_seconds, true))
	library.add_animation(SHORT, _build(config.short_logo_blocks, config.short_logo_step_seconds, config.short_hold_seconds, false))
	_player.add_animation_library(LIBRARY, library)


func _build(blocks: PackedInt32Array, step: float, hold: float, with_voice: bool) -> Animation:
	var animation := Animation.new()
	var here := NodePath(".")
	var shutter_track := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(shutter_track, ^".:shutter")
	animation.track_insert_key(shutter_track, 0.0, 0.0)
	animation.track_insert_key(shutter_track, config.shutter_seconds, 1.0)
	var logo_track := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(logo_track, ^".:logo_block")
	animation.value_track_set_update_mode(logo_track, Animation.UPDATE_DISCRETE)
	animation.track_insert_key(logo_track, 0.0, 0)
	var time := config.shutter_seconds
	for block in blocks:
		animation.track_insert_key(logo_track, time, block)
		time += step
	time += hold
	var calls := animation.add_track(Animation.TYPE_METHOD)
	animation.track_set_path(calls, here)
	var music_at := time
	if with_voice:
		# A track of its own: the slogan's first part has the same time, and a track holds one key per time.
		var voice_track := animation.add_track(Animation.TYPE_METHOD)
		animation.track_set_path(voice_track, here)
		animation.track_insert_key(voice_track, time, {"method": &"_play_voice", "args": []})
		var shown := 0
		for index in config.slogan_parts.size():
			shown += config.slogan_parts[index].length()
			animation.track_insert_key(calls, time + config.slogan_cues[index], {"method": &"_show_slogan", "args": [shown]})
		music_at = time + maxf(config.voice_seconds - config.music_lead_seconds, 0.0)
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
	if state == State.TITLE:
		return
	state = State.TITLE
	intro_played = true
	LocalSettings.new(settings_path).set_value(SETTINGS_SECTION, SEEN_KEY, true)
	_prompt.hide()
	_dim.hide()
	logo_block = 0
	_slogan.visible_characters = 0
	_start_music()
	create_tween().tween_property(_music, ^"volume_db", config.music_db, config.music_fade_seconds * 0.5)
	var packed: PackedScene = _preloaded.get(TITLE_SCENE, null)
	if packed == null:
		packed = load(TITLE_SCENE) as PackedScene
	title = packed.instantiate() as TitleScreen
	title.settings_path = settings_path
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


## Bắt đầu: the music goes down while the title's shutter closes.
func _on_title_start() -> void:
	create_tween().tween_property(_music, ^"volume_db", config.music_silent_db, config.music_out_seconds)


## One short WebSocket connection to the game server: it wakes DNS and TLS up before NetClient's own connection.
func _start_probe() -> void:
	if probe_url.is_empty():
		return
	_probe = WebSocketPeer.new()
	if _probe.connect_to_url(probe_url) != OK:
		_probe = null


func _poll_probe(delta: float) -> void:
	if _probe == null:
		return
	_probe.poll()
	_probe_time += delta
	match _probe.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			server_seen = true
			_probe.close()
		WebSocketPeer.STATE_CLOSED:
			_probe = null
			return
	if _probe_time > config.probe_timeout_seconds:
		_probe.close()
		_probe = null
