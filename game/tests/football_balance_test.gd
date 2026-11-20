extends SceneTree
## godot --headless --path game --fixed-fps 60 --script res://tests/football_balance_test.gd
## Head football round 7 (PD-066): shooting is the main way to score. Computer-against-computer matches with fixed
## seeds: most goals come from kicks (drive, chip, volley, overhead, Super, driven down), headers are a minority, the
## players kick nearly as often as they head the ball, a match still has goals in it, and Khó still beats Dễ.
## (Before round 7, Vừa against Vừa: 28% of goals from kicks, 47% headers, 0.46 kicks per header.)

const KICK_STYLES: Array[StringName] = [&"drive", &"chip", &"volley", &"bicycle", &"super", &"down"]
const SEEDS := 6

var checks := 0
var failures := 0


func _init() -> void:
	_low_drive()
	_kick_beats_header()
	var even := _series(&"normal", &"normal")
	_report("Vừa v Vừa", even)
	var ladder := _series(&"hard", &"easy")
	_report("Khó v Dễ", ladder)
	check(ladder.score[0] > ladder.score[1] * 2, "Khó still beats Dễ clearly (%s)" % [ladder.score])
	print("FOOTBALL_BALANCE_TEST: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + label)


## A ball on the grass clear of the toe is driven low (ground_drive_angle), not lofted as before (35° and more).
func _low_drive() -> void:
	var sim := FootballMatch.new(FootballMatch.VariantMode.WOW)
	sim.phase = FootballMatch.Phase.LIVE
	var me := sim.players[0]
	me.feet = Vector2(300, FootballMatch.FLOOR)
	sim.players[1].feet.x = 600
	sim.ball = me.feet + Vector2(50, -FootballMatch.BALL)
	sim.velocity = Vector2.ZERO
	var kinds: Array[StringName] = []
	sim.contact.connect(func(kind: StringName, _seat: int) -> void: kinds.append(kind))
	sim.step(FootballPlayer.Action.KICK, 0)
	for t in 12:
		if kinds.has(&"kick"):
			break
		sim.ball = me.feet + Vector2(50, -FootballMatch.BALL)
		sim.velocity = Vector2.ZERO
		sim.step(0, 0)
	var rise := rad_to_deg(atan2(-sim.velocity.y, sim.velocity.x))
	check(kinds.has(&"kick") and rise > 8.0 and rise < 22.0 and sim.last_kick_style == &"drive",
			"A grass ball clear of the toe is driven low (%.0f°, %s)" % [rise, sim.last_kick_style])


## A kick pressed as a dropping ball reaches the head (its wind-up, before the boot could strike) meets it with the boot.
func _kick_beats_header() -> void:
	var sim := FootballMatch.new(FootballMatch.VariantMode.WOW)
	sim.phase = FootballMatch.Phase.LIVE
	var me := sim.players[0]
	me.feet = Vector2(300, FootballMatch.FLOOR)
	sim.players[1].feet.x = 600
	sim.ball = me.head() + Vector2(24, 2)
	sim.velocity = Vector2(0, 90)
	var kinds: Array[StringName] = []
	sim.contact.connect(func(kind: StringName, _seat: int) -> void: kinds.append(kind))
	sim.step(FootballPlayer.Action.KICK, 0)
	for t in 20:
		if not kinds.is_empty():
			break
		sim.step(0, 0)
	check(not kinds.is_empty() and kinds[0] == &"kick", "A kick pressed just before the header wins (%s)" % [kinds])


## SEEDS matches of `left` against `right`: goals by how they were scored, kicks and headers, and the score.
func _series(left: StringName, right: StringName) -> Dictionary:
	var tally := {"goals": 0, "kick_goals": 0, "head_goals": 0, "kicks": 0, "heads": 0, "score": [0, 0], "fewest": 99,
			"most": 0}
	for rng_seed in range(1, SEEDS + 1):
		var sim := FootballMatch.new(FootballMatch.VariantMode.WOW, FootballMatch.Scenario.MATCH, false, true,
				FootballMatch.PARAMS, true)
		var ais: Array[FootballAI] = [
			FootballAI.new(load("res://data/minigames/head_football/ai_%s.tres" % left) as FootballAIParams, 0, rng_seed * 100),
			FootballAI.new(load("res://data/minigames/head_football/ai_%s.tres" % right) as FootballAIParams, 1,
					rng_seed * 100 + 1),
		]
		sim.contact.connect(func(kind: StringName, _seat: int) -> void:
			if kind == &"kick":
				tally.kicks += 1
			elif kind == &"head":
				tally.heads += 1
			elif kind == &"goal":
				tally.goals += 1
				if not sim.own_goal and sim.goal_style in KICK_STYLES:
					tally.kick_goals += 1
				elif not sim.own_goal and sim.goal_style == &"head":
					tally.head_goals += 1)
		while sim.phase != FootballMatch.Phase.FINISHED:
			sim.step(ais[0].decide(sim), ais[1].decide(sim))
		tally.score[0] += sim.score[0]
		tally.score[1] += sim.score[1]
		tally.fewest = mini(tally.fewest, sim.score[0] + sim.score[1])
		tally.most = maxi(tally.most, sim.score[0] + sim.score[1])
	return tally


func _report(label: String, tally: Dictionary) -> void:
	var goals := maxi(tally.goals, 1)
	var kick_share := float(tally.kick_goals) / goals
	var head_share := float(tally.head_goals) / goals
	print("%s: %d goals, %d%% from kicks, %d%% headers, %d kicks / %d headers, %d..%d goals a match" % [label,
			tally.goals, roundi(kick_share * 100), roundi(head_share * 100), tally.kicks, tally.heads, tally.fewest, tally.most])
	check(kick_share >= 0.4, "%s: at least 40%% of goals come from kicks (%d%%)" % [label, roundi(kick_share * 100)])
	check(head_share <= 0.35, "%s: headers score at most 35%% of goals (%d%%)" % [label, roundi(head_share * 100)])
	check(kick_share > head_share * 1.5, "%s: kicks score well over headers" % label)
	check(tally.kicks >= tally.heads * 0.6, "%s: kicks at least 0.6 per header (%d / %d)" % [label, tally.kicks, tally.heads])
	check(tally.fewest >= 2 and tally.most <= 18, "%s: every match has goals, none is a goal-fest (%d..%d)" % [label,
			tally.fewest, tally.most])
