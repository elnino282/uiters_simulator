class_name GateCheckpoint
extends Interactable
## The campus gate check (GDD §2 #5; first designed in MVP_CAMPUS_TOUR.md §5, at commit 50a2307 in docs/archive/): an Interactable that reads the player's papers from
## the injected GameState and reports the result as typed signals. It owns the card-check rule
## (kept out of GameplayRoot and UI, PD-002) but no state of its own and no barrier: the level
## scene connects `passage_granted` to a GateBarrier.

## A student card was shown; nothing is said (a quick card visual can observe this later).
signal card_shown
## The player may pass: at once with a card, after the guard's dialogue with only the letter.
signal passage_granted
## The player has neither paper; the refusal dialogue played and the barrier stays as it is.
signal passage_refused

enum Outcome { PASS, GUIDED, REFUSED }

## Played with the admission letter but no card (`gate_no_card`).
@export var no_card_dialogue: DialogueData
## Played with neither paper (`gate_refused`).
@export var refused_dialogue: DialogueData

var _state: GameState = null
var _pending: Outcome = Outcome.REFUSED
var _in_progress: bool = false


func configure(game_state: GameState) -> void:
	_state = game_state


## The card-check rule for the player's current papers.
func outcome() -> Outcome:
	if _state == null:
		push_warning("GateCheckpoint %s has no GameState; refusing" % name)
		return Outcome.REFUSED
	if _state.has_student_card:
		return Outcome.PASS
	if _state.has_admission_letter:
		return Outcome.GUIDED
	return Outcome.REFUSED


func current_dialogue() -> DialogueData:
	match outcome():
		Outcome.GUIDED:
			return no_card_dialogue
		Outcome.REFUSED:
			return refused_dialogue
	return null


func interact(actor: Node2D) -> void:
	_pending = outcome()
	_in_progress = true
	super.interact(actor)
	if _pending == Outcome.PASS:
		card_shown.emit()
		passage_granted.emit()


func finish_interaction() -> void:
	super.finish_interaction()
	if not _in_progress:
		return
	_in_progress = false
	match _pending:
		Outcome.GUIDED:
			passage_granted.emit()
		Outcome.REFUSED:
			passage_refused.emit()
