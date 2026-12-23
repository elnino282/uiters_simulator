class_name FootballStats
extends RefCounted
## The same match statistics in the local game and on the authoritative server.

## own_goals: balls this side put into its own goal (the other side's goal, though nobody there shot on target).
const STAT_KEYS: PackedStringArray = ["shots", "on_target", "headers", "volleys", "supers", "saves", "traps", "own_goals"]

var stats: Array[Dictionary] = [_new_stats(), _new_stats()]
var _moves: Array[StringName] = [&"", &""]
## Per seat: its last kick was not counted as on target (a goal from it corrects that).
var kick_missed: Array[bool] = [false, false]


## Counts chest and thigh traps (a move the match shows rather than reports).
func watch_moves(sim: FootballMatch) -> void:
	for seat in 2:
		var move := sim.players[seat].move
		if move != _moves[seat] and String(move).begins_with("trap"):
			stats[seat].traps += 1
		_moves[seat] = move


func contact(sim: FootballMatch, kind: StringName, seat: int) -> void:
	match kind:
		&"kick":
			if seat < 0:
				return
			stats[seat].shots += 1
			if sim.last_kick_style in [&"volley", &"bicycle"]:
				stats[seat].volleys += 1
			if sim.last_kick_style == &"super":
				stats[seat].supers += 1
			kick_missed[seat] = not (sim.goal_ahead(120) >= 0 and sim._ahead_defender == 1 - seat)
			if not kick_missed[seat]:
				stats[seat].on_target += 1
		&"save":
			if seat >= 0:
				stats[seat].saves += 1
		&"goal":
			# A kick that scores was on target, whatever the look-ahead said when it left the foot (a bounce off the
			# ground or the bar, a goal later than the look-ahead reaches). `goal_style` is the scorer's own touch, also
			# when the defender only deflected the shot.
			if sim.goal_style == sim.last_kick_style and kick_missed[seat]:
				kick_missed[seat] = false
				stats[seat].on_target += 1
			if sim.own_goal:
				stats[1 - seat].own_goals += 1


func touched(kind: StringName, seat: int) -> void:
	if kind == &"head" and seat >= 0:
		stats[seat].headers += 1


static func _new_stats() -> Dictionary:
	var counts := {}
	for key in STAT_KEYS:
		counts[key] = 0
	return counts
