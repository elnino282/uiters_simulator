class_name BubbleArranger
extends Node
## Lays out the chat bubbles of the characters in view every frame (chat audit A2): asks `source` for their
## OverheadLabels, lifts the bubbles that would cover another's and folds the ones a crowd leaves no room for
## (BubbleLayout). The shell sets `source` (ChatWiring); without one it does nothing.

## How far a bubble may rise before it folds to "…".
const MAX_LIFT := 64.0

## Returns the OverheadLabels to lay out (an Array).
var source: Callable


func _process(_delta: float) -> void:
	if source.is_valid():
		arrange(source.call())


## Lays out `labels` once (tests call it directly).
static func arrange(labels: Array) -> void:
	var speaking: Array[OverheadLabels] = []
	var rects: Array[Rect2] = []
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
	var lifts := BubbleLayout.arrange(rects, MAX_LIFT)
	for i in speaking.size():
		var fold := lifts[i] == BubbleLayout.FOLD
		speaking[i].set_collapsed(fold)
		speaking[i].set_bubble_lift(0.0 if fold else lifts[i])
