class_name FootballAIParams
extends Resource
## One difficulty of the head-football computer player (PD-066): data/minigames/head_football/ai_<level>.tres.
## The AI is the same at every level; only these numbers change. Times are ticks of the 60 Hz match.

enum Prediction { NONE, LANDING, INTERCEPT }

@export var level_id: StringName = &"normal"
@export var display_name: String = "Vừa"
## How old the ball and the rival it sees are.
@export var reaction_ticks: int = 12
## How often it reconsiders where to stand.
@export var think_ticks: int = 8
## Share of full running speed.
@export_range(0.1, 1.0) var speed: float = 0.92
## NONE chases where the ball is, LANDING where it will come down, INTERCEPT where it can first be reached.
@export var prediction: Prediction = Prediction.LANDING
## Chance it takes a kick that would go toward the rival's goal.
@export_range(0.0, 1.0) var kick_accuracy: float = 0.9
## Chance per second of a careless kick at a ball that is not in reach yet.
@export_range(0.0, 1.0) var mistake_chance: float = 0.02
## Chance it jumps for a ball coming over at head height, before header_aggression.
@export_range(0.0, 1.0) var jump_chance: float = 0.88
@export_range(0.0, 1.0) var header_aggression: float = 0.85
## Chance per thought it falls back to guard its goal when the ball heads that way.
@export_range(0.0, 1.0) var defense_priority: float = 0.85
## Chance per thought it holds a covering position goal-side of a ball the rival gets to first, instead of running in.
@export_range(0.0, 1.0) var cover_chance: float = 0.85
## Ticks it stands still after each kick.
@export var recover_ticks: int = 15
## Chance it spends its one Super on a ball set up at its feet (when Super is on).
@export_range(0.0, 1.0) var super_rate: float = 0.4
## Chance per thought it tries an overhead (bicycle) kick when it is up in the air under a ball above its head.
@export_range(0.0, 1.0) var bicycle_rate: float = 0.03
## Share of its thoughts in which it stands back to volley a dropping ball instead of heading it.
@export_range(0.0, 1.0) var volley_preference: float = 0.0
