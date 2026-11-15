class_name NPCDefinition
extends Resource
## Identity and presentation data for one NPC. Read-only at runtime (state belongs in GameState).
## Characters are fictional; no real person is depicted.

@export var npc_id: StringName
@export var display_name: String
@export_multiline var role: String
@export var dialogue: DialogueData
## Null keeps the scene's placeholder frames (the existing player frames).
@export var sprite_frames: SpriteFrames
## Placeholder distinction until approved NPC art exists.
@export var tint: Color = Color.WHITE
## A student NPC drawn as a paperdoll (G4): an AvatarLook JSON. Empty keeps the frames above.
@export var avatar_json: String = ""
@export var facing: Vector2 = Vector2.DOWN
