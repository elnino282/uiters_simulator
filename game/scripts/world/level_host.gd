class_name LevelHost
extends Node
## Holds the active level under the persistent shell (PD-018). load_level() frees the old level and instances the new
## one as its only child, then reports the level's LevelFacade. Keeping the campus cached while an interior is active
## comes with the first interior (G5).

signal level_loaded(facade: LevelFacade)

## Every level root has its facade as a direct child with this name.
const FACADE_NAME := ^"LevelFacade"

var current: Node = null


func load_level(scene: PackedScene) -> LevelFacade:
	if current != null:
		remove_child(current)
		current.queue_free()
	current = scene.instantiate()
	add_child(current)
	var level_facade := facade()
	if level_facade == null:
		push_error("LevelHost: %s has no LevelFacade child" % scene.resource_path)
		return null
	level_loaded.emit(level_facade)
	return level_facade


func facade() -> LevelFacade:
	return current.get_node_or_null(FACADE_NAME) as LevelFacade if current != null else null
