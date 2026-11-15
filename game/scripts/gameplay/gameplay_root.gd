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
## Every key item the game knows (PD-034).
@export var items: Array[ItemDefinition] = []

var state := GameState.new()
var dialogue := DialogueRunner.new(state)
var inventory: InventorySystem
var quest_tracker: QuestTracker
var modes := ModeController.new()
var guidance: GuidanceWiring
## The bound level's nodes (LevelFacade); optional ones stay null in levels without them.
var player: Player
var detector: InteractionDetector
var locations: CampusLocations
var gate: GateCheckpoint
var campus_map: CampusPixelMap
var hint_sensor: InteractionHintSensor
var npcs: Node2D
var _active_target: Interactable = null
## [Signal, Callable] pairs connected to the bound level, undone by the next bind_level().
var _level_links: Array[Array] = []


func _ready() -> void:
	inventory = InventorySystem.new(state, items)
	quest_tracker = QuestTracker.new(state, quests, inventory)
	dialogue.finished.connect(_on_dialogue_finished)
	dialogue_box.bind(dialogue)
	quest_hud.bind(quest_tracker)
	if toast != null:
		inventory.item_added.connect(func(id: StringName) -> void:
			toast.show_message(Toast.ITEM_FORMAT % inventory.definition(id).display_name))
	quest_tracker.start_auto_quests()
	modes.mode_changed.connect(_on_mode_changed)
	if sign_view != null:
		sign_view.opened.connect(func() -> void: modes.request(ModeController.Mode.MENU))
		sign_view.closed.connect(modes.release.bind(ModeController.Mode.MENU))


## Wires a newly loaded level (PD-018), after undoing the previous level's connections and guidance.
func bind_level(level: LevelFacade) -> void:
	_unbind_level()
	player = level.player
	detector = level.detector
	locations = level.locations
	gate = level.gate
	campus_map = level.campus_map
	hint_sensor = level.hint_sensor
	npcs = level.npcs
	_link(detector.focus_changed, prompt.show_target)
	_link(detector.interaction_requested, _on_interaction_requested)
	_link(locations.location_entered, _on_location_entered)
	guidance = GuidanceWiring.new(quest_tracker, locations, npcs, objective_pointer, interact_hints, campus_map, detector, player, level)
	if interact_hints != null:
		interact_hints.bind(hint_sensor, detector)
	if toast != null:
		guidance.map_unlocked.connect(toast.show_message.bind(Toast.MAP_UNLOCKED))
		if campus_map != null:
			_link(campus_map.open_refused, toast.show_message.bind(Toast.MAP_LOCKED))
	if gate != null:
		gate.configure(state)
	if sign_view != null:
		for reader in level.readable_signs:
			_link(reader.read_requested, sign_view.show_sign)
	if campus_map != null:
		_bind_overlay(campus_map, ModeController.Mode.MAP)
	guidance.refresh()
	_on_mode_changed(modes.current())


## Takes the server's progress (G5): items, flags and quest steps, without the reward notices.
func load_progress(json: String) -> void:
	state.apply_progress_json(json)
	quest_hud.show_current()
	if guidance != null:
		guidance.refresh()


func _link(sig: Signal, callable: Callable) -> void:
	sig.connect(callable)
	_level_links.append([sig, callable])


func _unbind_level() -> void:
	for link in _level_links:
		var sig: Signal = link[0]
		if is_instance_valid(sig.get_object()) and sig.is_connected(link[1]):
			sig.disconnect(link[1])
	_level_links.clear()
	if guidance != null:
		guidance.release()
	prompt.show_target(null)
	_active_target = null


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
	modes.request(ModeController.Mode.DIALOGUE)
	target.interact(player)


func _on_dialogue_finished(subject_id: StringName) -> void:
	if is_instance_valid(_active_target):
		_active_target.finish_interaction()
	_active_target = null
	modes.release(ModeController.Mode.DIALOGUE)
	_record(QuestTracker.TALKED_TO, subject_id)


func _on_location_entered(location_id: StringName) -> void:
	_record(QuestTracker.VISITED, location_id)


func _record(kind: StringName, id: StringName) -> void:
	if quest_tracker.record_event(kind, id):
		quest_event.emit(kind, id)


## An overlay that opens itself (the map) holds `mode` while visible, and closes again if another
## overlay already holds the controls.
func _bind_overlay(view: CanvasItem, mode: ModeController.Mode) -> void:
	_link(view.visibility_changed, func() -> void:
		if not view.visible:
			modes.release(mode)
		elif not modes.request(mode):
			view.hide())


## Only EXPLORE gives the player the controls; an open overlay keeps its keys so its key and Esc close it.
func _on_mode_changed(mode: ModeController.Mode) -> void:
	var exploring := mode == ModeController.Mode.EXPLORE
	quest_hud.set_suppressed(not exploring)
	if player == null:
		return
	player.set_controls_enabled(exploring)
	detector.enabled = exploring
	guidance.set_active(exploring)
	if campus_map != null:
		campus_map.set_process_unhandled_key_input(exploring or mode == ModeController.Mode.MAP)
