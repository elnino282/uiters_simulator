class_name DialogueCondition
extends Resource
## When an authored line is true of the player (PX-32): every field that is set must hold, and the line stays out of the
## conversation otherwise. What is not known (offline, not loaded yet) never holds: DialogueFacts leaves it empty.

## The latest match: ANY asks nothing; WON_CLOSE is a win by one play against the computer (NpcMemory.CLOSE_MARGIN).
enum LastMatch { ANY, WON, WON_CLOSE, LOST }

## Only while this device remembers no talk with the NPC.
@export var first_talk: bool = false
## At least this many days since the last talk with the NPC; 0 asks nothing.
@export var min_days_away: int = 0
## Periods of the day (names of WallClock.PERIODS). Empty = any.
@export var periods: Array[String] = []
## Year badges (DrlRules.badge_of): 1 to 4, 5 once graduated. Empty = any.
@export var badges: Array[int] = []
## The seasonal event that must be running (SeasonalEvent.event_id). Empty = any day.
@export var event_id: StringName = &""
@export var last_match: LastMatch = LastMatch.ANY


func fits(facts: DialogueFacts) -> bool:
	if first_talk and facts.days_away >= 0:
		return false
	if min_days_away > 0 and facts.days_away < min_days_away:
		return false
	if not periods.is_empty() and not periods.has(facts.period):
		return false
	if not badges.is_empty() and not badges.has(facts.badge):
		return false
	if not event_id.is_empty() and event_id != facts.event_id:
		return false
	match last_match:
		LastMatch.WON:
			return facts.match_result == DialogueFacts.WON
		LastMatch.WON_CLOSE:
			return facts.match_result == DialogueFacts.WON and facts.match_close
		LastMatch.LOST:
			return facts.match_result == DialogueFacts.LOST
	return true
