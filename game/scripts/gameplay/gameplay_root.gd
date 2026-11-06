class_name GameplayRoot
extends Node
## Composition root / mediator (PD-002): creates the simulation objects and wires signals between
## systems. Holds no game rules and no game state of its own. Keep under ~150 lines.

@export var player: Player
@export var detector: InteractionDetector
@export var locations: CampusLocations
@export var dialogue_box: DialogueBox
@export var prompt: InteractionPrompt
@export var quest_hud: QuestHud
## The campus gate check (optional; levels without a gate leave it empty).
@export var gate: GateCheckpoint
## The close-up viewer for readable signs (optional).
@export var sign_view: SignView
@export var quests: Array[QuestDefinition] = []

var state := GameState.new()
var dialogue := DialogueRunner.new(state)
var quest_tracker: QuestTracker
var _active_target: Interactable = null


func _ready() -> void:
	quest_tracker = QuestTracker.new(state, quests)
	detector.focus_changed.connect(prompt.show_target)
	detector.interaction_requested.connect(_on_interaction_requested)
	locations.location_entered.connect(_on_location_entered)
	dialogue.finished.connect(_on_dialogue_finished)
	dialogue_box.bind(dialogue)
	quest_hud.bind(quest_tracker)
	if gate != null:
		gate.configure(state)
	if sign_view != null:
		sign_view.opened.connect(_set_exploring.bind(false))
		sign_view.closed.connect(_set_exploring.bind(true))


func _on_interaction_requested(target: Interactable) -> void:
	var lines := quest_tracker.dialogue_for(target.subject_id)
	if lines == null:
		lines = target.current_dialogue()
	if lines == null:
		# Nothing to say (e.g. a student card at the gate): an instant interaction.
		target.interact(player)
		target.finish_interaction()
		return
	if not dialogue.start(lines, target.subject_id):
		return
	_active_target = target
	_set_exploring(false)
	target.interact(player)


func _on_dialogue_finished(subject_id: StringName) -> void:
	if is_instance_valid(_active_target):
		_active_target.finish_interaction()
	_active_target = null
	_set_exploring(true)
	quest_tracker.record_event(QuestTracker.TALKED_TO, subject_id)


func _on_location_entered(location_id: StringName) -> void:
	quest_tracker.record_event(QuestTracker.VISITED, location_id)


func _set_exploring(enabled: bool) -> void:
	player.set_controls_enabled(enabled)
	detector.enabled = enabled
