class_name SeasonalEventList
extends Resource
## Every seasonal event (G12e, PD-077): data/events/events.tres. Read-only at runtime.

@export var events: Array[SeasonalEvent] = []


func find(event_id: StringName) -> SeasonalEvent:
	for event in events:
		if event.event_id == event_id:
			return event
	return null


## The event that gives `item_id`, or null.
func with_item(item_id: StringName) -> SeasonalEvent:
	for event in events:
		if not item_id.is_empty() and event.limited_item == item_id:
			return event
	return null
