class_name GameplayRoot
extends Node
## Composition root / mediator (PD-002): creates the simulation objects and wires signals between
## systems. Holds no game rules and no game state of its own. Keep under ~150 lines.
## Lives in the persistent shell (PD-018): the HUD is wired once in _ready, the level's nodes in bind_level() each time
## LevelHost loads a level (the previous level's connections are undone first: the cached campus is bound again).
## Online (G5, PD-048) the server keeps the progress: quest_event reports each event that moved a quest on, and
## load_progress() takes the server's state.

## A gameplay event changed a quest (started or advanced it); the shell reports it to the server.
signal quest_event(kind: StringName, id: StringName)
## A dialogue choice with a QuickTravel target closed its conversation (the first play offer): the shell moves the
## player there and opens that place's minigame.
signal travel_requested(target: StringName)

## No interaction this soon after a dialogue closes (GF-09): the E that closed it, pressed again, does not reopen it.
const REOPEN_DELAY := 0.3
const CARD_REQUIRED_TEXT := "Nhận thẻ sinh viên tại quầy lễ tân Tòa A để mở khu này"

@export var dialogue_box: DialogueBox
@export var prompt: InteractionPrompt
@export var quest_hud: QuestHud
## The close-up viewer for readable signs (optional).
@export var sign_view: SignView
## Guidance (PD-037), optional: the "!"/edge arrow and the nearby-interactable icons.
@export var objective_pointer: ObjectivePointer
@export var interact_hints: InteractHints
## Short notices (optional): items received, the map becoming available or still locked.
@export var toast: Toast
@export var quests: Array[QuestDefinition] = []
## Shared canonical item catalog (PD-079); falls back to `items` when unset in isolated unit tests.
@export var item_catalog: ItemCatalog = preload("res://data/items/item_catalog.tres")
## Says where the student card is when a place stays closed before it (optional).
@export var student_card_reminder: InviteCard
## Every key item the game knows (PD-034).
@export var items: Array[ItemDefinition] = []

var state := GameState.new()
var dialogue := DialogueRunner.new(state)
var inventory: InventorySystem
var quest_tracker: QuestTracker
var modes := ModeController.new()
var guidance: GuidanceWiring
var play_spots := PlaySpots.new()
var touch_enabled: bool = false
## Temporary campus inspection. Exports and headless runs keep the normal locks.
var debug_campus_access: bool = OS.has_feature("editor") and OS.is_debug_build() and DisplayServer.get_name() != "headless"
## The bound level's nodes (LevelFacade); optional ones stay null in levels without them.
var player: Player
var _stamina := Player.Stamina.new()
var detector: InteractionDetector
var locations: CampusLocations
var gate: GateCheckpoint
var campus_map: CampusPixelMap
## The map M opens: the level's own, or indoors the cached campus's (LevelHost.away_map); null where there is none.
var overlay_map: CampusPixelMap
var npcs: Node2D
var _level: LevelFacade
var _active_target: Interactable = null
var _transition_locked: bool = false
## Runs for REOPEN_DELAY after a dialogue closes (in game time).
var _reopen_wait: SceneTreeTimer
## A done step's follow_up waiting for the player to be free: [lines, the step's target], or empty.
var _follow_up: Array = []
## The QuickTravel target of the choice picked in the running conversation ("" for none).
var _travel_after: StringName = &""
## The connections to the bound level, undone by the next bind_level().
var _links := LevelLinks.new()


func _ready() -> void:
	var defs: Array[ItemDefinition] = items if not items.is_empty() else (item_catalog.items if item_catalog != null else ([] as Array[ItemDefinition]))
	inventory = InventorySystem.new(state, defs)
	quest_tracker = QuestTracker.new(state, quests, inventory)
	dialogue.line_started.connect(_on_dialogue_line_started)
	# The box first: a conversation that goes on with the next speaker (leads_on) opens it again.
	dialogue_box.bind(dialogue)
	dialogue.finished.connect(_on_dialogue_finished)
	dialogue.choice_made.connect(func(_index: int, choice: DialogueChoice) -> void: _travel_after = choice.travel_to)
	quest_hud.bind(quest_tracker)
	if toast != null:
		inventory.item_added.connect(func(id: StringName) -> void:
			toast.show_message(Toast.ITEM_FORMAT % inventory.definition(id).display_name))
	quest_tracker.quest_updated.connect(_on_quest_updated)
	quest_tracker.start_auto_quests()
	modes.mode_changed.connect(_on_mode_changed)
	if sign_view != null:
		LevelLinks.hold_while_open(sign_view.opened, sign_view.closed, ModeController.Mode.MENU, modes)
	if student_card_reminder != null:
		inventory.item_added.connect(_on_student_card_added)


