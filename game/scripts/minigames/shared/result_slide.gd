class_name ResultSlide
extends Node
## The end of a match's sequence (GameFeel.finish): the result's cards slide up from under the screen. It moves only how
## they are drawn (Control.offset_transform_*; a Node2D's position), so the result's own scene, layout and focus know
## nothing of it. Until the slide is over (or, with no slide, for SHIELD_SECONDS) it takes every new press: the one that
## skipped the sequence may be the first of two, and the second must not land on the result's Đấu lại. A press during the
## slide ends it.

## How long the slide lasts, and how far down it starts (the viewport's height).
const SECONDS := 0.3
const DROP := 360.0
## Presses taken after a result that came without a slide (skipped, or with less motion).
const SHIELD_SECONDS := 0.2

var cards: Array[CanvasItem] = []
## Where each Node2D card belongs (card → position).
var _homes: Dictionary = {}
var _age: float = 0.0
var _life: float = SHIELD_SECONDS


## Slides `moved` up inside `page` (they are its descendants); with `slide` off they only get the short shield.
static func attach(page: Node, moved: Array[CanvasItem], slide: bool) -> ResultSlide:
	var node := ResultSlide.new()
	node.name = "ResultSlide"
	if slide:
		node.cards = moved
		node._life = SECONDS
		for card in moved:
			if card is Node2D:
				node._homes[card] = (card as Node2D).position
		node._place(0.0)
	page.add_child(node)
	return node


## The cards of a match's result page: every Control above its Overlay (the court behind it stands still).
static func cards_of(page: Node) -> Array[CanvasItem]:
	var found: Array[CanvasItem] = []
	var overlay := page.get_node_or_null(^"Overlay")
	for child in page.get_children():
		if child is Control and overlay != null and child.get_index() > overlay.get_index():
			found.append(child)
	return found


## A new key, button, click or tap: not a held key's echo, not the wheel, not a release.
static func is_press(event: InputEvent) -> bool:
	if not event.is_pressed() or event.is_echo():
		return false
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).button_index <= MOUSE_BUTTON_MIDDLE
	return event is InputEventKey or event is InputEventScreenTouch or event is InputEventJoypadButton or event is InputEventAction


func _process(delta: float) -> void:
	_age += delta
	if _age >= _life:
		finish()
	else:
		_place(_age / _life)


func _input(event: InputEvent) -> void:
	if is_press(event):
		get_viewport().set_input_as_handled()
		if not cards.is_empty():
			finish()


## The cards are in their place and the presses are the page's again.
func finish() -> void:
	_shift(0.0)
	cards = []
	set_process_input(false)
	set_process(false)
	queue_free()


## `share` of the way up, slowing down as it arrives, by whole pixels.
func _place(share: float) -> void:
	_shift(roundf(DROP * pow(1.0 - share, 3.0)))


## Every card is drawn `down` pixels under its place.
func _shift(down: float) -> void:
	for card: Variant in cards:
		if not is_instance_valid(card):
			continue  # the page was drawn again meanwhile
		if card is Control:
			card.offset_transform_enabled = down > 0.0
			card.offset_transform_visual_only = true
			card.offset_transform_position = Vector2(0.0, down)
		else:
			card.position = _homes[card] + Vector2(0.0, down)
