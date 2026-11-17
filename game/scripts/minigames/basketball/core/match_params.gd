class_name MatchParams
extends Resource
## Tuning of the side-view versus match (G8R, PD-059), read-only at runtime: data/minigames/basketball/match.tres.
## World units are screen pixels of the 640x360 match screen: x along the floor (20 to 620), z height above it; the
## athletes stand on y = 0. Starting numbers come from Hoop Rivals (1200 px wide, so scaled by 0.533); tune after
## playtests. Times are ticks of the 60 Hz simulation unless a name says seconds.

@export_group("Court")
## The ball and hoop physics (BallSim with y ≡ 0): rim height ball.rim_z, rim half width ball.rim_radius.
@export var ball: ShootoutParams = preload("res://data/minigames/basketball/versus_ball.tres")
## The floor runs from court_centre_x − half_length to court_centre_x + half_length (20 to 620).
@export var court_centre_x: float = 320.0
@export var half_length: float = 300.0
## The rims hang at court_centre_x ± rim_offset_x (58 and 582).
@export var rim_offset_x: float = 262.0
## A shot from this far (|x − rim x|) or farther scores 3.
@export var three_point_distance: float = 190.0

@export_group("Rules")
@export var match_seconds: int = 60
## A tie at the end of a period plays another period this long, again and again until someone leads.
@export var overtime_seconds: int = 15
## Ticks the players stand still before the ball is live (start, after a basket, before an overtime).
@export var inbound_ticks: int = 60
## How far in front of the inbounder (at the centre) the defender stands.
@export var inbound_gap: float = 70.0

@export_group("Movement")
## Half the width of an athlete: two athletes on the ground keep twice this apart.
@export var athlete_radius: float = 12.0
## Athletes whose feet are this far apart in height or more pass each other (one jumps over the other).
@export var body_height: float = 60.0
@export var run_speed: float = 152.0
@export var dribble_speed: float = 136.0
## A dash passes through the other athlete.
@export var dash_speed: float = 373.0
@export var dash_ticks: int = 9
@export var dash_cooldown_ticks: int = 84
@export var jump_velocity: float = 315.0
## A jump lasts 2 · jump_velocity / jump_gravity seconds (about 1 s); landing is its only cooldown.
@export var jump_gravity: float = 613.0

@export_group("Ball in the hands")
## The ball is this far in front of the body (along the facing).
@export var hand_forward: float = 14.0
## Height of the dribbled ball above the feet, and of the raised ball in a shot or a dunk.
@export var carry_height: float = 30.0
@export var release_height: float = 100.0

@export_group("Shot")
## Holding J jumps this fast; the meter's best tick is near the top of that jump.
@export var shot_jump_velocity: float = 200.0
## The tick of the jump at which a release is best, and how many ticks either side are still green.
@export var sweet_tick: int = 20
@export var green_ticks: int = 4
## Beyond the green window the quality falls to 0 over this many ticks.
@export var falloff_ticks: int = 12
## A release before this tick is a pump fake, not a shot.
@export var fake_ticks: int = 7
@export var fake_recover_ticks: int = 12
## The ball leaves the hands at this tick at the latest.
@export var max_hold_ticks: int = 40
## A defender closer than this (along x) narrows the green window, down to this share of it.
@export var pressure_range: float = 60.0
@export_range(0.0, 1.0) var pressure_min: float = 0.4
## How far short or long of the rim's centre a shot may land: at full quality, at none, and extra per pixel beyond
## free range.
@export var min_error: float = 1.0
@export var max_error: float = 60.0
@export var free_range: float = 120.0
@export var distance_error: float = 0.02

@export_group("Super shot")
## Energy 0 to energy_max. It grows by itself while the ball is live and with good plays; a full bar allows one
## Siêu ném (no error), which empties it.
@export var energy_max: float = 100.0
@export var energy_start: float = 35.0
@export var energy_per_second: float = 3.5
@export var energy_shot: float = 8.0
@export var energy_steal: float = 15.0
@export var energy_block: float = 18.0
@export var energy_score: float = 18.0
## The super shot leaves the hands at this tick of its jump.
@export var super_ticks: int = 20

@export_group("Dunk")
## Jumping with the ball this close (|x − rim x|) to the rim attacked is a dunk.
@export var dunk_range: float = 70.0
@export var dunk_ticks: int = 24
## The dunker ends this far in front of the rim's centre, its raised ball this far above the rim.
@export var dunk_reach: float = 10.0
@export var dunk_lift: float = 10.0

@export_group("Steal")
## The holder must be this close along x, in front of the stealer, with its feet no higher than steal_reach_z.
@export var steal_range_x: float = 40.0
@export var steal_reach_z: float = 30.0
@export var steal_ticks: int = 14
## The tick of the lunge at which the hand reaches.
@export var steal_active_tick: int = 4
@export var steal_cooldown_ticks: int = 45
## A lunge that reaches nothing leaves the stealer standing this long.
@export var whiff_stun_ticks: int = 18

@export_group("Block")
## The jumper's hand above its feet, and how close (x–z plane) hand and ball must be.
@export var block_reach: float = 105.0
@export var block_radius: float = 20.0
## A shot can be blocked only this many ticks after release (the ball is still near the shooter).
@export var block_window_ticks: int = 10

@export_group("Loose ball")
## A free ball is taken by an athlete within catch_radius along x, between its feet and catch_height above them.
@export var catch_radius: float = 16.0
@export var catch_height: float = 110.0
## A blocked ball pops away with this speed, and nobody can pick it up at once.
@export var pop_speed: float = 150.0
@export var pop_up_speed: float = 160.0
@export var pop_lock_ticks: int = 10

@export_group("Online")
## How far back (ticks) a steal or a block may be judged by what its player saw (lag compensation, G9: 150 ms).
@export var lag_comp_ticks: int = 9

@export_group("Rating")
## Elo of versus matches (G9, PD-055).
@export var elo_k: int = 32
@export var elo_start: int = 1200


## The x of the rim on `side` (+1: right, −1: left).
func rim_x(side: int) -> float:
	return court_centre_x + side * rim_offset_x


func min_x() -> float:
	return court_centre_x - half_length


func max_x() -> float:
	return court_centre_x + half_length
