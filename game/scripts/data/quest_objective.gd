class_name QuestObjective
extends Resource
## One step of a quest. Flat and ordered: no nested objectives (no Composite, PD-013).

enum Kind { TALK_TO, VISIT, PHOTOGRAPH, EQUIP }

## The level a step happens in when `level_id` is empty.
const CAMPUS: StringName = &"level_campus"

@export var kind: Kind = Kind.TALK_TO
## npc_* id for TALK_TO, loc_* id for VISIT and PHOTOGRAPH, item_* id for EQUIP.
@export var target_id: StringName
@export var description: String
## Optional lines the target says while this objective is current (TALK_TO only).
@export var dialogue: DialogueData
## Optional lines the target says on its own once this step is done and the player is free again (after the reward
## box): the first play offer after Huy's polo. Said once, in the session the step was done in; never saved.
@export var follow_up: DialogueData
## The `loc_*` anchor the guidance markers point at (PD-037). Empty: a VISIT points at its target location and a
## TALK_TO at the NPC with that id.
@export var marker_location_id: StringName
## The `level_*` the target is in (G5); empty for the campus. In another level the guidance points at the door there.
@export var level_id: StringName
## Rewards applied when this step completes (PD-032), in this order: items taken, items given, flags set.
@export var take_items: Array[StringName] = []
@export var give_items: Array[StringName] = []
@export var set_flags: Array[StringName] = []
## PHOTOGRAPH only: any `required_count` of these landmarks completes the step (CHAPTER_1 step 4). Empty: the step
## is just `target_id`.
@export var target_ids: Array[StringName] = []
@export var required_count: int = 1


## The landmarks this step accepts: `target_ids`, else `target_id`.
func targets() -> Array[StringName]:
	return target_ids if not target_ids.is_empty() else [target_id] as Array[StringName]


func level() -> StringName:
	return level_id if not level_id.is_empty() else CAMPUS