## Wires a newly loaded level (PD-018), after undoing the previous level's connections and guidance.
func bind_level(level: LevelFacade, away_map: CampusPixelMap = null) -> void:
	_unbind_level()
	_level = level
	player = level.player
	if player != null:
		player.stamina = _stamina
	detector = level.detector
	locations = level.locations
	gate = level.gate
	campus_map = level.campus_map
	overlay_map = campus_map if campus_map != null else away_map
	npcs = level.npcs
	_links.link(detector.focus_changed, prompt.show_target)
	_links.link(detector.focus_changed, func(target: Interactable) -> void:
		_sync_own_tag()
		if target != null and target == gate:
			gate.swipe()
		elif target is MinigameEntry and QuickTravel.opens_with((target as MinigameEntry).court_id):
			_on_location_entered((target as MinigameEntry).court_id))  # its Đi nhanh opens (PX-17)
	prompt.own_labels = player.overhead() if player != null else null
	prompt.player = player
	_links.link(detector.interaction_requested, _on_interaction_requested)
	_links.link(prompt.prompt_clicked, _on_prompt_clicked)
	_links.link(locations.location_entered, _on_location_entered)
	guidance = GuidanceWiring.new(quest_tracker, locations, npcs, objective_pointer, interact_hints, campus_map, detector, player, level, play_spots)
	guidance.debug_campus_access = debug_campus_access
	if interact_hints != null:
		interact_hints.bind(level.hint_sensor, detector)
	if toast != null:
		guidance.map_unlocked.connect(func() -> void:
			toast.show_message(Toast.MAP_UNLOCKED_TOUCH if touch_enabled else Toast.MAP_UNLOCKED))
		guidance.tour_started.connect(func() -> void:
			toast.show_message(Toast.PLAY_SPOTS_TOUCH if touch_enabled else Toast.PLAY_SPOTS))
		if overlay_map != null:
			_links.link(overlay_map.open_refused, toast.show_message.bind(Toast.MAP_LOCKED))
	if gate != null:
		gate.configure(state)
		if debug_campus_access and gate.barrier != null:
			gate.barrier.open()
	if sign_view != null:
		for reader in level.readable_signs:
			_links.link(reader.read_requested, sign_view.show_sign)
	if overlay_map != null:
		_links.bind_overlay(overlay_map, ModeController.Mode.MAP, modes)
	guidance.refresh()
	_on_mode_changed(modes.current())


## Takes the server's progress (G5): items, flags and quest steps, without the reward notices.
func load_progress(json: String) -> void:
	var saved := GameState.new()
	if saved.apply_progress_json(json):
		quest_tracker.follow_played(saved)
	state.apply_progress_json(json)
	if _student_card_objective() == null:
		_dismiss_student_card_reminder()
	quest_hud.show_current()
	if guidance != null:
		guidance.refresh(false)


func _unbind_level() -> void:
	_links.clear()
	_dismiss_student_card_reminder()
	if guidance != null:
		guidance.release()
	prompt.show_target(null)
	_active_target = null


## The card step allows its own building floor and the way back outdoors. An empty destination is a minigame.
func allow_student_activity(destination: StringName = &"") -> bool:
	if debug_campus_access and not destination.is_empty():
		return true
	var objective := _student_card_objective()
	if objective == null or destination == objective.level() or destination == &"level_campus":
		return true
	if student_card_reminder != null:
		student_card_reminder.show_arrived(CARD_REQUIRED_TEXT, "")
	return false


func _student_card_objective() -> QuestObjective:
	var objective := quest_tracker.active_objective()
	return objective if not state.has_student_card and objective != null and objective.give_items.has(GameState.STUDENT_CARD) else null


func _on_student_card_added(id: StringName) -> void:
	if id == GameState.STUDENT_CARD:
		_dismiss_student_card_reminder()


func _dismiss_student_card_reminder() -> void:
	if student_card_reminder != null:
		student_card_reminder.dismiss()


func _on_interaction_requested(target: Interactable) -> void:
	if _reopen_wait != null and _reopen_wait.time_left > 0.0:
		return
	var subject := quest_tracker.speaker_for(target.subject_id)
	var lines := quest_tracker.dialogue_for(subject)
	if lines == null:
		subject = target.subject_id
		lines = target.current_dialogue()
	if lines == null:
		# Nothing to say (e.g. a student card at the gate): an instant interaction.
		target.interact(player)
		target.finish_interaction()
		return
	if subject != target.subject_id:
		var speaker := _npc_of(subject)
		target = speaker.interactable if speaker != null else target
	_talk(lines, subject, target)


## Starts `subject`'s `lines`; `target` (may be null) turns to the player and the player to it.
func _talk(lines: DialogueData, subject: StringName, target: Interactable) -> void:
	if not dialogue.start(lines, subject):
		return
	_active_target = target
	_sync_dialogue_portrait(dialogue.current_line(), subject)
	modes.request(ModeController.Mode.DIALOGUE)
	if target != null:
		player.face_toward(target.global_position)
		target.interact(player)


## Next to someone to talk to, and while talking, the player's own name tag goes: it would cover their face (PX-08).
func _sync_own_tag() -> void:
	if player != null:
		var near := detector.focus != null and detector.focus.hint == Interactable.Hint.TALK
		player.overhead().set_quiet(near or modes.current() == ModeController.Mode.DIALOGUE)


