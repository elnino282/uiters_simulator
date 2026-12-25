class_name TitleScreen
extends Control
## Start screen. Reports choices through signals; the only navigation is the thin handler below, which
## tests and previews turn off with `handle_navigation`. There is no local save (PD-048): progress will live on the
## server, so the screen has no "Tiếp tục".
## The backdrop (Opening Experience, 2026-11-25) is the key art of the Sân cờ, one screen exactly and still: the Web
## loading screen's photo settles on it. The buttons are a row on the plaza at the bottom, so the flags, the letters
## and the sign stay in view; they rise into place, and Bắt đầu closes an ink shutter before the game loads. The
## UITERS plaque of audit Sprint 3 was taken off this screen by the owner (2026-11-25): the name shows on the page's
## loading screen and on the login screen.
## Everything moves by whole pixels and swaps palette colours; nothing fades (UI_STYLE §1). `animate` off shows the
## settled screen at once (tests, previews).

signal start_requested
signal quit_requested
signal community_requested

## The persistent shell (PD-018); it loads the campus level itself.
const GAME_SCENE := "res://scenes/main/game.tscn"
## The NetClient inside GAME_SCENE, told which server to join (NetConfig).
const NET_PATH := ^"Net"
const INTRO_SECONDS := 0.45
## The shutter closes in steps of this many pixels.
const SHUTTER_STEP := 20.0
const SHUTTER_SECONDS := 0.3
## Web: the page's loading screen (web/shell.html) settles its photo on the backdrop and then sets this flag; the
## intro waits for it, at most OPENING_WAIT seconds. A page without that loading screen counts as done.
## Asked as 1 or 0: JavaScriptBridge.eval hands a JavaScript boolean back as an integer, so a comparison with `true`
## never held and a title run on its own always waited the whole OPENING_WAIT (fixed 2026-11-25).
const OPENING_DONE_JS := "(window.uitersOpening === undefined || window.uitersOpeningDone === true) ? 1 : 0"
const OPENING_WAIT := 6.0

## Off: the buttons only emit their signals.
@export var handle_navigation: bool = true
## Off: the screen leaves focus alone when it enters the tree.
@export var auto_focus: bool = true
## Off: no motion, the settled screen at once.
@export var animate: bool = true

## Tells whether the page's loading screen is gone (tests give their own).
var opening_done: Callable = page_opening_done
var is_android: bool = MobilePlatform.is_android()

var _starting: bool = false
var _touch_enabled: bool = false

@onready var _panel: Control = %Panel
@onready var _shutter_top: ColorRect = %ShutterTop
@onready var _shutter_bottom: ColorRect = %ShutterBottom
@onready var _start: UiMenuButton = %Start
@onready var _quit: UiMenuButton = %Quit
## The community's Discord server (PD-105): the row's third button, the word with the official mark (Discord's brand
## page: the symbol alone only where the brand is already clear). It opens the invite and links no account.
@onready var _discord: UiMenuButton = %Discord
## Opens a URL outside the game (a new tab on the Web); tests replace it.
var open_url: Callable = func(url: String) -> void: OS.shell_open(url)
@onready var _hint: Label = %Hint
@onready var _loading: Label = %Loading


func _ready() -> void:
	MobilePlatform.configure_back_handling(get_tree())
	apply_platform(OS.has_feature("web"))
	WindowFit.apply(get_window())
	_start.pressed.connect(_on_start_pressed)
	_quit.pressed.connect(_on_quit_pressed)
	_discord.pressed.connect(_on_discord_pressed)
	for button: UiMenuButton in [_start, _quit, _discord]:
		button.focus_entered.connect(_show_lock_reason.bind(button))
	if auto_focus:
		_start.grab_focus()
	set_touch_enabled(TouchSettings.is_mobile_platform())
	if animate:
		_intro.call_deferred()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		TouchSettings.note_touch_event(event)
		set_touch_enabled(true)


