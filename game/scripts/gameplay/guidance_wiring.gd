class_name GuidanceWiring
extends RefCounted
## Guidance wiring (PD-037), split from GameplayRoot by feature (PD-002). Finds the node the current objective points
## at and hands it to the ObjectivePointer ("!" and edge arrow), the InteractHints (no icon on the guided target) and
## the campus map (objective marker), and keeps the map locked until the map_unlocked story flag (PR 1.3).
## Holds no game state; every view is optional.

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


func _init(tracker: QuestTracker, locations: CampusLocations, npcs: Node, pointer: ObjectivePointer,
		hints: InteractHints, map: CampusPixelMap, detector: InteractionDetector = null) -> void:
	_tracker = tracker
	_locations = locations
	_npcs = npcs
	_pointer = pointer
	_hints = hints
	_map = map
	_tracker.quest_started.connect(func(_q: QuestDefinition) -> void: refresh())
	_tracker.quest_updated.connect(func(_q: QuestDefinition, _s: int) -> void: refresh())
	_tracker.quest_completed.connect(func(_q: QuestDefinition) -> void: refresh())
	if detector != null and pointer != null:
		detector.focus_changed.connect(func(target: Interactable) -> void: pointer.focus = target)


## The node the current objective points at: its marker location, else the VISIT/PHOTOGRAPH location, else the
## TALK_TO NPC.
func target_node() -> Node2D:
	var objective := _tracker.active_objective()
	if objective == null:
		return null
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
		_pointer.target_height = (node as NPC).interactable.marker_height if node is NPC else LOCATION_MARK_HEIGHT
	if _hints != null:
		_hints.exclude_point = node.global_position if node != null else Vector2.INF
	if _map != null:
		_map.set_objective(node.global_position if node != null else Vector2.ZERO, node != null)
		var was_locked := _map.locked
		_map.set_locked(not _tracker.state.has_flag(&"map_unlocked"))
		if was_locked and not _map.locked:
			map_unlocked.emit()


## Guidance shows only while exploring (ModeController).
func set_active(on: bool) -> void:
	if _pointer != null:
		_pointer.active = on
	if _hints != null:
		_hints.active = on
