class_name MatchParams
extends Resource
## Tuning of the side-view versus match (G8R, PD-059), read-only at runtime: data/minigames/basketball/match.tres.
## World units are screen pixels of the 640x360 match screen: x along the floor (20 to 620), z height above it; the
## athletes stand on y = 0. Starting numbers come from Hoop Rivals (1200 px wide, so scaled by 0.533); tune after
## playtests. Times are ticks of the 60 Hz simulation unless a name says seconds. G8T (PD-061) replaced the shot meter
## with a shot judged by its release, and added the dunk in the air, the block over a whole jump, the stunning steal,
## the stance, the landing, the jump ball and the baseline inbound; those numbers are ours, tuned for this court.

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
## A tie at the end of a period plays another period this long, up to MatchRules.MAX_OVERTIMES (3), ending in a draw if still tied.
@export var overtime_seconds: int = 15
## Ticks the players stand still before the ball is live (start, after a basket, before an overtime).
@export var inbound_ticks: int = 60
## How far in front of the inbounder the defender stands.
@export var inbound_gap: float = 70.0
## After a basket the side scored on inbounds this far inside its own end of the floor (G8T).
@export var baseline_margin: float = 40.0
## The jump ball (start, overtime): the ball goes up from the centre at this height and speed; the two athletes
## stand tip_gap either side.
@export var tip_height: float = 90.0
@export var tip_speed: float = 330.0
@export var tip_gap: float = 30.0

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
@export var dash_cooldown_ticks: int = 12
## G8T-3: a dash costs dash_cost stamina (of stamina_max); stamina refills at stamina_per_second once the athlete has
## not dashed for stamina_delay_ticks. Not enough stamina: no dash.
@export var stamina_max: float = 100.0
@export var dash_cost: float = 35.0
@export var stamina_per_second: float = 70.0
@export var stamina_delay_ticks: int = 30
@export var jump_velocity: float = 315.0
## A jump lasts 2 · jump_velocity / jump_gravity seconds (about 1 s). It is steered in the air like running.
@export var jump_gravity: float = 613.0
## After a jump the athlete lands for this long: it can run but starts nothing new (G8T; shorter in G8T-2).
@export var land_ticks: int = 6
## A button pressed while busy (landing, a lunge, a fake, a stun) is still done if the athlete is free within this
## many ticks (G8T-2).
@export var buffer_ticks: int = 6

@export_group("Ball in the hands")
## The ball is this far in front of the body (along the facing).
@export var hand_forward: float = 14.0
## Height of the dribbled ball above the feet, and of the raised ball in a shot or a dunk.
@export var carry_height: float = 30.0
@export var release_height: float = 100.0

@export_group("Shot")
## G8T-2 (PD-062): J held with the ball jumps this fast and runs the meter; letting go shoots (ShotModel).
@export var shot_jump_velocity: float = 200.0
## The tick of the jump at which a release is best, and how many ticks either side are still green near the rim.
@export var sweet_tick: int = 20
@export var green_ticks: float = 4.0
## Beyond the green window the quality falls to 0 over this many ticks.
@export var falloff_ticks: int = 12
## The ball leaves the hands at this tick at the latest (a poor shot).
@export var max_hold_ticks: int = 40
## A defender closer than this (along x) narrows the green window, down to this share of it.
@export var pressure_range: float = 60.0
@export_range(0.0, 1.0) var pressure_min: float = 0.4
## A defender behind the shooter (away from the rim) presses as if it stood this many times as far.
@export var pressure_behind: float = 2.0
## Distance narrows it too: full width up to easy_range from the rim, down to far_green_min of it at hard_range.
@export var easy_range: float = 110.0
@export var hard_range: float = 300.0
@export_range(0.1, 1.0) var far_green_min: float = 0.35
## How far short or long of the rim's centre a shot may land: at full quality, at none, and extra per pixel beyond
## free range.
@export var min_error: float = 1.0
@export var max_error: float = 60.0
@export var free_range: float = 120.0
@export var distance_error: float = 0.02
## A shot from farther than arc_range peaks this much higher (above ball.arc_height) per pixel beyond it, so that a long
## one still drops into the ring.
@export var arc_range: float = 180.0
@export var arc_per_px: float = 0.18
## G8T-3: a shot from a W jump (J held in the air) has its window this many times as wide as a jump shot's.
@export var air_green_scale: float = 1.0
## A pump fake (S/↓ held with the ball) stays up while held; after letting go, a moment before anything else.
@export var fake_recover_ticks: int = 6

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
## G8T-4: counters pay more (a dunk blocked at the rim, a ball stolen in the air, a charge into a stance, a defender
## baited by a pump fake, the last one to the faker).
@export var energy_dunk_block: float = 30.0
@export var energy_air_steal: float = 25.0
@export var energy_charge: float = 20.0
@export var energy_bait: float = 10.0
## The super shot leaves the hands at this tick of its jump.
@export var super_ticks: int = 20
## From a jump the athlete hangs in the air this long first: the moment in which a swipe can still take the ball.
@export var air_super_ticks: int = 12

