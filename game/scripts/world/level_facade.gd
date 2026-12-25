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
## Draws the other room members inside this level, if it is a shared interior (PD-050).
@export var presence: LevelPresence
## Signs that open the shell's SignView.
@export var readable_signs: Array[ReadableSign] = []
## Notice boards that open the shell's page of news (NewsWiring, PX-31).
@export var news_boards: Array[ReadableSign] = []
## Where doors put the player: Marker2D children named by spawn ID; an optional `facing` metadata (Vector2) turns
## the player on arrival.
@export var spawns: Node2D
## Doors to other levels.
@export var exits: Array[LevelExit] = []
## An exit at the camera's lower-right limit that needs the HUD to move aside while nearby.
@export var corner_exit: LevelExit
## Made current when the level becomes active (LevelHost).
@export var camera: Camera2D
## Where minigames start (G6): the basketball courts; in the classroom, its seats (PD-067).
@export var minigame_entries: Array[MinigameEntry] = []
## Where there is something to play in this level, for the map's markers and the guidance after the first quest
## (PlaySpots): minigame entries and the doors that lead to one. One per place, so two courts side by side list one.
@export var play_spots: Array[Interactable] = []
## The classroom's NPC classmates (PD-067), if this level is the classroom.
@export var classroom_crowd: ClassroomCrowd
## The classroom's pull-down screen (C8), if this level is the classroom.
@export var projector: ProjectorView
## Shown while a lesson runs in the classroom ("Lớp đang học", beside its door), if the level has the door.
@export var lesson_sign: CanvasItem
## The benches' seats (chat audit P2-3), if this level has benches.
@export var bench_seats: BenchSeats
## Decorations of seasonal events (G12e, PD-077), shown while the server says their event runs.
@export var decorations: Array[SeasonalDecor] = []


func spawn_point(spawn_id: StringName) -> Marker2D:
	return spawns.get_node_or_null(NodePath(spawn_id)) as Marker2D if spawns != null else null


## The nodes that hold every character with a name tag: the player, the NPCs, the other players and the classmates.
func people() -> Array[Node]:
	var nodes: Array[Node] = [player, npcs, net_lobby, presence, classroom_crowd]
	return nodes.filter(func(node: Node) -> bool: return node != null)


## Puts the player on spawn `spawn_id`, standing still and drawn there at once (no interpolated slide, GF-02). False if
## the level has no such spawn.
func place_player(spawn_id: StringName) -> bool:
	var marker := spawn_point(spawn_id)
	if marker == null:
		push_error("LevelFacade: %s has no spawn '%s'" % [level_id, spawn_id])
		return false
	if bench_seats != null:
		bench_seats.stand()
	player.global_position = marker.global_position
	player.reset_physics_interpolation()
	player.velocity = Vector2.ZERO
	var facing: Vector2 = marker.get_meta(&"facing", Vector2.ZERO)
	if not facing.is_zero_approx():
		player.motion_updated.emit(facing, Vector2.ZERO)
	return true


## Lets the level's inspection camera zoom and debug overlay keys (CampusDebugKeys) see input, or not. Only the
## campus has them; other levels have nothing listening.
func set_inspection_enabled(on: bool) -> void:
	get_parent().set_process_unhandled_input(on)
	if camera != null:
		camera.set_process_unhandled_input(on)


## The door that leads to `target_level`, directly or through the levels behind it (LevelExit.leads_to), else the
## first door (an interior's way out), or null.
func exit_to(target_level: StringName) -> LevelExit:
	for door in exits:
		if door.target_level == target_level:
			return door
	for door in exits:
		if door.leads_to.has(target_level):
			return door
	return exits[0] if not exits.is_empty() else null
