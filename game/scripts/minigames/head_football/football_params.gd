class_name FootballParams
extends Resource
## Pixel units and seconds. The same immutable tuning is shared by all prototype variants.
## The ball runs at 0.75 of the players' clock: its speeds are 0.75 and its accelerations 0.5625 of the
## first prototype, so every arc keeps its shape and simply takes longer to fly.

@export_range(1, 300) var match_seconds: int = 60
@export var run_speed: float = 240.0
@export var jump_speed: float = 470.0
@export var player_gravity: float = 1080.0
@export var ball_gravity: float = 368.0
@export var ground_rebound: float = 0.5
@export var rolling_drag: float = 27.0
@export var rebound: float = 0.74
@export var kick_speed: float = 360.0
## Flatter shots leave faster: speed scales by 1 + bonus * |horizontal share|.
@export var kick_flat_bonus: float = 0.25
## Any ball within this radius of the hip, below the top of the head, can be struck.
@export var kick_reach: float = 54.0
## Hybrid lifts the hip-to-ball direction by this much before normalizing.
@export var kick_upward_bias: float = 0.35
## Classic lofts a grass ball within this distance ahead of the feet.
@export var chip_reach: float = 18.0
## Hybrid: a ball on the grass further ahead of the body than `chip_reach` is driven low at this angle (degrees); one
## at the toe is chipped as before.
@export var ground_drive_angle: float = 14.0
@export var max_ball_speed: float = 705.0
## Share of the ball's speed lost to the air each second.
@export_range(0.0, 1.0) var air_drag: float = 0.10
## Share of the ball's horizontal speed kept by a bounce on the grass.
@export_range(0.0, 1.0) var grass_grip: float = 0.9
## A header or body touch never sends the ball faster than this (kicks are not capped by it).
@export var touch_max_speed: float = 385.0
## Hybrid: how much of the closing speed a head gives back (1 + restitution; Classic keeps 1.42), how much of the
## player's own jump goes into a header, and the fastest a header leaves. Headers place the ball; shots score.
@export var head_rebound: float = 1.4
@export_range(0.0, 1.0) var header_jump_share: float = 0.5
@export var header_max_speed: float = 290.0
## Sideways speed given to a ball sitting still on top of a head, so it rolls off toward the goal that player attacks.
@export var head_slide: float = 30.0
## Ticks of the 3-2-1 before the first kick-off of a campus match (0 in the prototype).
@export var countdown_ticks: int = 90
## Upward speed of a ball pinched between two players pushing from opposite sides (enough to clear a head).
@export var squeeze_pop: float = 280.0
## A body (not a head) meeting a ball on the grass pushes it on gently, so a runner dribbles instead of blasting it.
@export var dribble_rebound: float = 1.15
## Ticks a nearly still ball may stay wedged against players or the frame before it is dropped back into play.
@export var stuck_ticks: int = 75
## Overhead (bicycle) kick: reach from the centre of the head to the ball above it, and power over a kick.
@export var bicycle_reach: float = 44.0
@export var bicycle_power: float = 1.15
## Hybrid: how much of its speed an overhead kick keeps off the wall above the goal it attacks, so it does not come all
## the way back into the kicker's own goal. Equal to `rebound`, it is a wall like any other.
@export_range(0.0, 1.0) var bicycle_wall_rebound: float = 0.5
## A slower ball meeting the chest or thigh from the front is cushioned: it bounces with 1 + this restitution.
@export var trap_speed: float = 260.0
@export var trap_rebound: float = 1.15
