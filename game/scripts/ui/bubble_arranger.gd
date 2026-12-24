class_name BubbleArranger
extends Node
## Lays out the chat bubbles of the characters in view every frame (chat audit A2): asks `source` for their
## OverheadLabels, lifts the bubbles that would cover another's and folds the ones a crowd leaves no room for
## (BubbleLayout). People within NEAR of the player keep their place first, and among them whoever spoke last; no bubble
## covers the [E] prompt or the guidance mark. It also keeps the name tags clear of each other (PX-14): where tags cover each
## other the nearest character's keeps its place and each one further off moves up a line, MAX_CROWD_NAMES high at most.
## In a bigger crowd (UI-10) only the player's own, friends', speakers' and the MAX_CROWD_NAMES nearest show; the rest
## hide until the pointer (`pointer_at`: a mouse, or on touch the last tap on the campus) is on that character.
## ChatWiring sets `source`, `listener` and `kept`; without a source it does nothing.

## How far a bubble may rise before it folds to "…".
const MAX_LIFT := 64.0
## Pixels from the player within which someone speaks nearby.
const NEAR := 112.0
const NEAR_RANK := 1 << 40
## In a crowd of name tags, how many besides the kept ones and the speakers show, the nearest to the player first.
const MAX_CROWD_NAMES := 6
## The highest a name tag rises: the last line of a pile of MAX_CROWD_NAMES tags (18 px each, BubbleLayout.GAP apart), from
## a character standing up to NAME_SPREAD lower than the pile's first.
const NAME_SPREAD := 28.0
const MAX_NAME_LIFT := (MAX_CROWD_NAMES - 1) * (18.0 + BubbleLayout.GAP) + NAME_SPREAD
## A raised tag stays raised until its character is this much nearer (pixels, per pixel it is raised) than the one below
## it, and its place is this clear on both sides: two people walking side by side do not swap lines at every step.
const NAME_STAY := 0.4
const NAME_CLEAR := 2.0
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


## Moves the name tags that would cover each other up a line, the nearest to a player at `at` staying in place, and hides
## those a crowd leaves no room for (UI-10): the `keep` labels and the speakers go first, and the one whose character the
## pointer is on (world point `pointer`) always shows. A raised name also hides while someone else's bubble is on it.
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
		var lift := label.name_lift()
		var local := label.tag_rect()
		var side := NAME_CLEAR if lift > 0.0 else 0.0
		rects.append(Rect2(label.global_position + local.position + Vector2(0.0, lift), local.size).grow_individual(side, 0.0, side, 0.0))
		distances.append((label.global_position.distance_to(at) if at.is_finite() else 0.0) + lift * NAME_STAY)
		pinned.append(label.has_bubble() or keep.has(label))
		if Rect2(label.global_position + REVEAL_BOX.position, REVEAL_BOX.size).has_point(pointer) \
				and (under == null or label.global_position.y > under.global_position.y):
			under = label
	var lifts := name_lifts(rects, distances, pinned)
	for i in named.size():
		var raised := Rect2(rects[i].position - Vector2(0.0, lifts[i]), rects[i].size)
		var hidden := lifts[i] == BubbleLayout.FOLD or (lifts[i] > 0.0 and named.any(func(other: OverheadLabels) -> bool:
				return other != named[i] and other.has_bubble() and other.shown_bubble_rect().intersects(raised)))
		named[i].set_name_lift(0.0 if hidden else lifts[i])
		named[i].set_name_hidden(hidden and named[i] != under)


## How far each of the name tags `rects` rises so that none covers another, or BubbleLayout.FOLD for one that hides. A
## tag that covers no other keeps its place; of the rest the nearest (`distances`) does, and each one further off rises
## above those it would cover. Only MAX_CROWD_NAMES of them show besides the `pinned` ones, which find room first.
static func name_lifts(rects: Array[Rect2], distances: Array[float], pinned: Array[bool]) -> PackedFloat32Array:
	var count := rects.size()
	if _all_apart(rects):
		var still := PackedFloat32Array()
		still.resize(count)
		for i in count:
			if not rects[i].has_area():
				still[i] = BubbleLayout.FOLD
		return still
	var order: Array[int] = []
	for i in count:
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		return distances[a] < distances[b] or (distances[a] == distances[b] and a < b))
	# BubbleLayout places the highest rank first: a tag on its own, then the nearest.
	var nearest: Array[int] = []
	nearest.resize(count)
	var first: Array[int] = []
	first.resize(count)
	var shown := rects.duplicate()
	var room := MAX_CROWD_NAMES
	for place in count:
		var i := order[place]
		var alone := true
		for j in count:
			if j != i and rects[i].intersects(rects[j]):
				alone = false
				break
		nearest[i] = count - place + (2 * count if alone else 0)
		first[i] = nearest[i] + (count if pinned[i] and not alone else 0)
		if not alone and not pinned[i]:
			room -= 1
			if room < 0:
				shown[i] = Rect2()
	# Who finds room, then the same tags by distance alone, so that a line said by someone moves no name.
	var chosen := BubbleLayout.arrange(shown, MAX_NAME_LIFT, first)
	for i in count:
		if chosen[i] == BubbleLayout.FOLD:
			shown[i] = Rect2()
	var lifts := BubbleLayout.arrange(shown, MAX_NAME_LIFT, nearest)
	if lifts.has(BubbleLayout.FOLD):
		lifts = chosen
	for i in count:
		if not shown[i].has_area():
			lifts[i] = BubbleLayout.FOLD
	return lifts


## Whether no two of `rects` touch: every tag then keeps its place.
static func _all_apart(rects: Array[Rect2]) -> bool:
	for i in rects.size():
		for j in i:
			if rects[i].intersects(rects[j]):
				return false
	return true
