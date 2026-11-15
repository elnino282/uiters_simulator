class_name TitleScreen
extends Control
## Start screen. Reports choices through signals; the only navigation is the thin handler below, which
## tests and previews turn off with `handle_navigation`. There is no local save (PD-048): progress will live on the
## server, so the screen has no "Tiếp tục".

signal start_requested
signal quit_requested

## The persistent shell (PD-018); it loads the campus level itself.
const GAME_SCENE := "res://scenes/main/game.tscn"
## The NetClient inside GAME_SCENE, told which server to join (NetConfig).
const NET_PATH := ^"Net"

## Off: the buttons only emit their signals.
@export var handle_navigation: bool = true
## Off: the screen leaves focus alone when it enters the tree.
@export var auto_focus: bool = true

@onready var _title: Label = %Title
@onready var _start: UiMenuButton = %Start
@onready var _quit: UiMenuButton = %Quit
@onready var _hint: Label = %Hint


func _ready() -> void:
	_title.text = ProjectSettings.get_setting("application/config/name")
	apply_platform(OS.has_feature("web"))
	_start.pressed.connect(_on_start_pressed)
	_quit.pressed.connect(_on_quit_pressed)
	for button: UiMenuButton in [_start, _quit]:
		button.focus_entered.connect(_show_lock_reason.bind(button))
	if auto_focus:
		_start.grab_focus()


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


func _on_quit_pressed() -> void:
	quit_requested.emit()
	if handle_navigation:
		get_tree().quit()
