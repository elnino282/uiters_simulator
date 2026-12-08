class_name BubbleArranger
extends Node
## Lays out the chat bubbles of the characters in view every frame (chat audit A2): asks `source` for their
## OverheadLabels, lifts the bubbles that would cover another's and folds the ones a crowd leaves no room for
## (BubbleLayout). People within NEAR of the player keep their place first, and among them whoever spoke last; no bubble
## covers the [E] prompt or the guidance mark. ChatWiring sets `source` and `listener`; without a source it does nothing.

## How far a bubble may rise before it folds to "…".
const MAX_LIFT := 64.0
## Pixels from the player within which someone speaks nearby.
const NEAR := 112.0
const NEAR_RANK := 1 << 40

## The HUD's marks no bubble may cover. Wired in the scene.
@export var prompt: Control
@export var pointer: ObjectivePointer

## Returns the OverheadLabels to lay out (an Array).
var source: Callable
## Returns where the player stands (a Vector2 in the level).
var listener: Callable


func _process(_delta: float) -> void:
	if source.is_valid():
		var labels: Array = source.call()
		arrange(labels, listener.call() if listener.is_valid() else Vector2.INF, _obstacles(labels))


## The prompt and the pointer's mark, in the coordinates of the characters.
func _obstacles(labels: Array) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if labels.is_empty():
		return out
	var to_level := (labels[0] as CanvasItem).get_canvas_transform().affine_inverse()
	if prompt != null and prompt.is_visible_in_tree():
		out.append(to_level * (prompt.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, prompt.size)))
	if pointer != null and pointer.is_visible_in_tree() and pointer.shown != ObjectivePointer.Shown.NONE:
		out.append(to_level * (pointer.get_global_transform_with_canvas() * pointer.mark_rect()))
	return out


## Lays out `labels` once, for a player at `at` (tests call it directly).
static func arrange(labels: Array, at: Vector2 = Vector2.INF, obstacles: Array[Rect2] = []) -> void:
	var speaking: Array[OverheadLabels] = []
	var rects: Array[Rect2] = []
	var ranks: Array[int] = []
	for item in labels:
		var label := item as OverheadLabels
		if label == null or not is_instance_valid(label):
			continue
		if not label.has_bubble():
			label.set_bubble_lift(0.0)
			label.set_collapsed(false)
			continue
		speaking.append(label)
		rects.append(label.bubble_rect())
		ranks.append(label.said_order() + (NEAR_RANK if label.global_position.distance_to(at) <= NEAR else 0))
	var lifts := BubbleLayout.arrange(rects, MAX_LIFT, ranks, obstacles)
	for i in speaking.size():
		var fold := lifts[i] == BubbleLayout.FOLD
		speaking[i].set_collapsed(fold)
		speaking[i].set_bubble_lift(0.0 if fold else lifts[i])
