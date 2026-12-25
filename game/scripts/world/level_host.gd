class_name LevelHost
extends Node
## Holds the active level under the persistent shell (PD-018). load_level() replaces every level with a new one (the
## start of the game). enter() moves through a door to a level by ID (LevelDefinition): a `keep_loaded` level being
## left (the campus) stays cached in the tree, hidden and not processing, so its collision leaves physics but its
## NetLobby, set to process on its own, keeps the room and its RPC paths (PD-049); other levels are freed. Each
## arrival places the player on the door's spawn, snaps the level's camera onto the player, makes it current and reports
## the LevelFacade.
## The cached level lends its map (away_map): inside a building the campus map still opens, its pin where the
## player left the campus (owner, 2026-12-08).
## A full-screen minigame covers the current level (cover(), PERF-02): it is hidden and stopped the same way until the
## game closes. The login screen, which hides the whole view, covers it too (COVER_LOGIN, PERF-06); the level stays
## covered while anything covers it.

signal level_loaded(facade: LevelFacade)

## Every level root has its facade as a direct child with this name.
const FACADE_NAME := ^"LevelFacade"

## What covers the level: a full-screen minigame (the default) or the login screen.
const COVER_MINIGAME := &"minigame"
const COVER_LOGIN := &"login"

## The levels enter() can go to.
@export var levels: Array[LevelDefinition] = []

var current: Node = null
## The cached level while another one is active (only one at a time).
var cached: Node = null
## What _stop() hid in the cached level: canvas layers and people that were visible.
var _hidden: Array[Node] = []
## The current level while a full-screen minigame covers it, and what _stop() hid in it.
var _covered: Node = null
var _covered_hidden: Array[Node] = []
## What covers the level now (COVER_MINIGAME, COVER_LOGIN).
var _covers: Dictionary[StringName, bool] = {}


func load_level(scene: PackedScene) -> LevelFacade:
	_uncover_all()
	for level in [current, cached]:
		if level != null:
			var previous := level.get_node_or_null(FACADE_NAME) as LevelFacade
			if previous != null and previous.bench_seats != null:
				previous.bench_seats.stand()
			_free(level)
	cached = null
	current = scene.instantiate()
	add_child(current)
	_attach_surface()
	return _arrive()


## Moves to level `level_id`, with the player on spawn `spawn_id`. Null if the level or spawn is unknown.
func enter(level_id: StringName, spawn_id: StringName) -> LevelFacade:
	var definition := find_level(level_id)
	if definition == null:
		push_error("LevelHost: unknown level '%s'" % level_id)
		return null
	_uncover_all()
	var target: Node = null
	if cached != null and _id_of(cached) == level_id:
		target = cached
		cached = null
	if current != null:
		var previous := facade()
		if previous != null and previous.bench_seats != null:
			previous.bench_seats.stand()
		var leaving := find_level(_id_of(current))
		if leaving != null and leaving.keep_loaded:
			if cached != null:
				_free(cached)
			_park(current)
			cached = current
		else:
			_free(current)
	if target == null:
		target = definition.scene.instantiate()
		current = target
		add_child(target)
		_attach_surface()
		facade().place_player(spawn_id)
	else:
		current = target
		facade().place_player(spawn_id)
		_unpark(target)
	return _arrive()


func facade() -> LevelFacade:
	return current.get_node_or_null(FACADE_NAME) as LevelFacade if current != null else null


## The cached level's map while another level is active (null without one). It takes its own input and shows the
## canvas layer it lives in while it is open, though its level is parked.
func away_map() -> CampusPixelMap:
	if cached == null:
		return null
	var cached_facade := cached.get_node_or_null(FACADE_NAME) as LevelFacade
	return cached_facade.campus_map if cached_facade != null else null


## A full-screen minigame (or what `by` names) opened over the current level (true) or closed (false). While anything
## covers it, the level is hidden and stopped as a cached one is, so it is neither drawn nor run under the screen
## (PERF-02); its NetLobby, set to process on its own, and the shell's NetClient keep running.
func cover(on: bool, by: StringName = COVER_MINIGAME) -> void:
	if on:
		_covers[by] = true
	else:
		_covers.erase(by)
	if not _covers.is_empty() and _covered == null and current != null:
		_covered = current
		_stop(current, _covered_hidden)
	elif _covers.is_empty() and _covered != null:
		if is_instance_valid(_covered):
			_resume(_covered, _covered_hidden)
		_covered = null


