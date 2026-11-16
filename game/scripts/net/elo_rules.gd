class_name EloRules
extends RefCounted
## Elo for versus matches (G9, PD-055): K = 32 and a start of 1200 (MatchParams), a team's strength is the mean of
## its members, and a player who left the match loses whatever the result. Static, no state. Matches with a
## computer player on any seat are not rated at all; that is decided before this is asked.

## The game's ID in the ratings table and on the wire.
const GAME_ID := "basketball_versus"


## The share of the points `own` is expected to take from `opponent` (0 to 1).
static func expected(own: float, opponent: float) -> float:
	return 1.0 / (1.0 + pow(10.0, (opponent - own) / 400.0))


## The rating change of a side rated `own` against `opponent` that scored `result` (1 win, 0 loss).
static func delta(own: float, opponent: float, result: float, k: int) -> int:
	return roundi(k * (result - expected(own, opponent)))


static func mean(ratings: Array[int]) -> float:
	var sum := 0.0
	for value in ratings:
		sum += value
	return sum / ratings.size() if not ratings.is_empty() else 0.0


## The rating change of every player: `team_a` and `team_b` hold the members' ratings, `winner` is 0 (team_a) or 1,
## `left_a` / `left_b` say which members left. Returns [changes of team_a, changes of team_b]. Teammates get the
## same change (the team's mean against the other team's mean); a member who left gets the loser's change.
static func team_deltas(team_a: Array[int], team_b: Array[int], winner: int, left_a: Array[bool], left_b: Array[bool], k: int) -> Array:
	var mean_a := mean(team_a)
	var mean_b := mean(team_b)
	var out_a: Array[int] = []
	var out_b: Array[int] = []
	for index in team_a.size():
		out_a.append(delta(mean_a, mean_b, 1.0 if winner == 0 and not left_a[index] else 0.0, k))
	for index in team_b.size():
		out_b.append(delta(mean_b, mean_a, 1.0 if winner == 1 and not left_b[index] else 0.0, k))
	return [out_a, out_b]
