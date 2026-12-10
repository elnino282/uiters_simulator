class_name PingpongAIParams
extends Resource
## One level of the table-tennis computer player (PD-104). Metres, seconds and ticks of the 60 Hz match.

@export var level_name: String = "Vừa"
## Ticks after the other seat's stroke before the computer starts to move for the ball.
@export var reaction_ticks: int = 12
## How fast its paddle goes to its place (a swing is as fast as the stroke needs).
@export var move_speed: float = 3.2
## How far off (one standard deviation, sideways) it judges where the ball will be: a base, and more for each m/s
## of the ball coming, each m/s of its surface's spin, each metre its paddle has to go, and each stroke of the rally.
@export var aim_error: float = 0.045
@export var error_per_speed: float = 0.006
@export var error_per_spin: float = 0.01
@export var error_per_reach: float = 0.03
@export var error_per_stroke: float = 0.003
## The forward speed of its swings, slowest and fastest.
@export var swing_min: float = 1.5
@export var swing_max: float = 4.5
## Where it sends the ball: between these distances past the net, and up to this far to each side.
@export var target_near: float = 0.6
@export var target_far: float = 1.1
@export var target_side: float = 0.45
## How far behind the ball its swing starts.
@export var backswing: float = 0.3
## Ticks it waits before its serve, shortest and longest.
@export var serve_wait_min: int = 45
@export var serve_wait_max: int = 85
