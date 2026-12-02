class_name BubbleLayout
extends RefCounted
## Keeps chat bubbles of different characters from covering each other (chat audit A2). Pure: given each speaker's
## bubble rectangle where it would stand, it says how far to lift each one. The bubble lowest on screen keeps its
## place (that speaker stands in front); each next one rises above the bubbles it would cover. One that would rise more
## than `max_lift` is folded instead (-1), like distant bubbles in a crowd.

## Space kept between two stacked bubbles.
const GAP := 2.0
## Returned for a bubble that should fold.
const FOLD := -1.0


## The lift (pixels up) of each rectangle in `rects`, or FOLD. Empty rectangles keep 0.
static func arrange(rects: Array[Rect2], max_lift: float) -> PackedFloat32Array:
	var lifts := PackedFloat32Array()
	lifts.resize(rects.size())
	var order: Array[int] = []
	for i in rects.size():
		if rects[i].has_area():
			order.append(i)
	# Lowest bottom first; ties keep the given order so the layout does not flicker.
	order.sort_custom(func(a: int, b: int) -> bool:
		return rects[a].end.y > rects[b].end.y or (rects[a].end.y == rects[b].end.y and a < b))
	var placed: Array[Rect2] = []
	for i in order:
		var lift := 0.0
		var moved := true
		while moved and lift <= max_lift:
			moved = false
			var at := Rect2(rects[i].position - Vector2(0.0, lift), rects[i].size)
			for other in placed:
				if at.intersects(other):
					lift = rects[i].end.y - (other.position.y - GAP)
					moved = true
					break
		if lift > max_lift:
			lifts[i] = FOLD
			continue
		lifts[i] = lift
		placed.append(Rect2(rects[i].position - Vector2(0.0, lift), rects[i].size))
	return lifts
