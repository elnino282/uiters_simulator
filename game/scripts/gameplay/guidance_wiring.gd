class_name GuidanceWiring
extends RefCounted
## Guidance wiring (PD-037), split from GameplayRoot by feature (PD-002). Finds the node the current objective points
## at and hands it to the ObjectivePointer ("!" and edge arrow), the InteractHints (no icon on the guided target) and
## the campus map (objective marker), and keeps the map locked until the map_unlocked story flag (PR 1.3).
## Holds no game state; every view is optional. Method connections only, so release() can undo them when the level
## changes (a lambda would also keep this object alive from the tracker). A step in another level (G5) points at the
## bound level's door that leads there. With no step left, a quest that completed in this session starts the tour of the
## level's play spots (PlaySpots): the same "!" and arrow point at the nearest one the player has not stood at, after
## the shootout court (PlaySpots.COURT, or the door towards its level) unless the player picks the free tour.
## An's offer of the court (offer_due) waits while the player stands at the piano, where the quest ends, until the
## player walks away or closes the piano (ONB-04): it must not interrupt a first song.
## A meeting the player accepted (PD-085) takes the pointer over until it is cleared: set_meet_target.
## A quest step's door with a guide route (LevelExit.guide_route) hands its waypoints to the pointer (MAP-01).

## The map just became available (the flag was set by a quest reward).
signal map_unlocked
## A quest completed and there are play spots to show (the map marks them).
signal tour_started
## The tour started and the player is free for An's question about the court.
signal offer_due

## Locations have no sprite: the "!" floats this high above the ground point (clear of gate leaves and desks).
const LOCATION_MARK_HEIGHT := 28.0
## Where the court offer waits for the player to leave: the piano, the first quest's last step.
const OFFER_HOLD := &"loc_toa_a_piano"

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
## Which play spots the player has seen; kept by GameplayRoot across levels (null: no tour).
var _spots: PlaySpots
## Where an accepted meeting is (a play spot, or the inviter's node), ahead of the quest.
var _meet: Node2D = null


func _init(tracker: QuestTracker, locations: CampusLocations, npcs: Node, pointer: ObjectivePointer,
		hints: InteractHints, map: CampusPixelMap, detector: InteractionDetector = null, player: Node2D = null,
		level: LevelFacade = null, play_spots: PlaySpots = null) -> void:
	_tracker = tracker
	_locations = locations
	_npcs = npcs
	_pointer = pointer
	_hints = hints
	_map = map
	_player = player
	_level = level
	_spots = play_spots
	_tracker.quest_started.connect(_on_quest_event)
	_tracker.quest_updated.connect(_on_quest_updated)
	_tracker.quest_completed.connect(_on_quest_completed)
	if _locations != null:
		_locations.location_exited.connect(_on_location_exited)
	if detector != null and pointer != null:
		_detector = detector
		detector.focus_changed.connect(_on_focus_changed)


## Stops listening to the tracker, which outlives levels (PD-018): call it before a new level gets its own wiring.
func release() -> void:
	_tracker.quest_started.disconnect(_on_quest_event)
	_tracker.quest_updated.disconnect(_on_quest_updated)
	_tracker.quest_completed.disconnect(_on_quest_completed)
	if is_instance_valid(_locations) and _locations.location_exited.is_connected(_on_location_exited):
		_locations.location_exited.disconnect(_on_location_exited)
	if is_instance_valid(_detector) and _detector.focus_changed.is_connected(_on_focus_changed):
		_detector.focus_changed.disconnect(_on_focus_changed)


func _on_quest_event(_quest: QuestDefinition) -> void:
	refresh()


func _on_quest_updated(_quest: QuestDefinition, _step: int) -> void:
	refresh()


func _on_quest_completed(_quest: QuestDefinition) -> void:
	if _spots != null and not _spots.touring:
		_spots.touring = true
		_spots.court_first = true
		_spots.offer_waiting = true
		tour_started.emit()
		offer_when_free()
	refresh()


## Emits offer_due if the offer waits and the player is not at the piano (also on a new level: the offer that waited
## comes there).
func offer_when_free() -> void:
	if not (_locations != null and _locations.is_occupied(OFFER_HOLD)):
		_offer_now()


## The piano closed: the player's turn there is over, so the offer comes even at the piano.
func piano_closed() -> void:
	_offer_now()


func _on_location_exited(location_id: StringName) -> void:
	if location_id == OFFER_HOLD:
		_offer_now()


func _offer_now() -> void:
	if _spots != null and _spots.offer_waiting:
		_spots.offer_waiting = false
		offer_due.emit()


func _on_focus_changed(target: Interactable) -> void:
	_pointer.focus = target
	# Standing at a play spot is enough to know it: the tour moves on to the next one.
	if _spots != null and _level != null and target != null and _level.play_spots.has(target) and not _spots.is_seen(target):
		_spots.mark_seen(target)
		refresh()


## The node the current objective points at: the door towards its level when that is another level, else its marker
## location, else the VISIT/PHOTOGRAPH location, else the TALK_TO NPC.
func target_node() -> Node2D:
	if is_instance_valid(_meet) and _meet.is_inside_tree():
		return _meet
	var objective := _tracker.active_objective()
	if objective == null:
		return _next_play_spot()
	if objective.kind == QuestObjective.Kind.EQUIP:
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


## With no quest step left: the shootout court first (the door towards it in another level), then the nearest play
## spot of this level the touring player has not stood at, or null.
func _next_play_spot() -> Node2D:
	if _spots == null or _level == null:
		return null
	if _spots.court_pending():
		if _level.level_id != PlaySpots.COURT_LEVEL:
			return _level.exit_to(PlaySpots.COURT_LEVEL)
		for spot in _level.play_spots:
			if PlaySpots.id_of(spot) == PlaySpots.COURT:
				return spot
	return _spots.next(_level.play_spots, _player.global_position if _player != null else Vector2.ZERO)


## Points the guidance at a meeting place (null gives it back to the quest).
func set_meet_target(node: Node2D) -> void:
	_meet = node
	refresh()


## The player's answer after the first quest: the shootout court first (true) or the nearest spots (false).
func set_court_first(on: bool) -> void:
	if _spots != null:
		_spots.court_first = on
	refresh()


func meet_target() -> Node2D:
	return _meet if is_instance_valid(_meet) else null


func refresh() -> void:
	var node := target_node()
	if _pointer != null:
		_pointer.target = node
		_pointer.follower = _player
		_pointer.set_route(_route_to(node))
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
		var spots := PackedVector2Array()
		var names := PackedStringArray()
		if _level != null:
			for spot in _level.play_spots:
				spots.append(spot.global_position)
				# The names Rủ gặp uses for the same places (PD-085), else the spot's own prompt.
				names.append(str(MeetRules.SPOTS.get(String(spot.subject_id), [spot.prompt])[0]))
		_map.set_play_spots(spots, names)
		var was_locked := _map.locked
		_map.set_locked(not _tracker.state.has_flag(&"map_unlocked"))
		if was_locked and not _map.locked:
			map_unlocked.emit()


## The waypoints on the way to a quest step's door, in order (MAP-01: the straight line from gate A to Tòa A runs into
## the hedge by the road and leaves new players stuck); none for a meeting, the tour or other targets.
func _route_to(node: Node2D) -> Array[Node2D]:
	var points: Array[Node2D] = []
	if not (node is LevelExit) or meet_target() != null or _tracker.active_objective() == null:
		return points
	var route := (node as LevelExit).guide_route
	if route != null:
		for child in route.get_children():
			if child is Node2D:
				points.append(child)
	return points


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
