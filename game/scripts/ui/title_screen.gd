class_name TitleScreen
extends Control
## Start screen. Reports choices through signals; the only navigation is the thin handler below, which
## tests and previews turn off with `handle_navigation`. There is no local save (PD-048): progress will live on the
## server, so the screen has no "Tiếp tục".

signal start_requested
signal quit_requested
## Toàn màn hình was pressed: `on` is what the player asked for.
signal fullscreen_requested(on: bool)

## The persistent shell (PD-018); it loads the campus level itself.
const GAME_SCENE := "res://scenes/main/game.tscn"
## The NetClient inside GAME_SCENE, told which server to join (NetConfig).
const NET_PATH := ^"Net"
const FULLSCREEN_ON := "Toàn màn hình"
const FULLSCREEN_OFF := "Thoát toàn màn hình"

## Off: the buttons only emit their signals.
@export var handle_navigation: bool = true
## Off: the screen leaves focus alone when it enters the tree.
@export var auto_focus: bool = true
## Where the fullscreen choice is remembered, with the settings page's own (tests use their own file).
@export var settings_path: String = LocalSettings.DEFAULT_PATH

@onready var _title: Label = %Title
@onready var _start: UiMenuButton = %Start
@onready var _fullscreen: UiMenuButton = %Fullscreen
@onready var _quit: UiMenuButton = %Quit
@onready var _hint: Label = %Hint


func _ready() -> void:
	_title.text = ProjectSettings.get_setting("application/config/name")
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


## The window may be resized at any time and sends nothing when it is (PixelScale).
func _process(_delta: float) -> void:
	PixelScale.apply(get_window())


## A browser tab cannot be closed by the game, so Web builds have no Thoát.
func apply_platform(is_web: bool) -> void:
	_quit.visible = not is_web


func _show_lock_reason(button: UiMenuButton) -> void:
	_hint.text = button.lock_reason if button.disabled else ""


func _on_start_pressed() -> void:
	start_requested.emit()
	if handle_navigation:
		var game := (load(GAME_SCENE) as PackedScene).instantiate()
		(game.get_node(NET_PATH) as NetClient).server_url = NetConfig.server_url()
		get_tree().change_scene_to_node(game)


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
