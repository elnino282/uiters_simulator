class_name QuestObjective
extends Resource
## One step of a quest. Flat and ordered: no nested objectives (no Composite, PD-013).

enum Kind { TALK_TO, VISIT, PHOTOGRAPH }

@export var kind: Kind = Kind.TALK_TO
## npc_* id for TALK_TO, loc_* id for VISIT and PHOTOGRAPH.
@export var target_id: StringName
@export var description: String
## Optional lines the target says while this objective is current (TALK_TO only).
@export var dialogue: DialogueData
## The `loc_*` anchor the guidance markers point at (PD-037). Empty: a VISIT points at its target location and a
## TALK_TO at the NPC with that id.
@export var marker_location_id: StringName
## Rewards applied when this step completes (PD-032), in this order: items taken, items given, flags set.
@export var take_items: Array[StringName] = []
@export var give_items: Array[StringName] = []
@export var set_flags: Array[StringName] = []