@export_group("Dunk")
## G8T: J in the air with the ball this close (|x − rim x|) to the rim attacked, feet at least dunk_min_z up, is a
## dunk: a glide of dunk_ticks to the rim, then the slam (it goes down with dunk_success; else it bricks off the
## rim). Nothing blocks a dunk once it started.
@export var dunk_range: float = 70.0
@export var dunk_min_z: float = 35.0
@export var dunk_ticks: int = 16
@export_range(0.0, 1.0) var dunk_success: float = 0.9
## G8T-4: a dunk can be blocked in its last dunk_block_ticks (the ball over the rim), except a super dunk.
@export var dunk_block_ticks: int = 8
## A blocked dunk's ball is swatted down this far from the rim, into the court.
@export var dunk_swat_distance: float = 80.0
## The dunker ends this far in front of the rim's centre, its raised ball this far above the rim.
@export var dunk_reach: float = 10.0
@export var dunk_lift: float = 10.0

@export_group("Steal")
## G8T, G8T-2: at steal_active_tick the lunge hits every opponent on the floor within steal_range_x in front (feet no
## higher than steal_reach_z). A holder is stunned for steal_stun_ticks and loses the ball; anyone else only staggers for
## stagger_ticks. The next lunge may start steal_cooldown_ticks after this one began, so the one hit has a moment to
## act before it.
@export var steal_range_x: float = 44.0
@export var steal_reach_z: float = 20.0
@export var steal_ticks: int = 16
@export var steal_active_tick: int = 8
## The stealer slides forward for this many ticks of the lunge.
@export var steal_lunge_ticks: int = 4
@export var steal_cooldown_ticks: int = 26
@export var steal_stun_ticks: int = 30
@export var stagger_ticks: int = 12
## G8T-4: a lunge that reaches nobody leaves the stealer off balance this long.
@export var whiff_stun_ticks: int = 18
## G8T-4: a jumper without the ball swipes (J or K, once a jump) at a ball held in the air within this reach of its
## arms, in front.
@export var air_steal_reach: float = 30.0

@export_group("Block")
## G8T: a jumper without the ball raises its arms for the whole jump, from the top of its body (body_height) up to
## block_reach above its feet; it blocks a ball within block_radius of them (x–z plane) that comes from the front
## (not yet past it), never one at the rim (goaltending).
@export var block_reach: float = 120.0
@export var block_radius: float = 16.0
## The hand does nothing this close to a rim (along x) at this height or higher.
@export var goaltend_x: float = 24.0
@export var goaltend_z: float = 130.0
## G8T-2: a blocked ball drops towards the blocker; the athlete blocked cannot touch it for this long.
@export var block_lock_ticks: int = 36

@export_group("Stance")
## S/↓ without the ball: the ball bounces off the planted body (back along x at this share of its speed).
@export_range(0.0, 1.0) var stance_bounce: float = 0.6
## G8T-4: a holder dashing into a stance falls (stunned this long) and the stance takes the ball.
@export var charge_stun_ticks: int = 40
## G8T-4: jumping at a pump fake within bait_range costs bait_land_ticks more on landing.
@export var bait_range: float = 70.0
@export var bait_land_ticks: int = 14

@export_group("Loose ball")
## A free ball is taken by an athlete within catch_radius along x, between its feet and catch_height above them.
@export var catch_radius: float = 20.0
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
