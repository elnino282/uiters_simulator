class_name ObjectivePointer
extends Control
## Guidance to the current quest target (PD-037): a bobbing "!" above the target while it is on screen, and an arrow
## at the screen edge pointing at it while it is not. The arrow uses one of 8 fixed directions (no rotated sprites,
## STYLE_GUIDE) and every mark sits on whole pixels. Presentation only: GameplayRoot sets `target` and `active`.

enum Shown { NONE, MARK, ARROW }

const SAFE_MARGIN := 8.0
## The arrow's centre stays this far inside the safe margin, so the whole arrow is inside it.
const ARROW_INSET := 11.0
const BOB_SECONDS := 0.5
const GAP_ABOVE_TARGET := 3.0
## Half the arrow's box: the 10 px tip plus the 1 px bob.
const ARROW_EXTENT := 11.0
## Clear space between the arrow and a panel it avoids.
const AVOID_GAP := 4.0
const INK := Color("222034")
const HIGHLIGHT := Color("e5ac69")

## Panels the edge arrow must not hide under (the quest card, the toast). Wired in the scene.
@export var avoid: Array[Control] = []

var target: Node2D = null
## The Interactable the player can press E on. When it is the target, the [E] prompt takes over from the "!".
var focus: Interactable = null
## Height of the target's top above its origin (Interactable.marker_height for people and things).
var target_height: float = 20.0
var active: bool = true
## What is drawn this frame, where (whole pixels, this control's space) and, for the arrow, which way.
var shown: Shown = Shown.NONE
var mark_position: Vector2 = Vector2.ZERO
var arrow_direction: Vector2i = Vector2i.ZERO
var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_time += delta
	refresh()
	queue_redraw()


## Recomputes `shown`, `mark_position` and `arrow_direction` from the target's place on screen.
func refresh() -> void:
	shown = Shown.NONE
	if not active or not is_instance_valid(target) or not target.is_inside_tree():
		return
	var to_local := get_global_transform_with_canvas().affine_inverse()
	var foot: Vector2 = to_local * target.get_global_transform_with_canvas().origin
	var head := foot - Vector2(0, target_height + GAP_ABOVE_TARGET)
	var safe := Rect2(Vector2.ONE * SAFE_MARGIN, size - Vector2.ONE * SAFE_MARGIN * 2.0)
	if safe.grow(-6).has_point(head):
		if is_instance_valid(focus) and focus.global_position.distance_to(target.global_position) <= 12.0:
			return
		shown = Shown.MARK
		mark_position = head.round()
		return
	shown = Shown.ARROW
	var centre := size / 2.0
	var away := foot - centre
	var octant := wrapi(roundi(away.angle() / (PI / 4.0)), 0, 8)
	var angle := octant * PI / 4.0
	arrow_direction = Vector2i(roundi(cos(angle)), roundi(sin(angle)))
	# Where the line from the centre towards the target leaves the inset safe area.
	var box := safe.grow(-ARROW_INSET)
	var half := box.size / 2.0
	var t := minf(half.x / maxf(absf(away.x), 0.001), half.y / maxf(absf(away.y), 0.001))
	mark_position = _clear_of_panels((centre + away * t).round(), box)


## Slides the arrow along the screen edge it stands on until no visible `avoid` panel covers it. Keeps the
## direction: the target is off screen, so a short slide still points the right way.
func _clear_of_panels(at: Vector2, box: Rect2) -> Vector2:
	for panel in avoid:
		if not is_instance_valid(panel) or not panel.is_visible_in_tree():
			continue
		var blocked := Rect2(panel.global_position - global_position, panel.size).grow(AVOID_GAP + ARROW_EXTENT)
		if not blocked.has_point(at):
			continue
		var options: Array[Vector2] = []
		if is_equal_approx(at.y, box.position.y) or is_equal_approx(at.y, box.end.y):
			options.append_array([Vector2(blocked.end.x, at.y), Vector2(blocked.position.x - 1.0, at.y)])
		if is_equal_approx(at.x, box.position.x) or is_equal_approx(at.x, box.end.x):
			options.append_array([Vector2(at.x, blocked.end.y), Vector2(at.x, blocked.position.y - 1.0)])
		var best := at
		var best_distance := INF
		for option in options:
			var inside := option.x >= box.position.x - 0.5 and option.x <= box.end.x + 0.5 \
				and option.y >= box.position.y - 0.5 and option.y <= box.end.y + 0.5
			if inside and option.distance_to(at) < best_distance:
				best = option
				best_distance = option.distance_to(at)
		at = best.round()
	return at


## What the mark covers, in this control's space.
func mark_rect() -> Rect2:
	return Rect2(mark_position, Vector2.ZERO).grow(ARROW_EXTENT)


func _draw() -> void:
	match shown:
		Shown.MARK:
			var bob := Vector2(0, -1) if int(_time / BOB_SECONDS) % 2 == 1 else Vector2.ZERO
			UiMarks.draw_bitmap(self, mark_position + bob, UiMarks.EXCLAIM)
		Shown.ARROW:
			_draw_arrow(mark_position, Vector2(arrow_direction).normalized())


func _draw_arrow(centre: Vector2, d: Vector2) -> void:
	var p := Vector2(-d.y, d.x)
	# Nudges 1 px towards the target on the bob beat, so the arrow reads as "this way".
	centre += (d * 1.0).round() if int(_time / BOB_SECONDS) % 2 == 1 else Vector2.ZERO
	var outer := PackedVector2Array([centre + d * 10.0, centre - d * 7.0 + p * 9.0, centre - d * 7.0 - p * 9.0])
	var inner := PackedVector2Array([centre + d * 7.0, centre - d * 5.0 + p * 6.0, centre - d * 5.0 - p * 6.0])
	for i in 3:
		outer[i] = outer[i].round()
		inner[i] = inner[i].round()
	draw_colored_polygon(outer, INK)
	draw_colored_polygon(inner, HIGHLIGHT)
