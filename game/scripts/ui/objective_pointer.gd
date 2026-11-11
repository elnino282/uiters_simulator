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
const INK := Color("222034")
const HIGHLIGHT := Color("e5ac69")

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
	mark_position = (centre + away * t).round()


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
