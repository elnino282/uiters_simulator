class_name GateCheckpoint
extends Interactable
## The campus gate check (GDD §2 #5; first designed in MVP_CAMPUS_TOUR.md §5, at commit 50a2307 in docs/archive/): an Interactable that reads the player's papers from
## the injected GameState and reports the result as typed signals. It owns the card-check rule
## (kept out of GameplayRoot and UI, PD-002). The level scene connects `passage_granted` to the barrier;
## the checkpoint reads whether it is open to decide whether to show its hint from a distance.
## A player with a card does not stop: it is swiped as soon as they come within reach (swipe, PX-46).

## A student card came within reach of the gate, open or closed: the day's check-in (the shell).
signal card_presented
## A student card opened the closed gate: the guard's greeting (ReturnWiring).
signal card_shown
## The player may pass: at once with a card, after the guard's dialogue with only the letter.
signal passage_granted
## The player has neither paper; the refusal dialogue played and the barrier stays as it is.
signal passage_refused

enum Outcome { PASS, GUIDED, REFUSED }

const GREETING := preload("res://data/dialogue/gate_greeting.tres")
const TALK_PROMPT := "Nói chuyện"

## Played with the admission letter but no card (`gate_no_card`).
@export var no_card_dialogue: DialogueData
## Played with neither paper (`gate_refused`).
@export var refused_dialogue: DialogueData
@export var barrier: GateBarrier

var _state: GameState = null
var _pending: Outcome = Outcome.REFUSED
var _in_progress: bool = false
var _paper_prompt: String


func _ready() -> void:
	super._ready()
	_paper_prompt = prompt
	if barrier != null:
		barrier.opened.connect(_refresh_prompt)
		barrier.closed.connect(_refresh_prompt)
		_refresh_prompt()


## With the gate open the guard is only someone to talk to: the prompt goes under the feet, clear of the greeting.
func _refresh_prompt() -> void:
	prompt = TALK_PROMPT if _gate_is_open() else _paper_prompt
	hint = Hint.TALK if _gate_is_open() else Hint.LOOK


func _gate_is_open() -> bool:
	return barrier != null and barrier.is_open()


func configure(game_state: GameState) -> void:
	_state = game_state


func shows_hint() -> bool:
	return super.shows_hint() and not _gate_is_open()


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
	if _gate_is_open():
		return GREETING
	match outcome():
		Outcome.GUIDED:
			return no_card_dialogue
		Outcome.REFUSED:
			return refused_dialogue
	return null


## Presents the card, which counts at an open gate too (the letter or an earlier day opened it), and opens a closed
## gate. False when it opened nothing: no card, or the gate is open.
func swipe() -> bool:
	if outcome() != Outcome.PASS:
		return false
	card_presented.emit()
	if _gate_is_open():
		return false
	card_shown.emit()
	passage_granted.emit()
	return true


func interact(actor: Node2D) -> void:
	if _gate_is_open():
		super.interact(actor)
		return
	_pending = outcome()
	_in_progress = true
	super.interact(actor)
	if _pending == Outcome.PASS:
		swipe()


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
