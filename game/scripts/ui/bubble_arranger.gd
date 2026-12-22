class_name BubbleArranger
extends Node
## Lays out the chat bubbles of the characters in view every frame (chat audit A2): asks `source` for their
## OverheadLabels, lifts the bubbles that would cover another's and folds the ones a crowd leaves no room for
## (BubbleLayout). People within NEAR of the player keep their place first, and among them whoever spoke last; no bubble
## covers the [E] prompt or the guidance mark. It also thins the name tags of a crowd (UI-10): where tags cover each other,
## only the player's own, friends', speakers' and the MAX_CROWD_NAMES nearest show, none covering another; the rest
## hide until the pointer (`pointer_at`: a mouse, or on touch the last tap on the campus) is on that character.
## ChatWiring sets `source`, `listener` and `kept`; without a source it does nothing.

## How far a bubble may rise before it folds to "…".
const MAX_LIFT := 64.0
## Pixels from the player within which someone speaks nearby.
const NEAR := 112.0
const NEAR_RANK := 1 << 40
## In a crowd of name tags, how many besides the kept ones and the speakers show, the nearest to the player first.
const MAX_CROWD_NAMES := 6
## Two name tags cover each other when more than this share of the smaller one is under the other.
const MAX_TAG_OVERLAP := 0.3
## Around a character's labels (local to them: the tag above, the sprite below), where the pointer shows a hidden name.
const REVEAL_BOX := Rect2(-12, -16, 24, 48)

## The HUD's marks no bubble may cover. Wired in the scene.
@export var prompt: Control
@export var pointer: ObjectivePointer

## Returns the OverheadLabels to lay out (an Array).
var source: Callable
## Returns where the player stands (a Vector2 in the level).
var listener: Callable
## Returns the OverheadLabels whose name always shows (an Array: the player's own and friends').
var kept: Callable
## Returns where the pointer is in the level (a Vector2, INF for nowhere); unset, the mouse position. The shell sets
## PlayerPicker.pointer_world: on a phone the mouse is wherever the last touch landed, often the stick.
var pointer_at: Callable


func _process(_delta: float) -> void:
	if source.is_valid():
		var labels: Array = source.call()
		var at: Vector2 = listener.call() if listener.is_valid() else Vector2.INF
		arrange(labels, at, _obstacles(labels))
		var where := Vector2.INF
		if pointer_at.is_valid():
			where = pointer_at.call()
		elif not labels.is_empty():
			where = (labels[0] as CanvasItem).get_global_mouse_position()
		arrange_names(labels, at, kept.call() if kept.is_valid() else [], where)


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


## Hides the name tags a crowd leaves no room for (UI-10), for a player at `at`: the `keep` labels and the speakers always
## show, and the one whose character the pointer is on (world point `pointer`).
static func arrange_names(labels: Array, at: Vector2 = Vector2.INF, keep: Array = [], pointer: Vector2 = Vector2.INF) -> void:
	var named: Array[OverheadLabels] = []
	var rects: Array[Rect2] = []
	var distances: Array[float] = []
	var pinned: Array[bool] = []
	var under: OverheadLabels = null
	for item in labels:
		var label := item as OverheadLabels
		if label == null or not is_instance_valid(label) or label.display_name().is_empty():
			continue
		named.append(label)
		var local := label.tag_rect()
		rects.append(Rect2(label.global_position + local.position, local.size))
		distances.append(label.global_position.distance_to(at) if at.is_finite() else 0.0)
		pinned.append(label.has_bubble() or keep.has(label))
		if Rect2(label.global_position + REVEAL_BOX.position, REVEAL_BOX.size).has_point(pointer) \
				and (under == null or label.global_position.y > under.global_position.y):
			under = label
	var shown := shown_names(rects, distances, pinned)
	for i in named.size():
		named[i].set_name_hidden(not shown[i] and named[i] != under)


## Which of the name tags `rects` show: a tag that covers no other, every `pinned` one, then by `distances` (nearest
## first) up to MAX_CROWD_NAMES of the others, each only where it covers none already shown.
static func shown_names(rects: Array[Rect2], distances: Array[float], pinned: Array[bool]) -> Array[bool]:
	var count := rects.size()
	var shown: Array[bool] = []
	shown.resize(count)
	shown.fill(false)
	var crowded: Array[int] = []
	for i in count:
		var alone := true
		for j in count:
			if j != i and tags_cover(rects[i], rects[j]):
				alone = false
				break
		if alone or pinned[i]:
			shown[i] = true
		else:
			crowded.append(i)
	crowded.sort_custom(func(a: int, b: int) -> bool:
		return distances[a] < distances[b] or (distances[a] == distances[b] and a < b))
	var room := MAX_CROWD_NAMES
	for i in crowded:
		if room == 0:
			break
		var clear := true
		for j in count:
			if shown[j] and tags_cover(rects[i], rects[j]):
				clear = false
				break
		if clear:
			shown[i] = true
			room -= 1
	return shown


## Whether two name tags cover each other: more than MAX_TAG_OVERLAP of the smaller one is under the other.
static func tags_cover(a: Rect2, b: Rect2) -> bool:
	var smaller := minf(a.get_area(), b.get_area())
	return smaller > 0.0 and a.intersection(b).get_area() > MAX_TAG_OVERLAP * smaller
