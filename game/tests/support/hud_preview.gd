extends Control
## Preview-only glue for scenes/tests/gallery/hud_preview.tscn; the sample data lives in the scene.
## The UI scenes hide themselves in _ready, so the samples are shown here, already settled.

@export var samples: Array[Control] = []
@export var hud: QuestHud
@export var center_prompt: InteractionPrompt
@export var center_target: Interactable
@export var edge_prompt: InteractionPrompt
@export var edge_target: Interactable


func _ready() -> void:
	hud.show()
	center_prompt.show_target(center_target, false)
	edge_prompt.show_target(edge_target, false)
