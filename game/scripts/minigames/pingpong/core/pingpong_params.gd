class_name PingpongParams
extends Resource
## Tuning of the table-tennis match (PD-104). Metres and seconds; counters are ticks of the 60 Hz match. The table's
## top is y = 0, the net stands on z = 0, seat 0 plays from +z and seat 1 from -z. A seat's own frame has x to its
## right and `depth` as the distance from the net, so both seats read the same numbers (seat 1 is seat 0 turned half
## a turn about the net's middle).

@export_group("Rules")
@export var points_to_win: int = 11
@export var win_by: int = 2
## The first to this many points wins whatever the lead.
@export var points_cap: int = 21
## Points a seat serves before the serve changes hands; one each once both are a point from winning.
@export var serves_per_turn: int = 2
## Ticks between a point and the next serve.
@export var point_pause_ticks: int = 45
## Whether a serve must bounce on the server's own half first.
@export var serve_own_bounce: bool = true

@export_group("Table")
@export var table_length: float = 2.74
@export var table_width: float = 1.525
## The floor under the table's top, and how thick the top is.
@export var table_height: float = 0.76
@export var table_thickness: float = 0.05
@export var net_height: float = 0.1525
## How far the net reaches past each side of the table.
@export var net_overhang: float = 0.1525
## A ball this far from the table's middle on the floor plan has met the hall's wall.
@export var out_distance: float = 4.5

@export_group("Ball")
@export var ball_radius: float = 0.02
## Slower than the world's 9.81: the ball hangs, as in the play the match is tuned to (docs/PINGPONG.md).
@export var gravity: float = 5.6
## Quadratic drag: a = -drag * |v| * v (a real ball in air is about 0.15).
@export var drag: float = 0.08
## The push of spin on a flying ball: a = magnus * (spin x v), spin in rad/s (a real ball is about 0.0056).
@export var magnus: float = 0.005
## Bounce off the table: restitution = bounce - bounce_loss * |vertical speed|, never under bounce_min.
@export var bounce: float = 0.93
@export var bounce_loss: float = 0.015
@export var bounce_min: float = 0.6
## Friction of the table on a sliding ball.
@export var table_friction: float = 0.2
## Share of its speed through the net a ball keeps, reversed; and of its other speed.
@export_range(0.0, 1.0) var net_rebound: float = 0.15
@export_range(0.0, 1.0) var net_keep: float = 0.4
## Bounce and grip of the floor (the ball is out by then; this is only seen and heard).
@export_range(0.0, 1.0) var floor_bounce: float = 0.75
## Share of its speed onto the hall's wall a ball comes back with.
@export_range(0.0, 1.0) var wall_bounce: float = 0.4
## No ball flies faster.
@export var ball_speed_cap: float = 30.0

@export_group("Paddle")
## The surface the paddle moves on: its height over the table at the net, and its rise per metre away from the net
## (negative: the surface climbs toward the net, so a pointer going up the screen takes the paddle less far).
@export var plane_height: float = 0.4
@export var plane_slope: float = -0.12
## Reach of a paddle in its seat's frame: to each side of the middle, and from `near_depth` to `far_depth` from the net.
@export var reach_x: float = 1.2
@export var near_depth: float = 0.15
@export var far_depth: float = 2.2
## The seat's eye, in its own frame: its height over the table and its distance from the net. A paddle meets the
## ball it covers as seen from there, since that is how a player puts a paddle on a ball: the view's camera stands
## at the same place (PingpongViewParams.eye).
@export var sight_height: float = 1.05
@export var sight_depth: float = 3.22
## The paddle meets a ball that, seen from the eye, is inside this ellipse about the paddle's middle (half width,
## half height, on the paddle's upright face), and no further before or behind the paddle than `hit_reach`.
@export var hit_half_width: float = 0.12
@export var hit_half_height: float = 0.14
@export var hit_reach: float = 0.5
## Inputs the paddle's speed is measured over (each a tick apart), then smoothed: it follows a rise by `speed_rise`
## a tick and a fall by `speed_fall`, so a swing's peak is still there at the ball.
@export var speed_window: int = 4
@export_range(0.0, 1.0) var speed_rise: float = 0.6
@export_range(0.0, 1.0) var speed_fall: float = 0.15
@export var paddle_speed_cap: float = 9.0

@export_group("Stroke")
## Forward speed of the ball off the paddle: `stroke_swing` of the paddle's forward speed and `stroke_rebound` of
## the ball's speed onto it, between `stroke_min` and `stroke_max`.
@export var stroke_swing: float = 0.85
@export var stroke_rebound: float = 0.45
@export var stroke_min: float = 2.5
@export var stroke_max: float = 8.0
## Sideways: the ball goes the way the paddle swings as the seat's eye sees it (PingpongSim.seen_across: a swing
## straight up the screen sends it straight down the table wherever the paddle is). Its sideways speed is
## `stroke_aim` of its forward speed times the swing's lean (sideways over forward speed, the forward speed counted
## as at least `aim_floor`, the lean at most `aim_limit`). A still paddle lets the ball keep (1 - grip) of its own
## sideways speed; a paddle swinging at `aim_floor` or faster lets it keep none.
@export_range(0.0, 1.0) var stroke_grip: float = 0.75
@export var stroke_aim: float = 0.7
@export var aim_floor: float = 1.5
@export var aim_limit: float = 0.85
## The stroke's lift is solved so that the ball's underside passes this far over the net: `clear_soft` at
## `stroke_min`, `clear_hard` at `clear_hard_speed` and beyond (a hard ball flies flat, and long).
@export var clear_soft: float = 0.14
@export var clear_hard: float = 0.05
@export var clear_hard_speed: float = 6.0

