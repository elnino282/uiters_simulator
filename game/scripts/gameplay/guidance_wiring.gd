class_name GuidanceWiring
extends RefCounted
## Guidance wiring (PD-037), split from GameplayRoot by feature (PD-002). Finds the node the current objective points
## at and hands it to the ObjectivePointer ("!" and edge arrow), the InteractHints (no icon on the guided target) and
## the campus map (objective marker), and keeps the map locked until the map_unlocked story flag (PR 1.3).
## Holds no game state; every view is optional. Method connections only, so release() can undo them when the level
## changes (a lambda would also keep this object alive from the tracker). A step in another level (G5) points at the
## bound level's door that leads there.

## The map just became available (the flag was set by a quest reward).
signal map_unlocked

## Locations have no sprite: the "!" floats this high above the ground point (clear of gate leaves and desks).
const LOCATION_MARK_HEIGHT := 28.0

var _tracker: QuestTracker
var _locations: CampusLocations
var _npcs: Node
var _pointer: ObjectivePointer
var _hints: InteractHints
var _map: CampusPixelMap
var _player: Node2D
var _detector: InteractionDetector
## The bound level (null in tests without levels: every step is then taken to be here).
var _level: LevelFacade


func _init(tracker: QuestTracker, locations: CampusLocations, npcs: Node, pointer: ObjectivePointer,
		hints: InteractHints, map: CampusPixelMap, detector: InteractionDetector = null, player: Node2D = null,
		level: LevelFacade = null) -> void:
	_tracker = tracker
	_locations = locations
	_npcs = npcs
	_pointer = pointer
	_hints = hints
	_map = map
	_player = player
	_level = level
	_tracker.quest_started.connect(_on_quest_event)
	_tracker.quest_updated.connect(_on_quest_updated)
	_tracker.quest_completed.connect(_on_quest_event)
	if detector != null and pointer != null:
		_detector = detector
		detector.focus_changed.connect(_on_focus_changed)


## Stops listening to the tracker, which outlives levels (PD-018): call it before a new level gets its own wiring.
func release() -> void:
	_tracker.quest_started.disconnect(_on_quest_event)
	_tracker.quest_updated.disconnect(_on_quest_updated)
	_tracker.quest_completed.disconnect(_on_quest_event)
	if is_instance_valid(_detector) and _detector.focus_changed.is_connected(_on_focus_changed):
		_detector.focus_changed.disconnect(_on_focus_changed)


func _on_quest_event(_quest: QuestDefinition) -> void:
	refresh()


func _on_quest_updated(_quest: QuestDefinition, _step: int) -> void:
	refresh()


func _on_focus_changed(target: Interactable) -> void:
	_pointer.focus = target


## The node the current objective points at: the door towards its level when that is another level, else its marker
## location, else the VISIT/PHOTOGRAPH location, else the TALK_TO NPC.
func target_node() -> Node2D:
	var objective := _tracker.active_objective()
	if objective == null or objective.kind == QuestObjective.Kind.EQUIP:
		# Nothing to walk to: an EQUIP step is done in the bag.
		return null
	if _level != null and objective.level() != _level.level_id:
		return _level.exit_to(objective.level())
	if objective.kind == QuestObjective.Kind.PHOTOGRAPH and objective.marker_location_id.is_empty():
		return _nearest(_pending_anchors(objective))
	var location := objective.marker_location_id
	if location.is_empty() and objective.kind != QuestObjective.Kind.TALK_TO:
		location = objective.target_id
	if not location.is_empty():
		return _locations.get_location_anchor(location)
	if _npcs != null:
		for child in _npcs.get_children():
			if child is NPC and (child as NPC).npc_id() == objective.target_id:
				return child
	return null


func refresh() -> void:
	var node := target_node()
	if _pointer != null:
		_pointer.target = node
		_pointer.target_height = (node as NPC).interactable.marker_height if node is NPC \
				else (node as Interactable).marker_height if node is Interactable else LOCATION_MARK_HEIGHT
	if _hints != null:
		_hints.exclude_point = node.global_position if node != null else Vector2.INF
	if _map != null:
		var objective := _tracker.active_objective()
		var marks := PackedVector2Array()
		if objective != null and objective.kind == QuestObjective.Kind.PHOTOGRAPH and objective.marker_location_id.is_empty():
			for anchor in _pending_anchors(objective):
				marks.append(anchor.global_position)
		elif node != null:
			marks.append(node.global_position)
		_map.set_objectives(marks)
		var was_locked := _map.locked
		_map.set_locked(not _tracker.state.has_flag(&"map_unlocked"))
		if was_locked and not _map.locked:
			map_unlocked.emit()


## Anchors of the landmarks a photo step still accepts (CHAPTER_1 step 4: any of five).
func _pending_anchors(objective: QuestObjective) -> Array[Node2D]:
	var anchors: Array[Node2D] = []
	for id in _tracker.pending_targets(objective):
		var anchor := _locations.get_location_anchor(id)
		if anchor != null:
			anchors.append(anchor)
	return anchors


## The anchor nearest the player (the first one when there is no player).
func _nearest(anchors: Array[Node2D]) -> Node2D:
	var best: Node2D = null
	for anchor in anchors:
		if best == null or (_player != null and _player.global_position.distance_squared_to(anchor.global_position)
				< _player.global_position.distance_squared_to(best.global_position)):
			best = anchor
	return best


## Guidance shows only while exploring (ModeController).
func set_active(on: bool) -> void:
	if _pointer != null:
		_pointer.active = on
	if _hints != null:
		_hints.active = on
