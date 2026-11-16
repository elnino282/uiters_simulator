class_name AIParams
extends Resource
## One difficulty of the versus AI (G8, BASKETBALL.md §4.4): data/minigames/basketball/ai_<level>.tres. The AI is the
## same at every level; only these numbers change. Times are ticks of the 60 Hz simulation.

@export var level_id: StringName = &"normal"
@export var display_name: String = "Vừa"
## How old the positions the AI sees are (400 / 250 / 150 ms).
@export var reaction_ticks: int = 15
## How often it reconsiders what to do.
@export var think_ticks: int = 8
## Share of full speed it moves at.
@export_range(0.1, 1.0) var speed: float = 0.95

@export_group("Attack")
## It shoots from inside this distance to the rim.
@export var shoot_range: float = 150.0
## A defender farther than this leaves the shooter open.
@export var open_distance: float = 34.0
## Chance per thought to shoot although a defender is close.
@export_range(0.0, 1.0) var contested_rate: float = 0.25
## Spread (standard deviation, ticks) of its release around the sweet tick.
@export var timing_spread: float = 3.0
@export_range(0.0, 1.0) var dunk_rate: float = 0.5
@export_range(0.0, 1.0) var dash_rate: float = 0.3
@export_range(0.0, 1.0) var fake_rate: float = 0.15
@export_range(0.0, 1.0) var pass_rate: float = 0.3

@export_group("Defence")
## How far in front of its mark, towards its own hoop, it stands.
@export var guard_distance: float = 26.0
## Chance per thought to lunge at a holder in reach, and to jump at a shooter in reach.
@export_range(0.0, 1.0) var steal_rate: float = 0.25
@export_range(0.0, 1.0) var block_rate: float = 0.5