@export_group("Spin")
## Spin the stroke leaves on the ball, each as a share of a speed of the paddle turned into rad/s by the ball's
## radius. Sidespin: of the paddle's speed across its face as seen (the ball curves back against the swing, a
## little: the swing's direction decides where it goes). Topspin: of
## its forward speed above `top_from` (the ball dips, and shoots forward off the table). Backspin: of its speed
## away from the net while the ball comes onto it (the ball floats, and sits up short).
@export var spin_side: float = 0.25
@export var spin_top: float = 0.5
@export var top_from: float = 3.0
@export var spin_back: float = 0.6
## No stroke leaves more spin than this (rad/s) about either axis.
@export var spin_cap: float = 200.0
## Share of the speed of a spinning ball's surface that a bounce off the table turns into the ball's own speed, as
## far as the energy that bounce lost allows.
@export_range(0.0, 1.0) var spin_bite: float = 0.35
## A ball that comes with sidespin leaves the paddle sideways by this share of its surface's speed.
@export var spin_react: float = 0.2

@export_group("Serve")
## Where the ball waits for the serve: its distance from the net, its height over the table, and how far from the
## middle it follows the server's paddle.
@export var serve_depth: float = 1.05
@export var serve_height: float = 0.2
@export var serve_reach_x: float = 0.6
## A paddle slower than this onto the waiting ball does not serve it.
@export var serve_min_speed: float = 0.5
## A serve leaves the paddle downward, bounces on the server's half and passes the net this far over it, at a
## forward speed between these two.
@export var serve_clear: float = 0.1
@export var serve_min: float = 2.4
@export var serve_max: float = 3.7


func half_length() -> float:
	return table_length * 0.5


func half_width() -> float:
	return table_width * 0.5


## The paddle's height over the table at `depth` from the net.
func plane_y(depth: float) -> float:
	return plane_height + plane_slope * depth


## A point of a seat's frame (x to its right, depth from the net) on the paddle's surface, in the table's frame.
func seat_point(seat: int, x: float, depth: float) -> Vector3:
	var turn := 1.0 if seat == 0 else -1.0
	return Vector3(x * turn, plane_y(depth), depth * turn)


## The eye of `seat`, in the table's frame.
func sight(seat: int) -> Vector3:
	return Vector3(0.0, sight_height, sight_depth if seat == 0 else -sight_depth)


## Where the paddle of `seat` must be, in its own frame (x, depth), to have a ball at `ball` (the table's frame) in
## its middle as the seat sees it; the depth stays within `hit_reach` of the ball and inside the paddle's reach.
func cover_point(seat: int, ball: Vector3) -> Vector2:
	var turn := 1.0 if seat == 0 else -1.0
	var depth := ball.z * turn
	var gap := depth - sight_depth
	if gap > -0.05:
		return Vector2(ball.x * turn, clampf(depth, near_depth, far_depth))
	# The line from the eye through the ball meets the paddle's surface (height = plane_height + plane_slope * d).
	var rise := (ball.y - sight_height) / gap
	var at := (plane_height - ball.y + rise * depth) / (rise - plane_slope) if absf(rise - plane_slope) > 0.001 else depth
	at = clampf(clampf(at, depth - hit_reach * 0.8, depth + hit_reach * 0.8), near_depth, far_depth)
	return Vector2(ball.x * turn * (at - sight_depth) / gap, at)


## The unit vector from `seat` toward the net.
static func forward(seat: int) -> Vector3:
	return Vector3(0.0, 0.0, -1.0 if seat == 0 else 1.0)


## The unit vector to the right of `seat`.
static func right(seat: int) -> Vector3:
	return Vector3(1.0 if seat == 0 else -1.0, 0.0, 0.0)


## The seat whose half `z` is on.
static func side_of(z: float) -> int:
	return 0 if z > 0.0 else 1


## Whether `won` points to `lost` end the match.
func decides(won: int, lost: int) -> bool:
	return won >= points_cap or (won >= points_to_win and won - lost >= win_by)


## Who serves when the seats have `a` and `b` points, seat `first` having served first.
@warning_ignore("integer_division")
func server_at(first: int, a: int, b: int) -> int:
	var close := points_to_win - 1
	if a >= close and b >= close:
		return (first + (2 * close) / serves_per_turn + (a + b - 2 * close)) % 2
	return (first + (a + b) / serves_per_turn) % 2
