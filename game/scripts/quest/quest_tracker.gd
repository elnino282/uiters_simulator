class_name QuestTracker
extends RefCounted
## Quest rules: starting, advancing and completing quests from gameplay events.
## Reads QuestDefinitions, writes progress to GameState, never touches nodes.

signal quest_started(quest: QuestDefinition)
signal quest_updated(quest: QuestDefinition, step: int)
signal quest_completed(quest: QuestDefinition)

const TALKED_TO: StringName = &"talked_to"
const VISITED: StringName = &"visited"

var state: GameState
var _quests: Array[QuestDefinition] = []


func _init(game_state: GameState, quests: Array[QuestDefinition] = []) -> void:
	state = game_state
	for quest in quests:
		add_quest(quest)


func add_quest(quest: QuestDefinition) -> void:
	if quest == null or quest.quest_id.is_empty() or quest.objectives.is_empty():
		push_error("QuestTracker: quest needs an id and at least one objective")
		return
	_quests.append(quest)


func quests() -> Array[QuestDefinition]:
	return _quests


func current_objective(quest: QuestDefinition) -> QuestObjective:
	if state.status_of(quest.quest_id) != GameState.QuestStatus.ACTIVE:
		return null
	return quest.objectives[state.step_of(quest.quest_id)]


## The quest-specific lines `subject_id` should say right now, or null for its default dialogue.
func dialogue_for(subject_id: StringName) -> DialogueData:
	for quest in _quests:
		match state.status_of(quest.quest_id):
			GameState.QuestStatus.NOT_STARTED:
				if quest.giver_id == subject_id and quest.offer_dialogue != null:
					return quest.offer_dialogue
			GameState.QuestStatus.ACTIVE:
				var objective := current_objective(quest)
				if objective.kind == QuestObjective.Kind.TALK_TO and objective.target_id == subject_id and objective.dialogue != null:
					return objective.dialogue
			GameState.QuestStatus.COMPLETED:
				if quest.giver_id == subject_id and quest.completed_dialogue != null:
					return quest.completed_dialogue
	return null


## Feeds one gameplay event (TALKED_TO npc_id / VISITED loc_id) into every quest.
func record_event(kind: StringName, id: StringName) -> void:
	state.record(kind, id)
	for quest in _quests:
		match state.status_of(quest.quest_id):
			GameState.QuestStatus.NOT_STARTED:
				# Talking to the giver starts the quest; the same event never also satisfies step 0.
				if kind == TALKED_TO and quest.giver_id == id:
					state.quest_status[quest.quest_id] = GameState.QuestStatus.ACTIVE
					state.quest_step[quest.quest_id] = 0
					quest_started.emit(quest)
			GameState.QuestStatus.ACTIVE:
				if _matches(current_objective(quest), kind, id):
					_advance(quest)


func _matches(objective: QuestObjective, kind: StringName, id: StringName) -> bool:
	if objective.target_id != id:
		return false
	match objective.kind:
		QuestObjective.Kind.TALK_TO:
			return kind == TALKED_TO
		QuestObjective.Kind.VISIT:
			return kind == VISITED
	return false


func _advance(quest: QuestDefinition) -> void:
	var step := state.step_of(quest.quest_id) + 1
	if step >= quest.objectives.size():
		state.quest_status[quest.quest_id] = GameState.QuestStatus.COMPLETED
		state.quest_step[quest.quest_id] = quest.objectives.size()
		quest_completed.emit(quest)
	else:
		state.quest_step[quest.quest_id] = step
		quest_updated.emit(quest, step)
