class_name MatchStats
extends RefCounted
## What each team did in a versus match, counted from MatchSim.event: the statistics of the result. The screen counts
## the events it shows; online the server counts them too, and its numbers are the ones both players see (a player who
## dropped out for a while missed some).

## [red, green]: {shots, makes, threes, dunks, steals, blocks, supers}.
var teams: Array[Dictionary] = [_none(), _none()]


## Counts one event of `sim`.
func count(sim: MatchSim, kind: StringName, a: int, b: int) -> void:
	match kind:
		&"score":
			_add(a, "makes")
			if b == 3:
				_add(a, "threes")
		&"shot", &"brick":
			_add(sim.team_of(a), "shots")
		&"dunk":
			_add(sim.team_of(a), "shots")
			_add(sim.team_of(a), "dunks")
		&"super":
			_add(sim.team_of(a), "supers")
		&"steal", &"air_steal", &"charge":
			_add(sim.team_of(a), "steals")
		&"block", &"dunk_block":
			_add(sim.team_of(a), "blocks")


func _add(team: int, key: String) -> void:
	teams[team][key] = int(teams[team][key]) + 1


static func _none() -> Dictionary:
	return {"shots": 0, "makes": 0, "threes": 0, "dunks": 0, "steals": 0, "blocks": 0, "supers": 0}
