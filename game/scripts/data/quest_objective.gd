class_name QuestObjective
extends Resource
## One step of a quest. Flat and ordered: no nested objectives (no Composite, PD-013).

enum Kind { TALK_TO, VISIT }

@export var kind: Kind = Kind.TALK_TO
## npc_* id for TALK_TO, loc_* id for VISIT.
@export var target_id: StringName
@export var description: String
## Optional lines the target says while this objective is current (TALK_TO only).
@export var dialogue: DialogueData
