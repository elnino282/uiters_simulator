class_name DailyChallengeList
extends Resource
## The pool the day's challenges are drawn from (PD-069, DailyRules.pick). Read-only data.

@export var challenges: Array[DailyChallenge] = []
