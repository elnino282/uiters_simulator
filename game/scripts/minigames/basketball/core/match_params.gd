class_name MatchParams
extends Resource
## Tuning of the versus match (G8, PD-045), read-only at runtime: data/minigames/basketball/match.tres. Court units
## are pixels: x along the court, y across it, z height; the two rims hang above (±hoop_x, 0). Times are ticks of the
## 60 Hz simulation unless a name says seconds.

@export_group("Court")
## The ball and hoop physics (the same hoop as Ném bóng).
@export var ball: ShootoutParams = preload("res://data/minigames/basketball/shootout.tres")
@export var half_length: float = 480.0
@export var half_width: float = 100.0
@export var hoop_x: float = 440.0
## Shots from this far from the rim or farther score 3.
@export var three_point_radius: float = 150.0

@export_group("Rules")
@export var win_score: int = 11
## 0: no clock (offline). Online matches set it (PD-052).
@export var time_limit_seconds: int = 0
## Ticks the players stand still after a basket before the ball is live again.
@export var inbound_ticks: int = 60

@export_group("Movement")
@export var athlete_radius: float = 7.0
@export var run_speed: float = 130.0
@export var dribble_speed: float = 112.0
@export var dash_speed: float = 280.0
@export var dash_ticks: int = 10
@export var dash_cooldown_ticks: int = 90
@export var jump_velocity: float = 150.0
@export var jump_gravity: float = 520.0

@export_group("Shot")
## Height of the ball above the feet at release.
@export var release_height: float = 26.0
## The tick of the jump at which a release is best, and how many ticks either side are still green.
@export var sweet_tick: int = 17
@export var green_ticks: int = 4
## Beyond the green window the quality falls to 0 over this many ticks.
@export var falloff_ticks: int = 12
## A release before this tick is a pump fake, not a shot.
@export var fake_ticks: int = 7
@export var fake_recover_ticks: int = 10
## The ball leaves the hands at this tick at the latest.
@export var max_hold_ticks: int = 32
## A defender closer than this narrows the green window, down to this share of it.
@export var pressure_range: float = 40.0
@export_range(0.0, 1.0) var pressure_min: float = 0.4
## How far from the rim's centre a shot may land: at full quality, at none, and extra per pixel beyond free range.
@export var min_error: float = 2.0
@export var max_error: float = 60.0
@export var free_range: float = 90.0
@export var distance_error: float = 0.14

@export_group("Dunk")
@export var dunk_range: float = 70.0
@export var dunk_ticks: int = 22

@export_group("Steal")
@export var steal_range: float = 22.0
## Cosine of half the cone in front of the stealer.
@export_range(-1.0, 1.0) var steal_cone: float = 0.3
@export var steal_ticks: int = 14
## The tick of the lunge at which the hand reaches.
@export var steal_active_tick: int = 4
@export var steal_cooldown_ticks: int = 36
## A lunge that reaches nothing leaves the stealer standing this long.
@export var whiff_stun_ticks: int = 18

@export_group("Block")
## The blocker's hand above its feet, and how close hand and ball must be.
@export var block_reach: float = 34.0
@export var block_radius: float = 16.0
## A shot can be blocked only this many ticks after release (the ball is still low and near).
@export var block_window_ticks: int = 14
@export var block_cooldown_ticks: int = 40

@export_group("Pass and loose ball")
## How far above the release a pass peaks: low, so a defender in its way can take it.
@export var pass_apex: float = 12.0
## The passer cannot catch its own pass this long.
@export var pass_lock_ticks: int = 8
@export var catch_radius: float = 12.0
@export var catch_height: float = 46.0
## A blocked ball pops away with this speed, and nobody can pick it up at once.
@export var pop_speed: float = 90.0
@export var pop_up_speed: float = 120.0
@export var pop_lock_ticks: int = 10

@export_group("Online")
## Online matches end after this long: the team ahead wins, a tie plays on to the next basket (PD-052).
@export var online_time_limit_seconds: int = 360
## How far back (ticks) a steal or a block may be judged by what its player saw (lag compensation, G9: 150 ms).
@export var lag_comp_ticks: int = 9

@export_group("Rating")
## Elo of versus matches (G9, PD-055).
@export var elo_k: int = 32
@export var elo_start: int = 1200
