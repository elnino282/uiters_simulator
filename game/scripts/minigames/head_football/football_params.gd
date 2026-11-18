class_name FootballParams
extends Resource
## Pixel units and seconds. The same immutable tuning is shared by all prototype variants.

@export_range(1, 300) var match_seconds: int = 60
@export var run_speed: float = 240.0
@export var jump_speed: float = 470.0
@export var player_gravity: float = 1080.0
@export var ball_gravity: float = 655.0
@export var ground_rebound: float = 0.66
@export var rolling_drag: float = 48.0
@export var rebound: float = 0.74
@export var kick_speed: float = 480.0
## Flatter shots leave faster: speed scales by 1 + bonus * |horizontal share|.
@export var kick_flat_bonus: float = 0.25
## Any ball within this radius of the hip, below the top of the head, can be struck.
@export var kick_reach: float = 54.0
## Hybrid lifts the hip-to-ball direction by this much before normalizing.
@export var kick_upward_bias: float = 0.35
## Classic lofts a grass ball within this distance ahead of the feet.
@export var chip_reach: float = 18.0
@export var max_ball_speed: float = 940.0
