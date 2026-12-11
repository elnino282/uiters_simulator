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

signal level_loaded(facade: LevelFacade)

## Every level root has its facade as a direct child with this name.
const FACADE_NAME := ^"LevelFacade"

## The levels enter() can go to.
@export var levels: Array[LevelDefinition] = []

var current: Node = null
## The cached level while another one is active (only one at a time).
var cached: Node = null
## The cached level's canvas layers that were visible (a hidden Node2D does not hide them).
var _hidden_layers: Array[CanvasLayer] = []


func load_level(scene: PackedScene) -> LevelFacade:
	for level in [current, cached]:
		if level != null:
			_free(level)
	cached = null
	current = scene.instantiate()
	add_child(current)
	return _arrive()


## Moves to level `level_id`, with the player on spawn `spawn_id`. Null if the level or spawn is unknown.
func enter(level_id: StringName, spawn_id: StringName) -> LevelFacade:
	var definition := find_level(level_id)
	if definition == null:
		push_error("LevelHost: unknown level '%s'" % level_id)
		return null
	var target: Node = null
	if cached != null and _id_of(cached) == level_id:
		target = cached
		cached = null
	if current != null:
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


func find_level(level_id: StringName) -> LevelDefinition:
	for definition in levels:
		if definition.level_id == level_id:
			return definition
	return null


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


func _free(level: Node) -> void:
	remove_child(level)
	level.queue_free()


## Hides a level and stops it (its bodies and areas leave physics); its canvas layers are hidden too.
func _park(level: Node) -> void:
	level.process_mode = Node.PROCESS_MODE_DISABLED
	if level is CanvasItem:
		(level as CanvasItem).visible = false
	_hidden_layers.clear()
	for layer: CanvasLayer in level.find_children("*", "CanvasLayer", true, false):
		if layer.visible:
			layer.visible = false
			_hidden_layers.append(layer)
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
	level.process_mode = Node.PROCESS_MODE_INHERIT
	if level is CanvasItem:
		(level as CanvasItem).visible = true
	for layer in _hidden_layers:
		if is_instance_valid(layer):
			layer.visible = true
	_hidden_layers.clear()


## The parked level's map opened or closed: the canvas layer it lives in shows with it.
func _show_away_map(map: CampusPixelMap) -> void:
	var node := map.get_parent()
	while node != null and not node is CanvasLayer:
		node = node.get_parent()
	if node != null:
		(node as CanvasLayer).visible = map.visible
