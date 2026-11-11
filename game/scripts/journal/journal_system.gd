class_name JournalSystem
extends RefCounted
## Sổ tay rules (PD-021), album page only for now (PD-035). No state of its own: a photo is the PHOTOGRAPHED event
## count in GameState. Owned by GameplayRoot.

## A landmark was photographed for the first time.
signal entry_unlocked(location_id: StringName)

var _state: GameState
var _tracker: QuestTracker
var _album: Array[CampusLocation] = []


## `album` lists the album slots in order (CHAPTER_1 §4).
func _init(state: GameState, tracker: QuestTracker, album: Array[CampusLocation]) -> void:
	_state = state
	_tracker = tracker
	_album = album


func entries() -> Array[CampusLocation]:
	return _album


func has_photo(location_id: StringName) -> bool:
	return _state.count_of(QuestTracker.PHOTOGRAPHED, location_id) > 0


func photo_count() -> int:
	var count := 0
	for location in _album:
		if has_photo(location.location_id):
			count += 1
	return count


func percent() -> int:
	return 0 if _album.is_empty() else roundi(100.0 * photo_count() / _album.size())


## Records a valid photo (quests see PHOTOGRAPHED). Returns true the first time this landmark is photographed.
func photograph(location_id: StringName) -> bool:
	var first := not has_photo(location_id)
	_tracker.record_event(QuestTracker.PHOTOGRAPHED, location_id)
	if first:
		entry_unlocked.emit(location_id)
	return first
