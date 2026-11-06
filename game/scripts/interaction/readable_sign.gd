class_name ReadableSign
extends Interactable
## A sign the player can read up close: reports its close-up image as a typed signal. Showing it is the
## job of whatever the level scene connects `read_requested` to (a SignView).

signal read_requested(closeup: Texture2D)

## The full-size image of the sign, drawn at 1x by the viewer.
@export var closeup: Texture2D


func interact(actor: Node2D) -> void:
	super.interact(actor)
	read_requested.emit(closeup)
