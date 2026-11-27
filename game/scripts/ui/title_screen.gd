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
## Toàn màn hình was pressed: `on` is what the player asked for.
signal fullscreen_requested(on: bool)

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
const FULLSCREEN_ON := "Toàn màn hình"
const FULLSCREEN_OFF := "Thoát toàn màn hình"

## Off: the buttons only emit their signals.
@export var handle_navigation: bool = true
## Off: the screen leaves focus alone when it enters the tree.
@export var auto_focus: bool = true
## Off: no motion, the settled screen at once.
@export var animate: bool = true
## Where the fullscreen choice is remembered, with the settings page's own (tests use their own file).
@export var settings_path: String = LocalSettings.DEFAULT_PATH

## Tells whether the page's loading screen is gone (tests give their own).
var opening_done: Callable = page_opening_done

var _starting: bool = false
var _touch_enabled: bool = false

@onready var _panel: Control = %Panel
@onready var _shutter_top: ColorRect = %ShutterTop
@onready var _shutter_bottom: ColorRect = %ShutterBottom
@onready var _start: UiMenuButton = %Start
@onready var _fullscreen: UiMenuButton = %Fullscreen
@onready var _quit: UiMenuButton = %Quit
@onready var _hint: Label = %Hint


func _ready() -> void:
	apply_platform(OS.has_feature("web"))
	PixelScale.apply(get_window())
	_start.pressed.connect(_on_start_pressed)
	_fullscreen.pressed.connect(_on_fullscreen_pressed)
	_quit.pressed.connect(_on_quit_pressed)
	show_fullscreen(is_fullscreen())
	for button: UiMenuButton in [_start, _fullscreen, _quit]:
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
	for button: UiMenuButton in [_start, _fullscreen, _quit]:
		TouchUi.apply_min_height(button, on)


static func page_opening_done() -> bool:
	return not OS.has_feature("web") or int(JavaScriptBridge.eval(OPENING_DONE_JS, true)) == 1


## The buttons rise from below with a small overshoot. They wait off screen while the page's loading screen is still
## on top.
func _intro() -> void:
	var panel_y := _panel.position.y
	_panel.position.y = roundf(size.y + 8.0)
	var waited := 0.0
	while not opening_done.call() and waited < OPENING_WAIT:
		await get_tree().process_frame
		waited += get_process_delta_time()
	_slide(_panel, _panel.position.y, panel_y, 0.0)


func _slide(control: Control, from_y: float, to_y: float, delay: float) -> void:
	control.position.y = roundf(from_y)
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_method(func(y: float) -> void: control.position.y = roundf(y), from_y, to_y, INTRO_SECONDS) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The window may be resized at any time and sends nothing when it is (PixelScale).
func _process(_delta: float) -> void:
	PixelScale.apply(get_window())


## A browser tab cannot be closed by the game, so Web builds have no Thoát.
func apply_platform(is_web: bool) -> void:
	_quit.visible = not is_web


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
		var game := (load(GAME_SCENE) as PackedScene).instantiate()
		(game.get_node(NET_PATH) as NetClient).server_url = NetConfig.server_url()
		get_tree().change_scene_to_node(game)


## Two ink bars meet in the middle, in steps, before the game loads.
func _close_shutter() -> void:
	var half := ceilf(size.y / 2.0 / SHUTTER_STEP) * SHUTTER_STEP
	var tween := create_tween()
	tween.tween_method(func(height: float) -> void:
		var stepped := snappedf(height, SHUTTER_STEP)
		_shutter_top.offset_bottom = stepped
		_shutter_bottom.offset_top = -stepped, 0.0, half, SHUTTER_SECONDS)
	await tween.finished


static func is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


## The button names what a press will do.
func show_fullscreen(on: bool) -> void:
	_fullscreen.text = FULLSCREEN_OFF if on else FULLSCREEN_ON


## A press is an input event, which is what a browser needs to allow fullscreen. The choice is saved where the
## settings page keeps its own.
func _on_fullscreen_pressed() -> void:
	var on := _fullscreen.text == FULLSCREEN_ON
	fullscreen_requested.emit(on)
	show_fullscreen(on)
	if handle_navigation:
		SettingsPage.apply_fullscreen(on)
		LocalSettings.new(settings_path).set_value(SettingsPage.SECTION, "fullscreen", on)


func _on_quit_pressed() -> void:
	quit_requested.emit()
	if handle_navigation:
		get_tree().quit()
