class_name GameShell
extends Node
## Root of scenes/main/game.tscn, the persistent shell (PD-018): it outlives levels and holds GameplayRoot (with the
## GameState), the network client and the gameplay HUD. On start it loads the first level under LevelHost; every
## loaded level is handed to the systems through its LevelFacade.

@export var level_host: LevelHost
@export var gameplay: GameplayRoot
@export var net: NetClient
@export var start_level: PackedScene


func _ready() -> void:
	level_host.level_loaded.connect(_on_level_loaded)
	level_host.load_level(start_level)


func _on_level_loaded(facade: LevelFacade) -> void:
	gameplay.bind_level(facade)
	net.bind_level(facade)
