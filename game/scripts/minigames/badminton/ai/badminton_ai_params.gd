class_name BadmintonAIParams
extends Resource
## One level of the badminton computer player (PD-074): data/minigames/badminton/ai_<level>.tres. The player is the
## same at every level; only these numbers change. Times are ticks of the 60 Hz match.

@export var level_id: StringName = &"normal"
@export var display_name: String = "Vừa"
## The (made-up) rival's name on the scoreboard.
@export var rival_name: String = "Lan"
## Ticks after the rival's stroke before it reads the new flight.
@export var reaction_ticks: int = 12
## How often it reads the flight again while the shuttle comes.
@export var think_ticks: int = 8
## Share of full running speed (never above 1: the same legs as a person's).
@export_range(0.1, 1.0) var speed: float = 0.92
## How far off it reads where the shuttle comes (standard deviation, px), once per stroke it receives.
@export var read_error: float = 10.0
## Its swing may be this many ticks early or late.
@export var timing_jitter: int = 2
## Chance per stroke it receives of a bad read: four times the error and a swing out of time.
@export_range(0.0, 1.0) var mistake_chance: float = 0.1
## Added to that chance when the run to the spot takes all the time it has (it grows with the square of the share).
@export_range(0.0, 1.0) var pressure_errors: float = 0.4
## Chance it reads a smash in time; otherwise that is a bad read too, and a late start.
@export_range(0.0, 1.0) var smash_read: float = 0.6
## Chance it jumps to smash a shuttle it can meet high and in front.
@export_range(0.0, 1.0) var smash_rate: float = 0.4
## Of its overhead strokes, the share played from behind the head (a clear) rather than above it (a drive).
@export_range(0.0, 1.0) var clear_share: float = 0.6
## Chance it plays a touch (a drop, or a net shot near the net): doubled while the rival stands deep, halved otherwise.
@export_range(0.0, 1.0) var drop_rate: float = 0.2
## Chance it lets a shuttle drop to lift it although it could have met it overhead.
@export_range(0.0, 1.0) var lift_rate: float = 0.15
## Chance it slides for a shuttle it cannot run to (when it has the breath for it).
@export_range(0.0, 1.0) var slide_rate: float = 0.6
## Breath it keeps back when it thinks of a smash: it smashes only with this much left afterwards.
@export var stamina_reserve: float = 20.0
## It leaves a shuttle it reads as landing this far past its line (a large number: it plays everything).
@export var leave_margin: float = 20.0
## Ticks it stands still after its stroke.
@export var recover_ticks: int = 10
## It serves after a wait between these, and this often short.
@export var serve_wait_min: int = 35
@export var serve_wait_max: int = 70
@export_range(0.0, 1.0) var short_serve_rate: float = 0.2
