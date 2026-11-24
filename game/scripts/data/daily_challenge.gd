class_name DailyChallenge
extends Resource
## One daily challenge (PD-069): something to do in one minigame today. It is judged from the rounds the server saved
## for the player that day (AccountStore.rounds_between), so it keeps no state of its own. Read-only data.

## Stable ID, `daily_*`.
@export var challenge_id: StringName
## What the player reads on the card.
@export var text: String = ""
## The ScoreGame ID its rounds are saved under.
@export var game: String = ""
## What a round is worth: &"rounds" (each saved round counts 1), &"score", &"accuracy" (percent), or a key of the
## round's details (a Ném bóng round keeps `makes` and `best_streak`).
@export var metric: StringName = &"rounds"
## How much of it finishes the challenge.
@export var target: int = 1
## On: the day's rounds add up. Off: the best single round counts. `rounds` always adds up.
@export var total: bool = false
