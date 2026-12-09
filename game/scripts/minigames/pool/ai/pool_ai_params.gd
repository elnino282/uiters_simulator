class_name PoolAIParams
extends Resource
## One level of the pool computer player (PD-102): data/minigames/pool/ai_<level>.tres. The player is the same at
## every level; only these numbers change.

@export var level_id: StringName = &"normal"
@export var display_name: String = "Vừa"
## The (made-up) rival's name on the scoreboard.
@export var rival_name: String = "Khoa"

@export_group("Hand")
## How far off its line the cue goes (standard deviation, degrees).
@export var aim_error: float = 0.45
## How far off its power (standard deviation, as a share of the power).
@export var power_error: float = 0.06
## Chance of a poor stroke: three times both errors.
@export_range(0.0, 1.0) var mistake_chance: float = 0.1
@export_range(0.0, 1.0) var break_power: float = 0.95

@export_group("Head")
## How many of the shots it sees it tries on a copy of the table before choosing (0: it goes by the angles alone).
@export var trials: int = 4
## The powers it tries each of them at.
@export var powers := PackedFloat32Array([0.35, 0.6])
## It also tries its best shots with follow and with draw.
@export var use_spin: bool = false
## How much the next shot it would be left with counts (0: it only looks at this one).
@export_range(0.0, 1.0) var position_weight: float = 0.3
## How much a hard table for the rival counts when it has no pot.
@export_range(0.0, 1.0) var safety_weight: float = 0.3
## It does not go for a cut thinner than this (degrees).
@export var max_cut: float = 65.0
## It shoots after a wait between these (ticks), however fast it has chosen.
@export var think_ticks_min: int = 50
@export var think_ticks_max: int = 110

@export_group("The player's help")
## The share of the aiming guide's two short lines the player sees against this level (PoolAimGuide.reach).
@export_range(0.0, 1.0) var guide: float = 1.0