## Enlarges buttons for touch screens (Figma A03: 44 px tall) while keeping desktop 24 px. Only the height changes:
## the buttons sit in one row on the plaza, which has no room for wider ones.
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	for button: UiMenuButton in [_start, _quit, _discord]:
		TouchUi.apply_min_height(button, on)


static func page_opening_done() -> bool:
	return not OS.has_feature("web") or int(JavaScriptBridge.eval(OPENING_DONE_JS, true)) == 1


## The buttons rise from below with a small overshoot. They wait off screen while the page's loading screen is still
## on top.
func _intro() -> void:
	var settled_bottom := _panel.offset_bottom
	_panel.position.y = roundf(size.y + 8.0)
	var waited := 0.0
	while not opening_done.call() and waited < OPENING_WAIT:
		await get_tree().process_frame
		waited += get_process_delta_time()
	# The touch button can grow while the opening waits. Animate the anchored bottom edge.
	var tween := create_tween()
	tween.tween_method(func(bottom: float) -> void:
		_panel.position.y = roundf(size.y + bottom - _panel.size.y)
	, _panel.offset_bottom, settled_bottom, INTRO_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The window may be resized at any time and sends nothing when it is (WindowFit).
func _process(_delta: float) -> void:
	WindowFit.apply(get_window())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready() and MobilePlatform.claim_go_back_request():
		if OS.has_feature("web"):
			# A tab cannot be closed by the game: the browser's next Back leaves the page.
			MobilePlatform.release_web_back()
		else:
			_on_quit_pressed()


## A browser tab cannot be closed by the game, so Web builds have no Thoát.
func apply_platform(is_web: bool) -> void:
	_quit.visible = not is_web
	# The panel is as wide as the buttons it shows and stays centred.
	_panel.offset_left = 0.0
	_panel.offset_right = 0.0


func _show_lock_reason(button: UiMenuButton) -> void:
	_hint.text = button.lock_reason if button.disabled else ""
	# No empty paper row under the buttons: the line takes room only while it has something to say.
	_hint.visible = not _hint.text.is_empty()


func _on_start_pressed() -> void:
	if _starting:
		return
	start_requested.emit()
	if handle_navigation:
		_starting = true
		if animate:
			await _close_shutter()
		if is_android:
			_loading.show()
			# Let the loading label reach the screen before the synchronous scene load.
			await get_tree().process_frame
			await get_tree().process_frame
		enter_game(get_tree())


## Loads the shell, told which server to join: Bắt đầu here, and the press on the boot splash (ONB-02).
## It names neither GameShell nor NetClient: a script compiles every class it names when it loads, and the boot splash
## names this one, so their few hundred scripts would all compile before the game's first frame.
static func enter_game(tree: SceneTree) -> void:
	var game := (load(GAME_SCENE) as PackedScene).instantiate()
	# Both entry paths already consumed the press before the campus player existed.
	(game.get(&"campus_audio") as Node).set(&"web_gate", false)
	game.get_node(NET_PATH).set(&"server_url", NetConfig.server_url())
	tree.change_scene_to_node(game)


## Two ink bars meet in the middle, in steps, before the game loads.
func _close_shutter() -> void:
	var half := ceilf(size.y / 2.0 / SHUTTER_STEP) * SHUTTER_STEP
	var tween := create_tween()
	tween.tween_method(func(height: float) -> void:
		var stepped := snappedf(height, SHUTTER_STEP)
		_shutter_top.offset_bottom = stepped
		_shutter_bottom.offset_top = -stepped, 0.0, half, SHUTTER_SECONDS)
	await tween.finished


func _on_discord_pressed() -> void:
	community_requested.emit()
	var invite := NetConfig.discord_invite_url()
	if handle_navigation and not invite.is_empty():
		open_url.call(invite)


func _on_quit_pressed() -> void:
	quit_requested.emit()
	if handle_navigation:
		get_tree().quit()
