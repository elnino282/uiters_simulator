class_name SeasonalEvent
extends Resource
## One seasonal event (G12e, PD-077; PROGRESSION.md §2.7), as data: no code per event. Read-only at runtime.
## The server decides which event runs (SeasonRules.active) and sends its ID with the daily challenges.

## Stable ID, e.g. &"xmas_2026"; also the `--event-now=<id>` value that runs it out of season (dev builds only).
@export var event_id: StringName
@export var display_name: String = ""
## First and last day, "YYYY-MM-DD" in Vietnam time, both included.
@export var first_day: String = ""
@export var last_day: String = ""
## Comes back every year on the same dates, from the year of `first_day` on (PX-25): its limited item then says
## "Quay lại mỗi tháng 12".
@export var yearly: bool = false
## Replaces the third daily challenge while the event runs.
@export var challenge: DailyChallenge
## Given (for good) when the event challenge is done.
@export var limited_item: StringName
## The ĐRL of rounds of `multiplier_games` is multiplied by this during the event (before the day cap).
@export var drl_multiplier: float = 1.0
@export var multiplier_games: Array[String] = []
