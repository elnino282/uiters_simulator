class_name NPCDefinition
extends Resource
## Identity and presentation data for one NPC. Read-only at runtime (state belongs in GameState).
## Characters are fictional; no real person is depicted.

@export var npc_id: StringName
@export var display_name: String
@export_multiline var role: String
@export var dialogue: DialogueData
## Legacy fallback frames when `avatar_json` is empty.
@export var sprite_frames: SpriteFrames
@export var tint: Color = Color.WHITE
## Paperdoll look JSON (G4, PD-078).
@export var avatar_json: String = ""
@export var facing: Vector2 = Vector2.DOWN
## Optional 48x48 bust-up dialogue portraits keyed by expression (`default`, `happy`, `thinking`; PD-080).
@export var portraits: Dictionary[StringName, Texture2D] = {}


func portrait_for(expression: StringName = &"default") -> Texture2D:
	if portraits.has(expression):
		return portraits[expression]
	return portraits.get(&"default", null)