## Whether something covers the current level now.
func is_covered() -> bool:
	return _covered != null


func find_level(level_id: StringName) -> LevelDefinition:
	for definition in levels:
		if definition.level_id == level_id:
			return definition
	return null


func _attach_surface() -> void:
	if current is CanvasItem:
		PixelSurface.attach(current as CanvasItem, true)


func _arrive() -> LevelFacade:
	var level_facade := facade()
	if level_facade == null:
		push_error("LevelHost: %s has no LevelFacade child" % current.scene_file_path)
		return null
	if level_facade.camera != null:
		# GF-04: on the player before the first frame, not one physics tick (and one interpolated slide) later.
		if level_facade.camera.has_method(&"snap_to_target"):
			level_facade.camera.call(&"snap_to_target")
		level_facade.camera.make_current()
	level_loaded.emit(level_facade)
	return level_facade


func _id_of(level: Node) -> StringName:
	var level_facade := level.get_node_or_null(FACADE_NAME) as LevelFacade
	return level_facade.level_id if level_facade != null else &""


## A level change shows the level again, whatever covered it: the screens that covered it cover the new one only if
## they say so again.
func _uncover_all() -> void:
	_covers.clear()
	cover(false)


func _free(level: Node) -> void:
	remove_child(level)
	level.queue_free()


## Hides a level and stops it (its bodies and areas leave physics); its canvas layers are hidden too.
func _park(level: Node) -> void:
	_stop(level, _hidden)
	var map := (level.get_node_or_null(FACADE_NAME) as LevelFacade).campus_map if level.has_node(FACADE_NAME) else null
	if map != null:
		map.hide()
		map.process_mode = Node.PROCESS_MODE_ALWAYS
		map.visibility_changed.connect(_show_away_map.bind(map))


func _unpark(level: Node) -> void:
	var map := (level.get_node_or_null(FACADE_NAME) as LevelFacade).campus_map if level.has_node(FACADE_NAME) else null
	if map != null and map.visibility_changed.is_connected(_show_away_map):
		map.visibility_changed.disconnect(_show_away_map)
		map.hide()
		map.process_mode = Node.PROCESS_MODE_INHERIT
	_resume(level, _hidden)


## Stops a level and takes it off the screen; the canvas layers and people it hid go in `hidden`. The level's root leaves
## every visibility layer instead of being hidden: `visible` would redraw all its thousands of nodes in the one frame
## that shows it again, a freeze of up to half a second on a phone-class CPU. The root's `visible` therefore stays true, so
## whatever goes by is_visible_in_tree() is hidden on its own: the canvas layers, which a parent does not hide either,
## and the people (their name tags draw on the window's canvas, OverheadLabels).
func _stop(level: Node, hidden: Array[Node]) -> void:
	level.process_mode = Node.PROCESS_MODE_DISABLED
	if level is CanvasItem:
		(level as CanvasItem).visibility_layer = 0
	hidden.clear()
	var level_facade := level.get_node_or_null(FACADE_NAME) as LevelFacade
	var parts := level.find_children("*", "CanvasLayer", true, false)
	if level_facade != null:
		parts.append_array(level_facade.people())
	for part in parts:
		if part.get(&"visible"):
			part.set(&"visible", false)
			hidden.append(part)


## Shows and runs again a level _stop() stopped, with what it hid.
func _resume(level: Node, hidden: Array[Node]) -> void:
	level.process_mode = Node.PROCESS_MODE_INHERIT
	if level is CanvasItem:
		(level as CanvasItem).visibility_layer = 1
	for part in hidden:
		if is_instance_valid(part):
			part.set(&"visible", true)
	hidden.clear()


## The parked level's map opened or closed: the canvas layer it lives in shows with it.
func _show_away_map(map: CampusPixelMap) -> void:
	var node := map.get_parent()
	while node != null and not node is CanvasLayer:
		node = node.get_parent()
	if node != null:
		(node as CanvasLayer).visible = map.visible
