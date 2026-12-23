class_name EloRules
extends RefCounted
## Elo for versus matches (G9, PD-055): K = 32 (less for repeated opponents, repeat_k) and a start of 1200 (MatchParams), a team's strength is the mean of
## its members, and a player who left the match loses whatever the result. Static, no state. Matches with a
## computer player on any seat are not rated at all; that is decided before this is asked.

## The game's ID in the ratings table and on the wire.
const GAME_ID := "basketball_versus"
## SEC-L5: rated matches a player played against any of the same opponents within this many seconds before a match
## halve its K each (repeat_k), so a main and a second account playing each other over and over gain little.
const REPEAT_SECONDS := 86400


## The share of the points `own` is expected to take from `opponent` (0 to 1).
static func expected(own: float, opponent: float) -> float:
	return 1.0 / (1.0 + pow(10.0, (opponent - own) / 400.0))


## The rating change of a side rated `own` against `opponent` that scored `result` (1 win, 0.5 draw, 0 loss).
static func delta(own: float, opponent: float, result: float, k: int) -> int:
	return roundi(k * (result - expected(own, opponent)))


static func mean(ratings: Array[int]) -> float:
	var sum := 0.0
	for value in ratings:
		sum += value
	return sum / ratings.size() if not ratings.is_empty() else 0.0


## The rating change of every player: `team_a` and `team_b` hold the members' ratings, `winner` is 0 (team_a), 1 or -1 (draw),
## `left_a` / `left_b` say which members left. Returns [changes of team_a, changes of team_b]. Teammates get the
## same change (the team's mean against the other team's mean); a member who left gets the loser's change.
static func team_deltas(team_a: Array[int], team_b: Array[int], winner: int, left_a: Array[bool], left_b: Array[bool], k: int) -> Array:
	var mean_a := mean(team_a)
	var mean_b := mean(team_b)
	var points_a := 0.5 if winner == -1 else float(winner == 0)
	var out_a: Array[int] = []
	var out_b: Array[int] = []
	for index in team_a.size():
		out_a.append(delta(mean_a, mean_b, 0.0 if left_a[index] else points_a, k))
	for index in team_b.size():
		out_b.append(delta(mean_b, mean_a, 0.0 if left_b[index] else 1.0 - points_a, k))
	return [out_a, out_b]


## The K of a player who played `earlier` rated matches against any of this match's opponents in the last
## REPEAT_SECONDS: K for the first, then half each time (32, 16, 8, 4, 2, 1, then 0).
static func repeat_k(k: int, earlier: int) -> int:
	return k >> mini(maxi(earlier, 0), 30)
