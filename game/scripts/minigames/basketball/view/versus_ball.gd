class_name VersusBall
extends Node2D
## The ball of the side-view versus match (G8R, PD-059; art v02). This node sits on the ball's centre on the screen:
## in a hand (the screen gives the athlete's `hand` anchor, the art wins for the picture while the simulation keeps
## its own hand point for the rules), or where MatchSim puts a free ball. Its 4 frames turn with the distance it
## travels, forward moving right and backward moving left. A super shot streams the flame behind it (flipped for a
## ball moving left), and a flying shot leaves faint arc dots. The screen draws it between the athletes and the
## hoops' front halves, so a ball that drops through the rim passes behind the near rim and the net.

var art: VersusArt
var feel: VersusFeel
## Signed pixels travelled along x (the spin).
var travelled: float = 0.0
## +1 or −1: which way it last moved.
var heading: float = 1.0
## The super shot's flame is shown.
var flaming: bool = false
## View ticks drawn (the flame's frames).
var view_ticks: int = 0
## Screen points of the arc dots of the shot in the air (relative to nothing: screen pixels).
var _dots: PackedVector2Array = PackedVector2Array()


func setup(versus_art: VersusArt, versus_feel: VersusFeel) -> void:
	art = versus_art
	feel = versus_feel


## Puts the ball's centre at `at` (screen pixels). `in_shot` keeps the arc dots of a flying shot; `super_shot` lights
## the flame.
func place(at: Vector2, in_shot: bool, super_shot: bool) -> void:
	var step := at.x - position.x
	if absf(step) > 0.01:
		heading = signf(step)
	travelled += step
	if in_shot:
		if _dots.is_empty() or _dots[_dots.size() - 1].distance_to(at) >= feel.arc_dot_spacing:
			_dots.append(at.round())
	else:
		_dots.clear()
	flaming = super_shot
	position = at.round()
	queue_redraw()


func frame() -> int:
	var count := int(art.part("ball").get("frames", 4))
	return posmod(floori(travelled / feel.ball_px_per_frame), maxi(count, 1))


func dot_count() -> int:
	return _dots.size()


func _draw() -> void:
	if art == null:
		return
	var dot := art.part_texture("fx_arc_dot")
	if dot != null:
		var centre := VersusArt.vector(art.part("fx_arc_dot").get("centre", [1, 1]))
		for point in _dots:
			draw_texture(dot, point - position - centre, Color(1, 1, 1, feel.arc_dot_alpha))
	if flaming:
		_draw_flame()
	var sheet := art.part_texture("ball")
	if sheet == null:
		return
	var region := art.part_region("ball", frame())
	var middle := VersusArt.vector(art.part("ball").get("centre", [8, 8]))
	var scale := feel.ball_scale
	draw_texture_rect_region(sheet, Rect2((-middle * scale).round(), (region.size * scale).round()), region)


## The flame's head on the ball's centre, its tail streaming back; drawn for a ball moving right, flipped for left.
func _draw_flame() -> void:
	var sheet := art.part_texture("fx_flame")
	if sheet == null:
		return
	var region := art.part_region("fx_flame", int(view_ticks * feel.flame_fps / 60.0))
	var head := VersusArt.vector(art.part("fx_flame").get("head", [36, 12]))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(heading, 1.0))
	draw_texture_rect_region(sheet, Rect2(-head.floor(), region.size), region)
	draw_set_transform(Vector2.ZERO)
