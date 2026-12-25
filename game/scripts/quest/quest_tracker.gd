class_name QuestTracker
extends RefCounted
## Quest rules: starting, advancing and completing quests from gameplay events.
## Reads QuestDefinitions, writes progress to GameState, never touches nodes.

signal quest_started(quest: QuestDefinition)
signal quest_updated(quest: QuestDefinition, step: int)
signal quest_completed(quest: QuestDefinition)

const TALKED_TO: StringName = &"talked_to"
const VISITED: StringName = &"visited"
## A valid photo of a landmark (PD-035), recorded by JournalSystem.
const PHOTOGRAPHED: StringName = &"photographed"
## A wearable item put on from the bag (CHAPTER_1 step 6).
const EQUIPPED: StringName = &"equipped"
## A game played to its end (PX-09). Online only the server counts one it saved (ServerProgress.played).
const PLAYED: StringName = &"played"

var state: GameState
var _quests: Array[QuestDefinition] = []
## Applies item rewards (PD-032). Optional: quests without item rewards work without it.
var _inventory: InventorySystem


func _init(game_state: GameState, quests: Array[QuestDefinition] = [], inventory: InventorySystem = null) -> void:
	state = game_state
	_inventory = inventory
	for quest in quests:
		add_quest(quest)


func add_quest(quest: QuestDefinition) -> void:
	if quest == null or quest.quest_id.is_empty() or quest.objectives.is_empty():
		push_error("QuestTracker: quest needs an id and at least one objective")
		return
	_quests.append(quest)


func quests() -> Array[QuestDefinition]:
	return _quests


## Starts every not-yet-started quest marked `auto_start`. Call once observers are connected.
func start_auto_quests() -> void:
	for quest in _quests:
		if quest.auto_start and state.status_of(quest.quest_id) == GameState.QuestStatus.NOT_STARTED:
			_start(quest)


## The current objective of the first active quest, or null. Guidance markers follow it (PD-037).
func active_objective() -> QuestObjective:
	for quest in _quests:
		var objective := current_objective(quest)
		if objective != null:
			return objective
	return null


## The step `quest` is at, or null when it is not active or its saved step is past its end (a quest that got shorter).
func current_objective(quest: QuestDefinition) -> QuestObjective:
	if state.status_of(quest.quest_id) != GameState.QuestStatus.ACTIVE:
		return null
	var step := state.step_of(quest.quest_id)
	return quest.objectives[step] if step < quest.objectives.size() else null


## Who answers when the player talks to `subject_id`: the current step's target when `subject_id` stands at the same desk
## (QuestObjective.desk_mates), else `subject_id`.
func speaker_for(subject_id: StringName) -> StringName:
	for quest in _quests:
		var objective := current_objective(quest)
		if objective != null and objective.kind == QuestObjective.Kind.TALK_TO and objective.desk_mates.has(subject_id):
			return objective.target_id
	return subject_id


## The quest-specific lines `subject_id` should say right now, or null for its default dialogue.
func dialogue_for(subject_id: StringName) -> DialogueData:
	for quest in _quests:
		match state.status_of(quest.quest_id):
			GameState.QuestStatus.NOT_STARTED:
				if quest.giver_id == subject_id and quest.offer_dialogue != null:
					return quest.offer_dialogue
			GameState.QuestStatus.ACTIVE:
				var objective := current_objective(quest)
				if objective != null and objective.kind == QuestObjective.Kind.TALK_TO and objective.target_id == subject_id and objective.dialogue != null:
					return objective.dialogue
			GameState.QuestStatus.COMPLETED:
				if quest.giver_id == subject_id and quest.completed_dialogue != null:
					return quest.completed_dialogue
	return null


