class_name InventorySystem
extends RefCounted
## Key-item rules (PD-034): which items exist, giving and taking them. Ownership is stored in
## GameState.items; this class holds no state of its own besides the read-only definitions.

signal item_added(item_id: StringName)
signal item_removed(item_id: StringName)
## The player put on a wearable item (GameState.outfit).
signal outfit_changed(item_id: StringName)

var state: GameState
var _definitions: Dictionary[StringName, ItemDefinition] = {}


func _init(game_state: GameState, definitions: Array[ItemDefinition] = []) -> void:
	state = game_state
	for item in definitions:
		if item == null or item.item_id.is_empty():
			push_error("InventorySystem: item definition needs an id")
			continue
		_definitions[item.item_id] = item


## Every item this inventory knows (the wardrobe shows the ones not owned yet, G12d).
func definitions() -> Array[ItemDefinition]:
	var out: Array[ItemDefinition] = []
	out.assign(_definitions.values())
	return out


func definition(item_id: StringName) -> ItemDefinition:
	return _definitions.get(item_id)


func has_item(item_id: StringName) -> bool:
	return state.items.has(item_id)


## Adds a known item the player does not own yet. Returns true when the bag changed.
func give(item_id: StringName) -> bool:
	if not _definitions.has(item_id):
		push_error("InventorySystem: unknown item '%s'" % item_id)
		return false
	if has_item(item_id):
		return false
	state.items.append(item_id)
	item_added.emit(item_id)
	return true


## Removes an owned item. Returns true when the bag changed.
func take(item_id: StringName) -> bool:
	if not has_item(item_id):
		return false
	state.items.erase(item_id)
	item_removed.emit(item_id)
	return true


## Puts on an owned wearable item. Returns true when the outfit changed. There is no taking it off yet.
func wear(item_id: StringName) -> bool:
	var item := definition(item_id)
	if item == null or not item.wearable or not has_item(item_id) or is_worn(item_id):
		return false
	state.outfit = item_id
	outfit_changed.emit(item_id)
	return true


func is_worn(item_id: StringName) -> bool:
	return state.outfit == item_id
