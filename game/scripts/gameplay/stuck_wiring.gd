class_name StuckWiring
extends RefCounted
## Anti-stuck helpers (CHAPTER_1 §7), split from GameplayRoot by feature (PD-002):
## - "Về bàn phát thẻ" in the pause menu moves the player to the card desk and saves. It unlocks after the gate
##   check, so it cannot skip step 0, and only while exploring, so it never drops the player out of a dialogue.
## - A VISIT step that becomes current while the player already stands in its area completes at once (location
##   triggers only report entering).
## Holds no game state. Method connections only: a lambda would hold this object strongly from the systems.

const DESK_LOCATION := &"loc_courtyard_a_e"
const GATE_GUARD := &"npc_gate_guard"

var _state: GameState
var _tracker: QuestTracker
var _locations: CampusLocations
var _player: Node2D
var _modes: ModeController
var _pause: PauseMenu
var _saves: SaveWiring


func _init(state: GameState, tracker: QuestTracker, locations: CampusLocations, player: Node2D, modes: ModeController,
		pause: PauseMenu, saves: SaveWiring) -> void:
	_state = state
	_tracker = tracker
	_locations = locations
	_player = player
	_modes = modes
	_pause = pause
	_saves = saves
	_tracker.quest_started.connect(_on_quest_started)
	_tracker.quest_updated.connect(_on_quest_updated)
	if _pause != null:
		_pause.opened.connect(_on_pause_opened)
		_pause.desk_requested.connect(go_to_desk)


## The gate check is behind the player: the letter was shown (talked to the guard) or the card is owned.
func desk_available() -> bool:
	return _modes.is_exploring() and (_state.count_of(QuestTracker.TALKED_TO, GATE_GUARD) > 0 or _state.has_student_card)


func go_to_desk() -> void:
	if not desk_available():
		return
	var anchor := _locations.get_location_anchor(DESK_LOCATION)
	if anchor == null:
		return
	_player.global_position = anchor.global_position
	_saves.request_save()


## Completes the current VISIT step if the player is already in its area. Waits one physics frame so the trigger's
## overlaps include a player who was just moved there.
func check_current_visit() -> void:
	var tree := _player.get_tree()
	if tree == null:
		return
	await tree.physics_frame
	await tree.physics_frame
	if not is_instance_valid(_locations):
		return
	var objective := _tracker.active_objective()
	if objective != null and objective.kind == QuestObjective.Kind.VISIT and _locations.is_occupied(objective.target_id):
		_tracker.record_event(QuestTracker.VISITED, objective.target_id)


func _on_pause_opened() -> void:
	_pause.set_desk_available(desk_available())


func _on_quest_started(_quest: QuestDefinition) -> void:
	check_current_visit()


func _on_quest_updated(_quest: QuestDefinition, _step: int) -> void:
	check_current_visit()
