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
## The campus map (optional; levels without a map leave it empty). It may open only while exploring.
@export var campus_map: CampusPixelMap
## Guidance (PD-037), all optional: the "!"/edge arrow, the nearby-interactable icons and their sensor, and the NPC
## container used to find TALK_TO targets.
@export var objective_pointer: ObjectivePointer
@export var interact_hints: InteractHints
@export var hint_sensor: InteractionHintSensor
@export var npcs: Node2D
## Short notices (optional): items received, the map becoming available or still locked, photos.
@export var toast: Toast
## Photo mode and the Sổ tay album (PD-035), all optional. The camera's debug zoom is locked in photo mode.
@export var camera: PrototypeCamera
@export var photo_view: PhotoView
@export var journal_screen: JournalScreen
## Album slots in order (CHAPTER_1 §4).
@export var album: Array[CampusLocation] = []
## The bag (I) and the chapter-end screen (CHAPTER_1 steps 5–6), optional.
@export var bag_screen: BagScreen
@export var chapter_screen: ChapterCompleteScreen
## Saving (PD-019/022). An empty path saves nothing (main.tscn run directly, tests); the title screen sets both.
@export var save_path: String = ""
@export var resume_from_save: bool = false
@export var pause_menu: PauseMenu
@export var quests: Array[QuestDefinition] = []
## Every key item the game knows (PD-034).
@export var items: Array[ItemDefinition] = []

var state := GameState.new()
var dialogue := DialogueRunner.new(state)
var inventory: InventorySystem
var quest_tracker: QuestTracker
var modes := ModeController.new()
var guidance: GuidanceWiring
var journal: JournalSystem
var album_wiring: AlbumWiring
var chapter_wiring: ChapterWiring
var save_wiring: SaveWiring
var stuck_wiring: StuckWiring
var _active_target: Interactable = null


func _ready() -> void:
	inventory = InventorySystem.new(state, items)
	quest_tracker = QuestTracker.new(state, quests, inventory)
	detector.focus_changed.connect(prompt.show_target)
	detector.interaction_requested.connect(_on_interaction_requested)
	locations.location_entered.connect(_on_location_entered)
	dialogue.finished.connect(_on_dialogue_finished)
	dialogue_box.bind(dialogue)
	quest_hud.bind(quest_tracker)
	guidance = GuidanceWiring.new(quest_tracker, locations, npcs, objective_pointer, interact_hints, campus_map, detector, player)
	if interact_hints != null:
		interact_hints.bind(hint_sensor, detector)
	if toast != null:
		inventory.item_added.connect(func(id: StringName) -> void:
			toast.show_message(Toast.ITEM_FORMAT % inventory.definition(id).display_name))
		guidance.map_unlocked.connect(toast.show_message.bind(Toast.MAP_UNLOCKED))
		if campus_map != null:
			campus_map.open_refused.connect(toast.show_message.bind(Toast.MAP_LOCKED))
	journal = JournalSystem.new(state, quest_tracker, album)
	album_wiring = AlbumWiring.new(journal, locations, player, photo_view, journal_screen, toast)
	chapter_wiring = ChapterWiring.new(inventory, quest_tracker, journal, player, bag_screen, chapter_screen)
	save_wiring = SaveWiring.new(SaveService.new(save_path) if not save_path.is_empty() else null, state, player,
		quest_tracker, journal, gate, pause_menu, guidance, quest_hud, toast)
	stuck_wiring = StuckWiring.new(state, quest_tracker, locations, player, modes, pause_menu, save_wiring)
	if resume_from_save and save_wiring.resume():
		stuck_wiring.check_current_visit()
	quest_tracker.start_auto_quests()
	if gate != null:
		gate.configure(state)
	modes.mode_changed.connect(_on_mode_changed)
	if sign_view != null:
		sign_view.opened.connect(func() -> void: modes.request(ModeController.Mode.MENU))
		sign_view.closed.connect(modes.release.bind(ModeController.Mode.MENU))
	for overlay: Array in [[campus_map, ModeController.Mode.MAP], [photo_view, ModeController.Mode.PHOTO],
			[journal_screen, ModeController.Mode.MENU], [bag_screen, ModeController.Mode.MENU],
			[chapter_screen, ModeController.Mode.MENU]]:
		if overlay[0] != null:
			_bind_overlay(overlay[0], overlay[1])
	_on_mode_changed(modes.current())


## Play time for the chapter-end screen; stops while the tree is paused.
func _process(delta: float) -> void:
	state.play_seconds += delta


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
	quest_tracker.record_event(QuestTracker.TALKED_TO, subject_id)


func _on_location_entered(location_id: StringName) -> void:
	quest_tracker.record_event(QuestTracker.VISITED, location_id)


## An overlay that opens itself (map, photo view, Sổ tay) holds `mode` while visible, and closes again if another
## overlay already holds the controls.
func _bind_overlay(view: CanvasItem, mode: ModeController.Mode) -> void:
	view.visibility_changed.connect(func() -> void:
		if not view.visible:
			modes.release(mode)
		elif not modes.request(mode):
			view.hide())


## Only EXPLORE gives the player the controls; an open overlay keeps its keys so its key and Esc close it.
func _on_mode_changed(mode: ModeController.Mode) -> void:
	var exploring := mode == ModeController.Mode.EXPLORE
	player.set_controls_enabled(exploring)
	detector.enabled = exploring
	quest_hud.set_suppressed(not exploring)
	guidance.set_active(exploring)
	if campus_map != null:
		campus_map.set_process_unhandled_key_input(exploring or mode == ModeController.Mode.MAP)
	if photo_view != null:
		photo_view.set_process_unhandled_key_input(exploring or mode == ModeController.Mode.PHOTO)
	for menu: Control in [journal_screen, bag_screen, chapter_screen]:
		if menu != null:
			menu.set_process_unhandled_key_input(exploring or menu.visible)
	if camera != null:
		camera.zoom_locked = mode == ModeController.Mode.PHOTO
