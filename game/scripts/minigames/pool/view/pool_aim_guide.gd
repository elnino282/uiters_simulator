class_name PoolAimGuide
extends Node2D
## The aiming guide over the pool table (PD-102): the line from the cue ball to the first thing it meets (PoolAim),
## the ghost ball there, a short line the struck ball leaves on and a short one for the cue ball. It shows geometry
## only: no spin, no friction. A ball the player may not meet first gets a cross instead of the two lines.
## A child of PoolTableView, so it draws in table units. A view only.

const LINE := Color(0.93, 0.9, 0.81, 0.9)
const FAINT := Color(0.93, 0.9, 0.81, 0.55)
const WRONG := Color("c46c56")
## The longest the struck ball's and the cue ball's lines are (a full hit and a thin cut), before `reach`.
const OBJECT_LINE := 64.0
const CUE_LINE := 40.0
## Dashes of the line to the ghost ball.
const DASH := 6.0
const GAP := 4.0

var shown: bool = false
var from := Vector2.ZERO
## What PoolAim.first_contact found.
var contact: Dictionary = {}
## Whether the ball it meets may be met first.
var legal: bool = true
## The share of the two short lines on show (the computer's level, 1 against a friend).
var reach: float = 1.0
var radius: float = 6.0


## Shows the guide for a shot from `start`; `found` is PoolAim.first_contact's answer.
func point(start: Vector2, found: Dictionary, may_hit: bool, ball_radius: float) -> void:
	shown = true
	from = start
	contact = found
	legal = may_hit
	radius = ball_radius
	queue_redraw()


func clear() -> void:
	if shown:
		shown = false
		queue_redraw()


## The two short lines' lengths now: [the struck ball's, the cue ball's].
func lengths() -> Vector2:
	if not shown or int(contact.get("kind", PoolAim.Kind.NOTHING)) != PoolAim.Kind.BALL or not legal:
		return Vector2.ZERO
	var cut: float = contact.cut
	return Vector2(OBJECT_LINE * cos(cut), CUE_LINE * sin(cut)) * reach


func _draw() -> void:
	if not shown or contact.is_empty():
		return
	var at: Vector2 = contact.at
	var along := at - from
	var length := along.length()
	if length > radius:
		var step := along / length
		var done := radius + 2.0
		while done < length - radius:
			draw_line(from + step * done, from + step * minf(done + DASH, length - radius), FAINT, 1.0)
			done += DASH + GAP
	var kind := int(contact.kind)
	if kind != PoolAim.Kind.BALL:
		draw_arc(at, radius - 0.5, 0.0, TAU, 20, FAINT, 1.0)
		return
	if not legal:
		draw_arc(at, radius - 0.5, 0.0, TAU, 20, WRONG, 1.0)
		var arm := radius * 0.5
		draw_line(at - Vector2(arm, arm), at + Vector2(arm, arm), WRONG, 1.0)
		draw_line(at - Vector2(arm, -arm), at + Vector2(arm, -arm), WRONG, 1.0)
		return
	draw_circle(at, radius - 0.5, Color(LINE, 0.16))
	draw_arc(at, radius - 0.5, 0.0, TAU, 20, LINE, 1.0)
	var long := lengths()
	var normal: Vector2 = contact.normal
	var glance: Vector2 = contact.glance
	var struck := at + normal * (radius * 2.0)
	if long.x > 1.0:
		_line(struck + normal * radius, struck + normal * (radius + long.x), LINE)
	if long.y > 1.0 and glance != Vector2.ZERO:
		_line(at + glance * radius, at + glance * (radius + long.y), FAINT)


## A line that fades out towards its end.
func _line(start: Vector2, end: Vector2, colour: Color) -> void:
	draw_polyline_colors(PackedVector2Array([start, start.lerp(end, 0.55), end]),
			PackedColorArray([colour, colour, Color(colour, 0.12)]), 1.4)
