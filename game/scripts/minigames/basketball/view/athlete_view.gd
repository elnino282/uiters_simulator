class_name AthleteView
extends Node2D
## One athlete of the versus match on screen (G8, PD-045). It only reads an AthleteState: where it stands (this
## node's position is the feet on the court, so the Y-sort is by the ground), how high it is (the body is drawn
## `z` pixels up, the shadow stays on the ground), which way it faces and what it is doing. The pose comes from the
## athlete sheet through VersusArt; without art it is the greybox figure of the Figma mock (a white block with a
## band in the team colour). Changing the art never touches the simulation.

const INK := Color("222034")
const PANEL := Color("eee5cf")
const SHADOW := Color(0.133, 0.125, 0.204, 0.35)
const TEAM_COLOURS: Array[Color] = [Color("c46c56"), Color("527a49")]
const RING_BACK := Color(0.4, 0.4, 0.4, 0.8)
const RING_GREEN := Color("a4bb72")
const RING_HAND := Color("e5ac69")
const RING_RADIUS := 20.0
## Simulation ticks per animation frame.
const TICKS_PER_FRAME := 7
const TAG_GAP := 4.0

var state: AthleteState
var art: VersusArt
var params: MatchParams
## Which sheet variant this athlete uses (teammates differ).
var variant: int = 0
var display_name: String = "":
	set(value):
		display_name = value
		queue_redraw()
## The local player's athlete shows the timing ring.
var is_local: bool = false
## Set by the screen each tick.
var has_ball: bool = false
var tick: int = 0
## Half-width of the green window now (ticks), for the ring.
var green_ticks: float = 4.0
## A short pose forced by an event (the pass), and for how many ticks more.
var _forced: StringName = &""
var _forced_ticks: int = 0


func force_pose(anim: StringName, ticks: int) -> void:
	_forced = anim
	_forced_ticks = ticks


## Called once per simulation tick after the state changed.
func refresh() -> void:
	position = state.pos.round()
	_forced_ticks = maxi(_forced_ticks - 1, 0)
	queue_redraw()


## The animation, its direction and its frame for the state now.
func pose() -> Array:
	var direction := &"side"
	if absf(state.facing.y) > absf(state.facing.x):
		direction = &"down" if state.facing.y > 0.0 else &"up"
	var moving := not state.vel.is_zero_approx()
	var by_time := tick / TICKS_PER_FRAME
	if _forced_ticks > 0:
		return [_forced, &"side", 0 if _forced_ticks > 6 else 1]
	match state.action:
		AthleteState.Action.JUMP_SHOT:
			return [&"shoot", &"side", 0 if state.action_tick < params.fake_ticks else 1]
		AthleteState.Action.FAKE:
			return [&"fake", &"side", 0 if state.action_tick < params.fake_recover_ticks / 2 else 1]
		AthleteState.Action.DUNK:
			return [&"dunk", &"side", mini(state.action_tick * 3 / maxi(params.dunk_ticks, 1), 2)]
		AthleteState.Action.STEAL:
			return [&"steal", &"side", 0 if state.action_tick < params.steal_active_tick else 1]
		AthleteState.Action.JUMP:
			return [&"block", &"side", 0 if state.vz > 0.0 else 1]
		AthleteState.Action.SUPER:
			return [&"shoot", &"side", 0]
		AthleteState.Action.SHOOT:
			return [&"shoot", &"side", 2]
		AthleteState.Action.DASH:
			return [&"dash", &"side", by_time]
		AthleteState.Action.STUN:
			return [&"steal", &"side", 1]
		AthleteState.Action.CELEBRATE:
			return [&"celebrate", &"side", tick / 12]
	if state.z > 0.0:
		return [&"shoot", &"side", 2]  # coming down after the release
	if has_ball:
		return [&"dribble", direction, by_time]
	return [&"run" if moving else &"idle", direction, by_time if moving else tick / 30]


func _draw() -> void:
	if state == null:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2(0, 0), 7.0, SHADOW)
	draw_set_transform(Vector2.ZERO)
	var lift := Vector2(0, -roundf(state.z))
	var sheet := art.athlete_sheet(state.team, variant) if art != null and art.has_athletes() else null
	var top := -32.0
	if sheet != null:
		var chosen := pose()
		var region := art.athlete_region(chosen[0], chosen[1], chosen[2])
		if region.size == Vector2.ZERO:
			region = art.athlete_region(&"idle", &"side", 0)
		var mirror: bool = chosen[1] == &"side" and state.facing.x < 0.0
		top = -region.size.y
		var target := Rect2(lift + Vector2(-region.size.x / 2.0, -region.size.y), region.size)
		if mirror:
			target = Rect2(target.position + Vector2(target.size.x, 0), Vector2(-target.size.x, target.size.y))
		draw_texture_rect_region(sheet, target, region)
	else:
		# Greybox: the Figma mock's figure.
		top = -24.0
		var body := Rect2(lift + Vector2(-5, -24), Vector2(10, 24))
		draw_rect(body.grow(1.0), INK)
		draw_rect(body, PANEL)
		draw_rect(Rect2(body.position + Vector2(0, 9), Vector2(10, 6)), TEAM_COLOURS[state.team])
		draw_rect(Rect2(lift + Vector2(state.facing.x * 5.0 - 1.0, -20), Vector2(2, 2)), INK)
	if is_local and state.action == AthleteState.Action.JUMP_SHOT:
		_draw_ring(lift + Vector2(0, top / 2.0))
	if not display_name.is_empty():
		_draw_tag(lift + Vector2(0, top - TAG_GAP))


## The timing ring: a grey circle, the green window around the sweet tick at the top, and a hand that goes round
## with the jump; let go while the hand is in the green.
func _draw_ring(centre: Vector2) -> void:
	var turn := TAU / float(params.max_hold_ticks)
	var start := -PI / 2.0 - params.sweet_tick * turn
	draw_arc(centre, RING_RADIUS, 0.0, TAU, 40, RING_BACK, 3.0)
	draw_arc(centre, RING_RADIUS, -PI / 2.0 - green_ticks * turn, -PI / 2.0 + green_ticks * turn, 12, RING_GREEN, 3.0)
	var angle := start + state.action_tick * turn
	draw_line(centre + Vector2.from_angle(angle) * (RING_RADIUS - 4.0), centre + Vector2.from_angle(angle) * (RING_RADIUS + 3.0), RING_HAND, 2.0)


func _draw_tag(base: Vector2) -> void:
	var font := get_theme_default_font_or_fallback()
	var font_size := 16
	var width := font.get_string_size(display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var box := Rect2(roundf(base.x - width / 2.0 - 3.0), roundf(base.y - 13.0), width + 6.0, 13.0)
	draw_rect(box, TEAM_COLOURS[state.team])
	draw_string(font, Vector2(box.position.x + 3.0, box.position.y + 11.0), display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, PANEL)


func get_theme_default_font_or_fallback() -> Font:
	return ThemeDB.get_project_theme().default_font if ThemeDB.get_project_theme() != null and ThemeDB.get_project_theme().default_font != null else ThemeDB.fallback_font
