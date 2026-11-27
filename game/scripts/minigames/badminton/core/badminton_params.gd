class_name BadmintonParams
extends Resource
## Tuning of the badminton match (PD-074). Pixel units and seconds; counters are ticks of the 60 Hz match.
## The starting values come from the flight and swing of the open clone b-z/StickFigureBadminton (990x660 at 15 ms a
## tick), scaled by 0.6 in space; the mechanics are written anew, no code or asset of it is used.

@export_group("Rules")
@export var points_to_win: int = 7
@export var win_by: int = 2
## The first to this many points wins whatever the lead.
@export var points_cap: int = 10
## Ticks of the 3-2-1 before the first serve (0: none).
@export var countdown_ticks: int = 90
## Ticks between a point and the next serve.
@export var point_pause_ticks: int = 70
## A server who waits this long serves high by itself.
@export var serve_timeout_ticks: int = 180

@export_group("Shuttle")
@export var shuttle_gravity: float = 986.0
## Share of its speed the shuttle loses each second, on each axis (linear drag): a = g - drag * v.
@export var shuttle_drag: float = 3.0
## Share of its sideways speed a shuttle keeps, reversed, off the net.
@export_range(0.0, 1.0) var net_rebound: float = 0.2
## Share of its sideways speed a shuttle keeps when it clips the tape and rolls over.
@export_range(0.0, 1.0) var tape_keep: float = 0.45
## How far above the net's top a shuttle still clips the tape.
@export var tape_height: float = 3.0

@export_group("Player")
@export var run_speed: float = 220.0
## Change of running speed per tick.
@export var run_accel: float = 40.0
@export var jump_speed: float = 420.0
@export var player_gravity: float = 1465.0
@export var jump_buffer_ticks: int = 6
## Share of the running speed left during the recovery of a lunge.
@export_range(0.0, 1.0) var lunge_run_share: float = 0.3

@export_group("Swing")
## One press: wind-up, then the racket can meet the shuttle, then recovery. A held key does not swing again.
@export var windup_ticks: int = 2
@export var active_ticks: int = 6
@export var recover_ticks: int = 9
@export var swing_buffer_ticks: int = 6
## Recovery after a lunge (a save), instead of recover_ticks.
@export var lunge_recover_ticks: int = 20
## The racket meets a shuttle between these distances from the chest, except in a wedge behind the back.
@export var reach_min: float = 18.0
@export var reach_max: float = 70.0
## Half-angle of that wedge, from the backward horizontal (degrees).
@export var back_wedge_deg: float = 41.0
## Contact on the strings' sweet band is Perfect, beyond it (the tip) Early, closer than `late_max` jammed (Late).
@export var sweet_min: float = 46.0
@export var sweet_max: float = 60.0
@export var late_max: float = 32.0
## A low shuttle in front, beyond the reach but within this, is saved by a lunge.
@export var lunge_reach: float = 90.0

@export_group("Shots")
## Speed along the racket's arc at contact, and the forward-and-up bias added to it.
@export var hit_speed: float = 960.0
@export var hit_bias: float = 480.0
## Each component of the lift of a shuttle below the chest.
@export var lift_speed: float = 1160.0
@export var perfect_power: float = 1.15
@export var late_power: float = 0.7
@export var save_power: float = 0.8
## A downward shot struck in the air.
@export var jump_smash_power: float = 1.25
## A smash met below the chest is only blocked, unless the contact is Perfect: it goes up at `block_rise` and comes
## down `block_depth` past the net, short enough to be attacked again. It is not lifted back deep for free.
@export var block_depth: float = 100.0
@export var block_rise: float = 640.0

@export_group("Touch")
## Holding toward the net at contact, feet on the floor, plays a touch instead: a drop that dies just past the net.
@export var touch_enabled: bool = true
## How far past the net it comes down, by grade (a Late one is not placed at all).
@export var touch_perfect: float = 45.0
@export var touch_good: float = 75.0
@export var touch_early: float = 130.0
## Upward speed it starts with from above and from below the chest, and how little it clears the tape by.
@export var touch_over_rise: float = 300.0
@export var touch_under_rise: float = 560.0
@export var touch_clearance: float = 6.0

@export_group("Assist")
## Every contact but a Late one clears the tape by at least this much. A Good or Perfect one also lands at least
## `depth_margin` inside the far line; an Early one (on the tip) flies its full length and may go out, unless
## `early_depth_assist` is on.
@export var net_clearance: float = 10.0
@export var depth_margin: float = 16.0
@export var early_depth_assist: bool = false
## Upward speed of the high and the short serve, how far inside the far line the high one lands and how far past the
## net the short one does.
@export var serve_high_speed: float = 900.0
@export var serve_short_speed: float = 560.0
@export var serve_deep: float = 60.0
@export var serve_short: float = 80.0