func _on_dialogue_line_started(line: DialogueLine, _index: int, _count: int) -> void:
	_sync_dialogue_portrait(line, dialogue.subject_id())


func _sync_dialogue_portrait(line: DialogueLine, subject: StringName) -> void:
	if dialogue_box == null or line == null:
		return
	var def := _npc_definition_of(subject)
	var tex: Texture2D = def.portrait_for(line.expression) if def != null else null
	var rect := dialogue_box.get_node_or_null("%Portrait") as TextureRect
	if rect != null and rect.texture != tex:
		dialogue_box.set_portrait(tex)


func _npc_definition_of(subject_id: StringName) -> NPCDefinition:
	if subject_id.is_empty():
		return null
	if is_instance_valid(_active_target) and _active_target.get_parent() is NPC:
		var active_npc := _active_target.get_parent() as NPC
		if active_npc.definition != null and active_npc.definition.npc_id == subject_id:
			return active_npc.definition
	var npc := _npc_of(subject_id)
	return npc.definition if npc != null else null


func _npc_of(subject_id: StringName) -> NPC:
	if npcs != null:
		for child in npcs.get_children():
			if child is NPC and (child as NPC).npc_id() == subject_id:
				return child as NPC
	return null


func _on_dialogue_finished(subject_id: StringName) -> void:
	if dialogue_box != null:
		dialogue_box.set_portrait(null)
	if is_instance_valid(_active_target):
		_active_target.finish_interaction()
	_active_target = null
	if is_inside_tree():
		_reopen_wait = get_tree().create_timer(REOPEN_DELAY)
	modes.release(ModeController.Mode.DIALOGUE)
	_record(QuestTracker.TALKED_TO, subject_id)
	if not _travel_after.is_empty():
		var target := _travel_after
		_travel_after = &""
		travel_requested.emit(target)


## A step with a follow_up is done: its target says it once the player is free (the reward box for the step's items,
## shown a frame later, comes first). A step that leads_on: the next step's target speaks at once.
func _on_quest_updated(quest: QuestDefinition, step: int) -> void:
	var done: QuestObjective = quest.objectives[step - 1] if step > 0 and step <= quest.objectives.size() else null
	if done != null and done.leads_on and quest.objectives[step].dialogue != null and modes.is_exploring():
		var npc := _npc_of(quest.objectives[step].target_id)
		_talk(quest.objectives[step].dialogue, quest.objectives[step].target_id, npc.interactable if npc != null else null)
	if done != null and done.follow_up != null:
		_follow_up = [done.follow_up, done.target_id]
		_say_follow_up.call_deferred()


## Starts the waiting follow_up if the player explores (no level transition); otherwise the next return to EXPLORE does.
func _say_follow_up() -> void:
	if _follow_up.is_empty() or not modes.is_exploring() or _transition_locked or dialogue.is_active():
		return
	var lines: DialogueData = _follow_up[0]
	var subject: StringName = _follow_up[1]
	_follow_up = []
	if not dialogue.start(lines, subject):
		return
	_sync_dialogue_portrait(dialogue.current_line(), subject)
	modes.request(ModeController.Mode.DIALOGUE)


## A first visit counts for the exploration share (G10) even when no quest wants it.
func _on_location_entered(location_id: StringName) -> void:
	_record(QuestTracker.VISITED, location_id, state.mark_visited(location_id))


func _record(kind: StringName, id: StringName, report: bool = false) -> void:
	if quest_tracker.record_event(kind, id) or report:
		quest_event.emit(kind, id)


## A game was played to its end with no server to count it (MinigamesWiring.played_offline).
func count_game() -> void:
	_record(QuestTracker.PLAYED, &"")


func _on_prompt_clicked() -> void:
	if detector != null:
		detector.request_interaction()


func set_transition_locked(locked: bool) -> void:
	_transition_locked = locked
	if not locked and player != null and modes.is_exploring():
		player.set_controls_enabled(true, true)
	_on_mode_changed(modes.current())


func is_transition_locked() -> bool:
	return _transition_locked


## Only EXPLORE (and not during a level transition) gives the player the controls; an open overlay keeps its keys so
## its key and Esc close it.
func _on_mode_changed(mode: ModeController.Mode) -> void:
	var exploring := mode == ModeController.Mode.EXPLORE and not _transition_locked
	quest_hud.set_suppressed(mode != ModeController.Mode.EXPLORE)
	if toast != null:
		toast.hold(mode == ModeController.Mode.DIALOGUE)
	if not exploring:
		_dismiss_student_card_reminder()
	if exploring and not _follow_up.is_empty():
		_say_follow_up.call_deferred()
	if player == null:
		return
	player.set_controls_enabled(exploring)
	detector.enabled = exploring
	guidance.set_active(exploring)
	_sync_own_tag()
	_level.set_inspection_enabled(CampusDebugKeys.inspection_allowed(exploring))
	if overlay_map != null:
		var map_active := exploring or mode == ModeController.Mode.MAP
		overlay_map.set_process_unhandled_key_input(map_active)
		overlay_map.set_process_unhandled_input(map_active)
