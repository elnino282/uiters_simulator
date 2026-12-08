class_name AIParams
extends Resource
## One difficulty of the versus AI (G8, BASKETBALL.md §4.4; side view G8R): data/minigames/basketball/ai_<level>.tres.
## The AI is the same at every level; only these numbers change. Times are ticks of the 60 Hz simulation, distances
## pixels along x.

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
@export var shoot_range: float = 260.0
## A defender between it and the rim farther than this leaves it open.
@export var open_distance: float = 50.0
## Chance per thought to shoot although a defender is close.
@export_range(0.0, 1.0) var contested_rate: float = 0.25
## G8T-2: it lets a jump shot go at the meter's sweet tick plus release_bias ticks (later is worse), spread by
## timing_spread (standard deviation, ticks).
@export var timing_spread: float = 3.0
@export var release_bias: float = 2.0
## It jumps for a dunk from this far outside the dunk zone, so it flies into it.
@export var dunk_takeoff: float = 40.0
## Chances per thought, when they fit: dunk with the lane clear, dash or fake past a close defender, jump over it,
## take a super shot with a full bar.
@export_range(0.0, 1.0) var dunk_rate: float = 0.5
@export_range(0.0, 1.0) var dash_rate: float = 0.3
@export_range(0.0, 1.0) var fake_rate: float = 0.15
@export_range(0.0, 1.0) var jump_rate: float = 0.1
@export_range(0.0, 1.0) var super_rate: float = 0.5

@export_group("Defence")
## How far in front of the holder, towards its own rim, it stands.
@export var guard_distance: float = 34.0
## Chance per thought to step in and lunge at the holder, and to jump at a shooter in reach.
@export_range(0.0, 1.0) var steal_rate: float = 0.25
@export_range(0.0, 1.0) var block_rate: float = 0.5
## G8T: ticks between two lunges (the player has no such wait), how near a shooter it jumps at, the chance to bite
## on a pump fake (at most three a possession), to plant the stance against a dash, and to jump away from a lunge.
@export var steal_wait_ticks: int = 120
@export var contest_range: float = 70.0
@export_range(0.0, 1.0) var fake_bite_rate: float = 0.5
@export_range(0.0, 1.0) var stance_rate: float = 0.3
@export_range(0.0, 1.0) var evade_rate: float = 0.3
## G8T-3: it dashes on attack only with this many dashes' worth of stamina (2: it keeps one to get back).
@export var dash_reserve: float = 1.0
## G8T-4: the chance it swipes (J) at an opponent's ball in reach while both are in the air.
@export_range(0.0, 1.0) var air_steal_rate: float = 0.5
## The chance, for each run or jump at its rim that it sees, to read a dunk: it goes to the rim and jumps when it sees
## the holder jump.
@export_range(0.0, 1.0) var dunk_read_rate: float = 0.0
