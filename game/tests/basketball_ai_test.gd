extends SceneTreeTest
## godot --headless --path game --script res://tests/basketball_ai_test.gd
## G8, side view G8R (PD-059): the computer player (BasketballAI) and its three levels. The levels are data
## (reaction 400 / 250 / 150 ms). An AI never stands idle: with the ball against a standing opponent it gets a shot
## off and scores; without it, it goes to the holder and takes the ball; it stands still only during an inbound. Whole
## 1v1 matches of AI against AI end with a winner when the clock runs out (overtime if tied), at every level, and
## repeat exactly with the same seeds. Khó beats Dễ, Vừa beats Dễ. G8T (PD-061): with the new controls the AI jumps and
## presses J in the air to shoot and to dunk, pump fakes with S, lunges with J and blocks with jumps.

const PARAMS: MatchParams = preload("res://data/minigames/basketball/match.tres")
const LEVELS: Array[StringName] = [&"easy", &"normal", &"hard"]
## A match is 60 s of play plus inbounds; this is room for several overtimes too.
const MATCH_TICKS := 15000


func run_tests() -> void:
	_test_levels()
	_test_never_idle()
	_test_matches()
	_test_levels_differ()
	_test_new_moves()
	_test_reads_dunks()


func _level(id: StringName) -> AIParams:
	return load("res://data/minigames/basketball/ai_%s.tres" % id)


func _test_levels() -> void:
	var names := {&"easy": "Dễ", &"normal": "Vừa", &"hard": "Khó"}
	var reaction := {&"easy": 24, &"normal": 15, &"hard": 9}
	var last: AIParams = null
	for id in LEVELS:
		var level := _level(id)
		check(level != null and level.level_id == id and level.display_name == names[id], "%s is a level named %s" % [id, names[id]])
		check_eq(level.reaction_ticks, reaction[id], "%s reacts after %d ms" % [id, reaction[id] * 1000 / 60])
		if last != null:
			check(level.think_ticks < last.think_ticks and level.timing_spread < last.timing_spread and level.speed >= last.speed
					and level.steal_rate > last.steal_rate and level.block_rate > last.block_rate, "%s is sharper than %s" % [id, last.level_id])
		last = level


## Plays `ticks` with a computer player on every seat in `players` (seat → BasketballAI) and nobody on the others.
func _play(sim: MatchSim, players: Dictionary, ticks: int) -> void:
	for tick in ticks:
		var row: Array[Intent] = []
		for seat in sim.athletes.size():
			row.append((players[seat] as BasketballAI).decide(sim) if players.has(seat) else null)
		sim.step(row)
		if sim.rules.is_over():
			return


func _test_never_idle() -> void:
	for id in LEVELS:
		# The AI (seat 0, team 0) has the ball; the opponent stands still between it and the rim.
		var sim := MatchSim.new(PARAMS, 1, 3)
		sim.rules.possession = 0
		sim._setup_inbound(-1)
		var ai := BasketballAI.new(_level(id), 0, 11)
		check_eq(ai.decide(sim).encode(), Intent.new().encode(), "%s: stands still during the inbound" % id)
		var start := sim.athletes[0].pos
		var events := record(sim.event)
		var moved := 0.0
		for tick in PARAMS.inbound_ticks + 240:
			_play(sim, {0: ai}, 1)
			moved = maxf(moved, absf(sim.athletes[0].pos.x - start.x))
		check(moved > 20.0 or events.any(func(entry: Array) -> bool: return entry[1] in [&"shot", &"fake", &"dunk"]), "%s: with the ball it does something at once" % id)
		_play(sim, {0: ai}, 2400)
		check(sim.rules.score[0] >= 2, "%s: and scores against a standing opponent (%d points in 40 s)" % [id, sim.rules.score[0]])
		check(events.any(func(entry: Array) -> bool: return entry[1] == &"shot" or entry[1] == &"dunk"), "%s: by shooting or dunking" % id)

		# The opponent (seat 0) has the ball and stands still; the AI (seat 1) comes and takes it.
		var chase := MatchSim.new(PARAMS, 1, 3)
		chase.rules.possession = 0
		chase._setup_inbound(-1)
		chase.athletes[1].pos = Vector2(560, 0)
		var thief := BasketballAI.new(_level(id), 1, 12)
		var away := absf(chase.athletes[1].pos.x - chase.athletes[0].pos.x)
		var taken := record(chase.event)
		_play(chase, {1: thief}, PARAMS.inbound_ticks + 150)
		check(chase.holder == 1 or absf(chase.athletes[1].pos.x - chase.athletes[0].pos.x) < away * 0.5, "%s: without the ball it goes to the holder" % id)
		_play(chase, {1: thief}, 1800)
		check(taken.any(func(entry: Array) -> bool: return entry[1] == &"steal" and entry[2] == 1), "%s: and takes the ball from a standing holder" % id)


## A whole match of computer players; returns the MatchSim and the event kinds counted.
func _match(level_a: StringName, level_b: StringName, rng_seed: int) -> Array:
	var sim := MatchSim.new(PARAMS, 1, rng_seed)
	var counts := {}
	sim.event.connect(func(_tick: int, kind: StringName, _a: int, _b: int) -> void: counts[kind] = counts.get(kind, 0) + 1)
	var players := {0: BasketballAI.new(_level(level_a), 0, rng_seed * 100), 1: BasketballAI.new(_level(level_b), 1, rng_seed * 100 + 1)}
	_play(sim, players, MATCH_TICKS)
	return [sim, counts]


