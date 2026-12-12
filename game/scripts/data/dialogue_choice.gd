class_name DialogueChoice
extends Resource
## One answer the player can pick after a dialogue line (one level deep): the same speaker says the `reply` texts,
## then the conversation goes on with the next authored line. Choices change no saved state; `DialogueRunner.choice_made`
## tells which one was picked, and `travel_to` may name a place the player goes once the conversation closes. The
## reply is plain text (not DialogueLines) so the two resource scripts do not reference each other.

## Shown on the choice button: at most 26 characters so it fits one row (docs/art/UI_STYLE.md).
@export var text: String
## What the speaker of the offering line answers, one entry per line.
@export var reply: PackedStringArray = PackedStringArray()
## A QuickTravel target (`pool`, `pingpong`, …) the player is taken to once the conversation closes, where that place's
## minigame opens (the first play offer after the card and the polo); empty: the choice only answers.
@export var travel_to: StringName = &""
