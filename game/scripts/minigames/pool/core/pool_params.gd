class_name PoolParams
extends Resource
## Tuning of the pool match (PD-102): data/minigames/pool/match.tres. Pixel units and seconds; counters are ticks of
## the 60 Hz match. The physics numbers start from pooltool's generic pool table (Apache-2.0), scaled to a 6 px ball
## (210 px to the metre) and then set by feel; the equations are in PoolSim.

@export_group("Cloth")
## Gravity in px/s² (9.8 m/s² at 210 px to the metre). The frictions below are shares of it.
@export var gravity: float = 2058.0
## A sliding ball (its spin does not match its travel) loses this share of gravity in speed.
@export var slide_friction: float = 0.2
## A rolling ball.
@export var roll_friction: float = 0.022
## Side spin fades at this share of gravity (as the speed of the ball's edge).
@export var spin_friction: float = 0.06

@export_group("Collisions")
@export_range(0.0, 1.0) var ball_restitution: float = 0.95
@export_range(0.0, 1.0) var cushion_restitution: float = 0.8
## Grip of a cushion on a ball that slides along it: turns side spin into a change of angle.
@export var cushion_friction: float = 0.2
## Share of its roll towards a cushion a ball keeps, turned around, as it leaves.
@export_range(0.0, 1.0) var cushion_roll_keep: float = 0.5

@export_group("Shot")
## Speed of the cue ball at no power and at full power.
@export var min_speed: float = 60.0
@export var max_speed: float = 1400.0
## The furthest the cue tip may be from the ball's centre, as a share of the radius.
@export_range(0.0, 0.7) var max_offset: float = 0.45

@export_group("Steps")
## No ball moves further than this share of its radius in one sub-step.
@export_range(0.1, 1.0) var step_fraction: float = 0.4
@export var max_substeps: int = 16
## A shot is stopped by force after this many ticks.
@export var shot_tick_cap: int = 1500

@export_group("Rules")
## Ticks a player has for a shot when the clock runs (online). 0: no clock.
@export var shot_clock_ticks: int = 1800
## This many shot clocks run out in a row and the player forfeits.
@export var timeouts_to_forfeit: int = 3
## Ticks the table rests between the last ball stopping and the next turn.
@export var settle_ticks: int = 30
## Ticks a dropped player's seat is held (online). Under NetServer.empty_room_grace.
@export var hold_ticks: int = 2700
## Ticks a seat may be held in one match, all its absences together: dropping out again and again does not stop the
## shot clock for ever.
@export var hold_total_ticks: int = 5400


func slide_decel() -> float:
	return gravity * slide_friction


func roll_decel() -> float:
	return gravity * roll_friction


func spin_decel() -> float:
	return gravity * spin_friction


## The cue ball's speed for a power of 0…1.
func speed_for(power: float) -> float:
	return lerpf(min_speed, max_speed, clampf(power, 0.0, 1.0))
