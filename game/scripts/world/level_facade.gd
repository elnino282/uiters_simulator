class_name LevelFacade
extends Node
## The one place a level exposes what the shell needs (PD-018, extends PD-003): a hand-owned child named
## "LevelFacade" at the root of every level scene. The shell's systems bind to these references when LevelHost loads
## the level, and never address the level's other node paths. Optional entries stay empty in levels without them.

@export var level_id: StringName
@export var player: Player
@export var detector: InteractionDetector
@export var hint_sensor: InteractionHintSensor
@export var locations: CampusLocations
@export var npcs: Node2D
## The level's gate check, if any.
@export var gate: GateCheckpoint
## The level's map overlay, if any (the campus map is part of the generated campus HUD).
@export var campus_map: CampusPixelMap
## Root of the network branch (rooms of other players, PD-047), if the level is online.
@export var net_lobby: NetLobby
## Signs that open the shell's SignView.
@export var readable_signs: Array[ReadableSign] = []
