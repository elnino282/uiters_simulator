class_name MajorList
extends Resource
## UIT undergraduate majors for the student card (G4). Copied from the admissions site (`source_url`, checked on
## `checked_on`); the international joint programmes are left out. `short_names` fit the creator's selector;
## `names` are shown on the card. Read-only at runtime; IDs are stable.

@export var ids: Array[StringName] = []
@export var names: PackedStringArray = PackedStringArray()
@export var short_names: PackedStringArray = PackedStringArray()
@export var source_url: String = ""
@export var checked_on: String = ""


func has_id(id: StringName) -> bool:
	return ids.has(id)


func name_of(id: StringName) -> String:
	var i := ids.find(id)
	return names[i] if i >= 0 else ""


func short_name_of(id: StringName) -> String:
	var i := ids.find(id)
	return short_names[i] if i >= 0 else ""
