class_name MinigameSign
extends Node2D
## A minigame's sign at the edge of its court (owner, 2026-12-02): the campus notice board with the game's name on a
## paper tag above it, so the court can be found from afar. The court's MinigameEntry stands at the same point.
## Display only. The name is a property of the root, not an override of Tag's text: the Godot 4.7.2 Web export dropped
## that override and every sign read "Sân".

## The name on the tag ("Sân bóng rổ").
@export var title: String = ""


func _ready() -> void:
	# Keep the static sign's text on the window canvas like the interaction prompt (PD-124).
	($TitleLayer as CanvasLayer).transform = global_transform
	($TitleLayer/Tag as Label).text = title
