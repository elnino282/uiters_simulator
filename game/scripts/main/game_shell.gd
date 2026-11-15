class_name GameShell
extends Node
## Root of scenes/main/game.tscn, the persistent shell (PD-018): it outlives levels and holds GameplayRoot (with the
## GameState), the network client and the gameplay HUD. On start it loads the first level under LevelHost; every
## loaded level is handed to the systems through its LevelFacade.
## Online (G2b): once the client connects, the room screen holds the controls (MENU) until a room is joined; the
## joined room shows in the top-left panel and the quest card moves below it.

## Space between the room panel and the quest card.
const QUEST_GAP := 4.0

@export var level_host: LevelHost
@export var gameplay: GameplayRoot
@export var net: NetClient
@export var start_level: PackedScene
@export var room_screen: RoomScreen
@export var room_panel: RoomPanel
@export var quest_hud: Control
@export var toast: Toast
## Where the display name is remembered (tests use their own file).
@export var settings_path: String = LocalSettings.DEFAULT_PATH

var _quest_top: float = 0.0


func _ready() -> void:
	level_host.level_loaded.connect(_on_level_loaded)
	_quest_top = quest_hud.offset_top
	net.connected.connect(_on_connected)
	net.disconnected.connect(_on_left_room)
	net.room_info.connect(room_screen.set_room_info)
	net.join_refused.connect(room_screen.show_refusal)
	net.room_joined.connect(_on_room_joined)
	net.member_count_changed.connect(room_panel.set_count)
	room_screen.join_requested.connect(_on_join_requested)
	room_screen.create_requested.connect(_on_create_requested)
	room_panel.code_copied.connect(func(_code: String) -> void: toast.show_message(RoomPanel.COPIED_TEXT))
	level_host.load_level(start_level)


func _on_level_loaded(facade: LevelFacade) -> void:
	gameplay.bind_level(facade)
	net.bind_level(facade)


func _on_connected() -> void:
	gameplay.modes.request(ModeController.Mode.MENU)
	room_screen.open(LocalSettings.new(settings_path).display_name())
	net.request_rooms()


func _on_join_requested(display_name: String, code: String) -> void:
	LocalSettings.new(settings_path).set_display_name(display_name)
	net.join(display_name, code)


func _on_create_requested(display_name: String, listed: bool) -> void:
	LocalSettings.new(settings_path).set_display_name(display_name)
	net.create_room(display_name, listed)


func _on_room_joined(code: String) -> void:
	room_screen.close()
	gameplay.modes.release(ModeController.Mode.MENU)
	room_panel.show_room(code)
	_move_quest_hud(room_panel.offset_bottom + QUEST_GAP)


func _on_left_room() -> void:
	room_screen.close()
	room_panel.clear()
	gameplay.modes.release(ModeController.Mode.MENU)
	_move_quest_hud(_quest_top)


## Moves the quest card to `top`, keeping its height (it grows downward with its lines).
func _move_quest_hud(top: float) -> void:
	var delta := top - quest_hud.offset_top
	quest_hud.offset_top += delta
	quest_hud.offset_bottom += delta
