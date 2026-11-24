class_name DailyChallengeList
extends Resource
## The pool the day's challenges are drawn from (PD-070, DailyRules.pick). Read-only data.

@export var challenges: Array[DailyChallenge] = []