func _test_matches() -> void:
	for id in LEVELS:
		var played := _match(id, id, 7)
		var sim: MatchSim = played[0]
		var counts: Dictionary = played[1]
		check(sim.rules.is_over() and sim.rules.winner >= 0 and sim.rules.score[sim.rules.winner] > sim.rules.score[1 - sim.rules.winner],
				"%s: a match of computer players ends with a winner (%s after %d s, %d overtimes)" % [id, sim.rules.score, sim.tick / 60, sim.rules.overtime])
		check(int(counts.get(&"shot", 0)) + int(counts.get(&"dunk", 0)) >= 6, "%s: they shoot (%s)" % [id, counts])
		check(sim.rules.score[0] > 0 and sim.rules.score[1] > 0, "%s: both sides score" % id)
		check(int(counts.get(&"steal", 0)) + int(counts.get(&"block", 0)) >= 1, "%s: they defend (steals and blocks)" % id)
		var again: MatchSim = _match(id, id, 7)[0]
		check(again.snapshot() == sim.snapshot(), "%s: the same seeds play the same match" % id)


func _test_levels_differ() -> void:
	var hard := 0
	var easy := 0
	for rng_seed in 4:
		var first: MatchSim = _match(&"hard", &"easy", rng_seed + 1)[0]
		var second: MatchSim = _match(&"easy", &"hard", rng_seed + 1)[0]
		hard += first.rules.score[0] + second.rules.score[1]
		easy += first.rules.score[1] + second.rules.score[0]
	check(hard > easy * 2, "Khó beats Dễ over eight matches (%d to %d)" % [hard, easy])
	var normal := 0
	var easy_points := 0
	for rng_seed in 4:
		var played: MatchSim = _match(&"normal", &"easy", rng_seed + 1)[0]
		normal += played.rules.score[0]
		easy_points += played.rules.score[1]
	check(normal > easy_points, "Vừa beats Dễ over four matches (%d to %d)" % [normal, easy_points])


func _test_new_moves() -> void:
	var counts := {}
	for rng_seed in 3:
		var played: Dictionary = _match(&"normal", &"hard", rng_seed + 11)[1]
		for kind: StringName in played:
			counts[kind] = int(counts.get(kind, 0)) + int(played[kind])
	for kind: StringName in [&"dunk", &"fake", &"steal", &"block", &"shot", &"air_steal", &"whiff"]:
		check(int(counts.get(kind, 0)) > 0, "Over three matches the AI uses %s (%s)" % [kind, counts])


## Seat `seat` runs at the rim from `jump` + 50 px out and jumps `jump` px from it; then it dunks, or (`fake`) comes
## down with the ball. A computer player waits under the rim. Returns how it ended, and whether the computer jumped.
func _dunk_run(id: StringName, seat: int, rng_seed: int, jump: float, fake: bool) -> Array:
	var sim := MatchSim.new(PARAMS, 1, rng_seed)
	var side := MatchRules.attack_side(seat)
	var rim_x := sim.attack_hoop(seat).x
	var places := PackedFloat32Array([0.0, 0.0])
	places[seat] = rim_x - side * (jump + 50.0)
	places[1 - seat] = rim_x - side * 20.0
	sim.stage_drill(places, seat, PackedFloat32Array([0.0, 0.0]))
	var ai := BasketballAI.new(_level(id), 1 - seat, rng_seed)
	var events := record(sim.event)
	var bitten := false
	for tick in 120:
		var me := sim.athletes[seat]
		var keys := Intent.make(Vector2(side, 0.0))
		if me.action == AthleteState.Action.FREE and absf(rim_x - me.pos.x) <= jump:
			keys.buttons = Intent.JUMP
		elif me.action == AthleteState.Action.JUMP and not fake and sim._can_dunk(me) and me.action_tick >= 14:
			keys.buttons = Intent.THROW
		var row: Array[Intent] = [keys, keys]
		row[1 - seat] = ai.decide(sim)
		sim.step(row)
		bitten = bitten or (me.action == AthleteState.Action.JUMP and sim.athletes[1 - seat].action == AthleteState.Action.JUMP)
		for entry: Array in events:
			if entry[1] in [&"dunk", &"dunk_block", &"brick", &"steal", &"air_steal"]:
				return [entry[1], bitten]
	return [&"", bitten]


## Vừa and Khó read some announced dunks from what they see; Dễ lets a first dunk happen (11).
func _test_reads_dunks() -> void:
	var blocked := {}
	for id in LEVELS:
		blocked[id] = [0, 0]
		var through := 0
		for seat in 2:
			for rng_seed in 30:
				for jump: float in [90.0, 110.0]:
					var how: StringName = _dunk_run(id, seat, rng_seed, jump, false)[0]
					blocked[id][seat] += 1 if how == &"dunk_block" else 0
					through += 1 if how in [&"dunk", &"brick"] else 0
		check(through >= 20, "%s: not every dunk is stopped (%d of 120 got to the rim)" % [id, through])
	check_eq(blocked[&"easy"], [0, 0], "Dễ blocks no dunk")
	for id: StringName in [&"normal", &"hard"]:
		check(blocked[id][0] >= 5 and blocked[id][1] >= 5, "%s blocks some on either side (%s)" % [id, blocked[id]])
	var fooled := 0
	for rng_seed in 30:
		fooled += 1 if _dunk_run(&"normal", rng_seed % 2, rng_seed, 110.0, true)[1] else 0
	check(fooled >= 5, "A jump that is no dunk fools Vừa now and then (%d of 30)" % fooled)
