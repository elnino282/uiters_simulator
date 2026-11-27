class_name TitleScreen
extends Control
## Start screen. Reports choices through signals; the only navigation is the thin handler below, which
## tests and previews turn off with `handle_navigation`. There is no local save (PD-048): progress will live on the
## server, so the screen has no "Tiếp tục".
## Since audit Sprint 3 it shows the game's name, UITERS, on a wood plaque over gate A (a render of the game's own
## campus, title_backdrop_cli.gd) and moves: the backdrop pans slowly, the plaque drops in and the buttons rise, the
## subtitle types itself, a glint runs across the letters, and Bắt đầu closes an ink shutter before the game loads.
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
## The game's name on screen (the project's config/name stays, so the user data folder does not move).
const TITLE := "UITERS"
## Pixels a second the backdrop pans, there and back, across its spare half screen.
const PAN_SPEED := 6.0
const INTRO_SECONDS := 0.45
const TYPE_SECONDS := 0.9
## The glint: every GLINT_EVERY seconds one letter after another turns GLINT for GLINT_STEP seconds.
const GLINT_EVERY := 3.5
const GLINT_STEP := 0.07
const INK := Color("222034")
const GLINT := Color("c46c56")
## The shutter closes in steps of this many pixels.
const SHUTTER_STEP := 20.0
const SHUTTER_SECONDS := 0.3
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

var _time: float = 0.0
var _letters: Array[Label] = []
var _starting: bool = false
var _touch_enabled: bool = false

@onready var _backdrop: TextureRect = %Backdrop
@onready var _plaque: Control = %Plaque
@onready var _logo: HBoxContainer = %Logo
@onready var _subtitle: Label = %Subtitle
@onready var _panel: Control = %Panel
@onready var _shutter_top: ColorRect = %ShutterTop
@onready var _shutter_bottom: ColorRect = %ShutterBottom
@onready var _start: UiMenuButton = %Start
@onready var _fullscreen: UiMenuButton = %Fullscreen
@onready var _quit: UiMenuButton = %Quit
@onready var _hint: Label = %Hint


func _ready() -> void:
	for letter in TITLE:
		var label := Label.new()
		label.theme_type_variation = &"OnlineLogo"
		label.text = letter
		_logo.add_child(label)
		_letters.append(label)
	apply_platform(OS.has_feature("web"), MobilePlatform.is_android())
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


## Enlarges buttons for touch screens (Figma A03: 44 px tall) while keeping desktop 24 px.
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	var height := 44.0 if on else 24.0
	for button: UiMenuButton in [_start, _fullscreen, _quit]:
		if button != null:
			button.custom_minimum_size = Vector2(240.0, height)


func title_text() -> String:
	return "".join(_letters.map(func(label: Label) -> String: return label.text))


## The plaque drops in from above and the buttons rise from below, each with a small overshoot; then the subtitle
## types itself.
func _intro() -> void:
	_slide(_plaque, -_plaque.size.y - 8.0, _plaque.position.y, 0.0)
	_slide(_panel, size.y + 8.0, _panel.position.y, 0.12)
	_subtitle.visible_characters = 0
	var typing := create_tween()
	typing.tween_interval(INTRO_SECONDS)
	typing.tween_property(_subtitle, ^"visible_characters", _subtitle.text.length(), TYPE_SECONDS)


func _slide(control: Control, from_y: float, to_y: float, delay: float) -> void:
	control.position.y = roundf(from_y)
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_method(func(y: float) -> void: control.position.y = roundf(y), from_y, to_y, INTRO_SECONDS) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The window may be resized at any time and sends nothing when it is (PixelScale).
func _process(delta: float) -> void:
	PixelScale.apply(get_window())
	if not animate:
		return
	_time += delta
	var spare := _backdrop.size.x - size.x
	# Starts on the middle of the picture (gate A), then there and back.
	_backdrop.position.x = -roundf(pingpong(spare * 0.5 + _time * PAN_SPEED, spare))
	var lit := int(fmod(_time, GLINT_EVERY) / GLINT_STEP)
	for index in _letters.size():
		_letters[index].add_theme_color_override(&"font_color", GLINT if index == lit else INK)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		_on_quit_pressed()


## A browser tab cannot be closed by the game, so Web builds have no Thoát; Android runs fullscreen natively.
func apply_platform(is_web: bool, is_android: bool = MobilePlatform.is_android()) -> void:
	_quit.visible = not is_web
	_fullscreen.visible = not is_android


func _show_lock_reason(button: UiMenuButton) -> void:
	_hint.text = button.lock_reason if button.disabled else ""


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
