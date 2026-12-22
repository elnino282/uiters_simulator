class_name BadmintonParams
extends Resource
## Tuning of the badminton match (PD-074). Pixel units and seconds; counters are ticks of the 60 Hz match.
## The court is 13.40 m in 512 px (38.2 px/m) and gravity is 2.6 times the real one at that scale, so everything runs
## about 1.6 times as fast as on a real court: a shuttle leaving at 3400 px/s stands for one at about 200 km/h
## (KMH_PER_PX). The idea of the swing's arc comes from the open clone b-z/StickFigureBadminton; the mechanics are
## written anew, no code or asset of it is used.

## A real shuttle's speed for a speed on this court (km/h for each px/s): 3.6 / (38.2 px/m * sqrt(986 / (9.81 * 38.2))).
const KMH_PER_PX := 0.0581

@export_group("Rules")
@export var points_to_win: int = 11
@export var win_by: int = 2
## The first to this many points wins whatever the lead.
@export var points_cap: int = 15
## Ticks of the 3-2-1 before the first serve (0: none).
@export var countdown_ticks: int = 90
## Ticks between a point and the next serve.
@export var point_pause_ticks: int = 70
## A server who waits this long serves high by itself.
@export var serve_timeout_ticks: int = 180

@export_group("Shuttle")
@export var shuttle_gravity: float = 986.0
## The speed at which the air holds a falling shuttle (px/s): the drag is g * (v / terminal)², against the way it
## flies. A real shuttle falls at 6.8 m/s, 420 px/s here.
@export var shuttle_terminal: float = 400.0
## The mesh takes the shuttle: the share of its sideways speed it keeps, reversed, and of its up or down speed.
@export_range(0.0, 1.0) var net_rebound: float = 0.06
@export_range(0.0, 1.0) var net_fall: float = 0.3
## Share of its speed a shuttle keeps when it clips the tape and rolls over.
@export_range(0.0, 1.0) var tape_keep: float = 0.45
## How far above the net's top a shuttle still clips the tape.
@export var tape_height: float = 3.0

@export_group("Player")
@export var run_speed: float = 220.0
## Change of running speed per tick, and the same when stopping or turning round.
@export var run_accel: float = 40.0
@export var run_brake: float = 60.0
@export var jump_speed: float = 420.0
@export var player_gravity: float = 1465.0
@export var jump_buffer_ticks: int = 6

@export_group("Stamina")
## Breath: a swing, a swing through the air, a smash in the air and a slide spend it; it comes back by itself after
## `stamina_delay_ticks` without spending. Timed play never runs out; pressing the swing key blindly does.
@export var stamina_max: float = 100.0
## A swing needs this much left, or the racket stays down.
@export var swing_cost: float = 6.0
## More for a swing that meets nothing, and the ticks its recovery grows by.
@export var whiff_cost: float = 8.0
@export var whiff_recover_ticks: int = 12
## More for a smash struck in the air.
@export var smash_cost: float = 14.0
@export var slide_cost: float = 35.0
@export var stamina_per_second: float = 18.0
@export var stamina_delay_ticks: int = 24
## Below this a player is tired: no slide, no jump-smash power, every stroke at `tired_power` and a swing that
## recovers `tired_recover_ticks` longer.
@export var tired_below: float = 20.0
@export_range(0.0, 1.0) var tired_power: float = 0.75
@export var tired_recover_ticks: int = 4

@export_group("Slide")
## The dash key throws the player along the floor the way it holds (toward the net when it holds neither): it
## travels for `slide_ticks`, then gets up for `slide_recover_ticks` at `slide_run_share` of the running speed.
## While it travels, a shuttle below the chest within `slide_reach` ahead is saved (lifted at `save_power`).
@export var slide_speed: float = 420.0
@export var slide_ticks: int = 14
@export var slide_recover_ticks: int = 22
@export_range(0.0, 1.0) var slide_run_share: float = 0.3
@export var slide_reach: float = 90.0

@export_group("Swing")
## One press: wind-up, then the racket can meet the shuttle, then recovery. A held key does not swing again.
@export var windup_ticks: int = 2
@export var active_ticks: int = 6
@export var recover_ticks: int = 9
@export var swing_buffer_ticks: int = 6
## The racket meets a shuttle between these distances from the chest, except in a wedge behind the back.
@export var reach_min: float = 18.0
@export var reach_max: float = 70.0
## Half-angle of that wedge, from the backward horizontal (degrees).
@export var back_wedge_deg: float = 41.0
## The same above the chest for a shuttle closer than `late_max`: one at face height that has just passed the head is
## still scrambled back (a Late contact), not swung through.
@export var back_wedge_near_deg: float = 20.0
## Contact on the strings' sweet band is Perfect, beyond it (the tip) Early, closer than `late_max` jammed (Late).
@export var sweet_min: float = 46.0
@export var sweet_max: float = 60.0
@export var late_max: float = 32.0

@export_group("Shots")
## Speed along the racket's arc at contact, and the speed toward the net and up that is added to it.
@export var hit_speed: float = 1500.0
@export var hit_forward: float = 750.0
@export var hit_up: float = 350.0
## The more a stroke goes up, the harder it is struck, up to this much: a clear takes the whole arm.
@export var clear_power: float = 1.4
## The lift of a shuttle below the chest, and the clear played by holding away from the net (toward the net, up).
@export var lift_speed: Vector2 = Vector2(1750, 2150)
@export var clear_speed: Vector2 = Vector2(2150, 2350)
@export var perfect_power: float = 1.15
@export var late_power: float = 0.7
@export var save_power: float = 0.8
## A downward shot struck in the air.
@export var jump_smash_power: float = 1.25
## A smash met below the chest is only blocked, unless the contact is Perfect: it goes up at `block_rise` and comes
## down `block_depth` past the net, short enough to be attacked again. It is not lifted back deep for free.
@export var block_depth: float = 100.0
@export var block_rise: float = 520.0

@export_group("Touch")
## Holding toward the net at contact, feet on the floor, plays a touch instead: a drop that dies just past the net.
## Holding away from it plays a high clear to the back (`clear_speed`) wherever above the chest the shuttle is met.
@export var touch_enabled: bool = true
## How far past the net it comes down, by grade (a Late one is not placed at all).
@export var touch_perfect: float = 45.0
@export var touch_good: float = 75.0
@export var touch_early: float = 130.0
## Upward speed it starts with from above and from below the chest, and how little it clears the tape by.
@export var touch_over_rise: float = 210.0
@export var touch_under_rise: float = 440.0
@export var touch_clearance: float = 6.0

@export_group("Assist")
## Every contact clears the tape by at least this much, but a Late one behind the head or below the chest, which
## goes up by itself. A Good or Perfect one also lands at least
## `depth_margin` inside the far line; an Early one (on the tip) flies its full length and may go out, unless
## `early_depth_assist` is on.
@export var net_clearance: float = 10.0
@export var depth_margin: float = 16.0
@export var early_depth_assist: bool = false
## Upward speed of the high and the short serve, how far inside the far line the high one lands and how far past the
## net the short one does.
@export var serve_high_speed: float = 1350.0
@export var serve_short_speed: float = 420.0
@export var serve_deep: float = 60.0
@export var serve_short: float = 86.0


## Whether `won` points to `lost` end the match.
func decides(won: int, lost: int) -> bool:
	return won >= points_cap or (won >= points_to_win and won - lost >= win_by)
