class_name InteractionPrompt
extends Label
## Shows "[E] <prompt>" for the focused Interactable; hidden when nothing is in reach.


func _ready() -> void:
	hide()


func show_target(target: Interactable) -> void:
	if target == null:
		hide()
		return
	text = "[E] %s" % target.prompt
	show()