## Feeds one gameplay event (TALKED_TO npc_id / VISITED loc_id / PHOTOGRAPHED loc_id / EQUIPPED item_id / PLAYED) into
## every quest. True if it started, advanced or updated a quest (the server replays such events, G5).
func record_event(kind: StringName, id: StringName) -> bool:
	state.record(kind, id)
	var changed := false
	for quest in _quests:
		match state.status_of(quest.quest_id):
			GameState.QuestStatus.NOT_STARTED:
				# Talking to the giver starts the quest; the same event never also satisfies step 0.
				if kind == TALKED_TO and quest.giver_id == id:
					_start(quest)
					changed = true
			GameState.QuestStatus.ACTIVE:
				var objective := current_objective(quest)
				if objective == null:
					continue
				if objective.kind == QuestObjective.Kind.PHOTOGRAPH:
					# Only the first photo of a landmark the step accepts counts.
					if kind == PHOTOGRAPHED and objective.targets().has(id) and state.count_of(PHOTOGRAPHED, id) == 1:
						changed = true
						if is_satisfied(objective):
							_advance(quest)
						else:
							quest_updated.emit(quest, state.step_of(quest.quest_id))
				elif _matches(objective, kind, id):
					_advance(quest)
					changed = true
	return changed


## How many of a PHOTOGRAPH step's landmarks are photographed (photos taken before the step count too).
func progress(objective: QuestObjective) -> int:
	return objective.targets().size() - pending_targets(objective).size()


## The landmarks of a PHOTOGRAPH step not photographed yet, in authored order.
func pending_targets(objective: QuestObjective) -> Array[StringName]:
	var pending: Array[StringName] = []
	for id in objective.targets():
		if state.count_of(PHOTOGRAPHED, id) == 0:
			pending.append(id)
	return pending


func is_satisfied(objective: QuestObjective) -> bool:
	return objective.kind == QuestObjective.Kind.PHOTOGRAPH and progress(objective) >= objective.required_count


## `saved` is the server's progress: a step that accepts any game ends here too, with its signals, once the server is
## past it. Every other step ends here first and is then reported.
func follow_played(saved: GameState) -> void:
	for quest in _quests:
		var objective := current_objective(quest)
		if objective != null and objective.any_game and (saved.status_of(quest.quest_id) == GameState.QuestStatus.COMPLETED \
				or saved.step_of(quest.quest_id) > state.step_of(quest.quest_id)):
			_advance(quest)


func _matches(objective: QuestObjective, kind: StringName, id: StringName) -> bool:
	if kind == PLAYED:
		return objective.any_game
	if objective.target_id != id:
		return false
	match objective.kind:
		QuestObjective.Kind.TALK_TO:
			return kind == TALKED_TO
		QuestObjective.Kind.VISIT:
			return kind == VISITED
		QuestObjective.Kind.EQUIP:
			return kind == EQUIPPED
	return false


func _start(quest: QuestDefinition) -> void:
	state.quest_status[quest.quest_id] = GameState.QuestStatus.ACTIVE
	state.quest_step[quest.quest_id] = 0
	quest_started.emit(quest)


func _advance(quest: QuestDefinition) -> void:
	_apply_rewards(current_objective(quest))
	var step := state.step_of(quest.quest_id) + 1
	if step >= quest.objectives.size():
		state.quest_status[quest.quest_id] = GameState.QuestStatus.COMPLETED
		state.quest_step[quest.quest_id] = quest.objectives.size()
		quest_completed.emit(quest)
	else:
		state.quest_step[quest.quest_id] = step
		quest_updated.emit(quest, step)
		# Landmarks photographed before their step came up already count (CHAPTER_1 §7: no soft lock).
		if is_satisfied(quest.objectives[step]):
			_advance(quest)


## Rewards of a completed step, applied before the quest signals so observers see the new state.
func _apply_rewards(objective: QuestObjective) -> void:
	if _inventory == null and not (objective.take_items.is_empty() and objective.give_items.is_empty()):
		push_error("QuestTracker: item rewards need an InventorySystem")
	elif _inventory != null:
		for item_id in objective.take_items:
			_inventory.take(item_id)
		for item_id in objective.give_items:
			_inventory.give(item_id)
	for flag in objective.set_flags:
		state.set_flag(flag)
