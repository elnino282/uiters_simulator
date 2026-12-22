class_name GreetOffer
extends Interactable
## The offer to greet someone nearby (PX-27), shown by the player's own [E] prompt. It has no shape, so it is in nobody's
## reach: it hands itself to the detector as the fallback, which anything within reach (an NPC, a door, a table) beats.
## It stands on whoever `choose` names each frame, its prompt above that character's name tag.

## Returns {peer, at (the character's place in the level), top (how high its name tag reaches above that), prompt}, or
## {} while there is nobody to greet.
var choose: Callable
var detector: InteractionDetector
## The member to greet; 0 for none.
var peer: int = 0


func _ready() -> void:
	super._ready()
	subject_id = &"greeting"
	show_hint = false
	top_level = true


func _process(_delta: float) -> void:
	var offer: Dictionary = choose.call() if choose.is_valid() else {}
	peer = int(offer.get("peer", 0))
	if peer != 0:
		global_position = offer.at
		marker_height = float(offer.top) + InteractionPrompt.MARKER_GAP
		prompt = str(offer.prompt)
	detector.fallback = self if peer != 0 else null
