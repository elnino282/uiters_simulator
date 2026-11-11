class_name ChapterWiring
extends RefCounted
## Bag and chapter-end wiring (CHAPTER_1 steps 5–6), split from GameplayRoot by feature (PD-002). Fills the bag
## when it opens, puts on a wearable item when asked (EQUIPPED for the quests), shows the uniform on the player,
## and opens the "Chương 1 hoàn thành" screen once the chapter_1_completed flag is set. Holds no game state; the
## views are optional. Method connections only: a lambda here would hold this object strongly from the systems.

const CHAPTER_FLAG := &"chapter_1_completed"

var _inventory: InventorySystem
var _tracker: QuestTracker
var _journal: JournalSystem
var _player: Player
var _bag: BagScreen
var _screen: ChapterCompleteScreen


func _init(inventory: InventorySystem, tracker: QuestTracker, journal: JournalSystem, player: Player, bag: BagScreen,
		screen: ChapterCompleteScreen) -> void:
	_inventory = inventory
	_tracker = tracker
	_journal = journal
	_player = player
	_bag = bag
	_screen = screen
	if _bag != null:
		_bag.visibility_changed.connect(_on_bag_visibility_changed)
		_bag.wear_requested.connect(_on_wear_requested)
	_inventory.outfit_changed.connect(_on_outfit_changed)
	_tracker.quest_completed.connect(_on_quest_completed)


func refresh_bag() -> void:
	if _bag == null:
		return
	var rows: Array[Dictionary] = []
	for id in _inventory.state.items:
		var item := _inventory.definition(id)
		if item != null:
			rows.append({"id": id, "name": item.display_name, "description": item.description,
				"wearable": item.wearable, "worn": _inventory.is_worn(id)})
	_bag.set_items(rows)


func _on_bag_visibility_changed() -> void:
	if _bag.visible:
		refresh_bag()


func _on_wear_requested(item_id: StringName) -> void:
	if _inventory.wear(item_id):
		_tracker.record_event(QuestTracker.EQUIPPED, item_id)
		refresh_bag()


## Only the UIT shirt is wearable so far, so any outfit shows the uniform look.
func _on_outfit_changed(item_id: StringName) -> void:
	if _player != null:
		_player.set_uniform(not item_id.is_empty())


func _on_quest_completed(_quest: QuestDefinition) -> void:
	if _screen == null or not _inventory.state.has_flag(CHAPTER_FLAG) or _screen.visible:
		return
	if _bag != null and _bag.visible:
		_bag.close()
	_screen.open(_journal.photo_count(), _journal.entries().size(), _inventory.state.play_seconds)
