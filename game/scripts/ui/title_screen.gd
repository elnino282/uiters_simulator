class_name TitleScreen
extends Control
## Start screen. Reports choices through signals; the only navigation is the thin handler below, which
## tests and previews turn off with `handle_navigation`. "Tiếp tục" unlocks when a save exists (PD-019) and takes
## first focus; "Bắt đầu" over a save asks for a second press, because the new game's first autosave replaces it.

signal start_requested
signal continue_requested
signal quit_requested

const GAME_SCENE := "res://scenes/main/main.tscn"
## The hand-owned GameplayRoot inside GAME_SCENE, told where to save and whether to resume.
const GAMEPLAY_PATH := ^"Gameplay"
const START_TEXT := "Bắt đầu"
const CONFIRM_NEW_TEXT := "Xoá bản lưu? Bấm lại"

## Off: the buttons only emit their signals.
@export var handle_navigation: bool = true
## Off: the screen leaves focus alone when it enters the tree.
@export var auto_focus: bool = true
## The save slot; empty means SaveService.default_path().
@export var save_path: String = ""

var _has_save: bool = false
var _confirming: bool = false

@onready var _title: Label = %Title
@onready var _start: UiMenuButton = %Start
@onready var _continue: UiMenuButton = %Continue
@onready var _quit: UiMenuButton = %Quit
@onready var _hint: Label = %Hint


func _ready() -> void:
	_title.text = ProjectSettings.get_setting("application/config/name")
	apply_platform(OS.has_feature("web"))
	_start.pressed.connect(_on_start_pressed)
	_continue.pressed.connect(_on_continue_pressed)
	_quit.pressed.connect(_on_quit_pressed)
	_start.focus_exited.connect(_set_confirming.bind(false))
	for button: UiMenuButton in [_start, _continue, _quit]:
		button.focus_entered.connect(_show_lock_reason.bind(button))
	refresh_save()
	if auto_focus:
		(_continue if _has_save else _start).grab_focus()


## Unlocks "Tiếp tục" when the save slot has a file.
func refresh_save() -> void:
	_has_save = SaveService.new(slot_path()).has_save()
	_continue.disabled = not _has_save


## A browser tab cannot be closed by the game, so Web builds have no Thoát.
func apply_platform(is_web: bool) -> void:
	_quit.visible = not is_web


func _show_lock_reason(button: UiMenuButton) -> void:
	_hint.text = button.lock_reason if button.disabled else ""


func _on_start_pressed() -> void:
	if _has_save and not _confirming:
		_set_confirming(true)
		return
	_set_confirming(false)
	start_requested.emit()
	if handle_navigation:
		_open_game(false)


func _on_continue_pressed() -> void:
	continue_requested.emit()
	if handle_navigation:
		_open_game(true)


func _open_game(resume: bool) -> void:
	var game := (load(GAME_SCENE) as PackedScene).instantiate()
	var gameplay := game.get_node(GAMEPLAY_PATH) as GameplayRoot
	gameplay.save_path = slot_path()
	gameplay.resume_from_save = resume
	get_tree().change_scene_to_node(game)


func slot_path() -> String:
	return save_path if not save_path.is_empty() else SaveService.default_path()


func _set_confirming(on: bool) -> void:
	_confirming = on
	_start.text = CONFIRM_NEW_TEXT if on else START_TEXT


func _on_quit_pressed() -> void:
	quit_requested.emit()
	if handle_navigation:
		get_tree().quit()
