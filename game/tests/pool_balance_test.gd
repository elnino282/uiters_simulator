extends SceneTreeTest
## godot --headless --path game --script res://tests/pool_balance_test.gd
## The three levels of the pool computer player against each other (PD-102): how often each pots a ball on the same
## hundred tables, and whole games, computer against computer.

const LEVELS: Array[PoolAIParams] = [preload("res://data/minigames/pool/ai_easy.tres"),
		preload("res://data/minigames/pool/ai_normal.tres"), preload("res://data/minigames/pool/ai_hard.tres")]
## The share of tables on which a level pots a ball of its own and keeps the table, in percent.
const BANDS: Array[Vector2i] = [Vector2i(25, 45), Vector2i(45, 65), Vector2i(65, 85)]
const TABLES := 100
const Group = PoolRules.Group


func run_tests() -> void:
	_pot_rates()
	_games()
	check(true, "Ran to the end")


func _decide(level: PoolAIParams, game: PoolMatch, rng_seed: int) -> PoolAI:
	var ai := PoolAI.new(level, rng_seed)
	ai.begin(game)
	while not ai.think(1000000):
		pass
	return ai


## Plays the turn of the seat at the table; false when the shot was refused.
func _turn(game: PoolMatch, ai: PoolAI) -> bool:
	if ai.moves_cue:
		game.place_cue(game.turn, ai.place)
	if not game.shoot(game.turn, ai.shot):
		return false
	for tick in 3000:
		if game.phase == PoolMatch.Phase.AIM or game.phase == PoolMatch.Phase.FINISHED:
			break
		game.step()
	return true


## The table after a break of rack `number`, for seat 0 with the solids; null when the break lost the cue ball or
## the 8.
func _table(number: int) -> PoolMatch:
	var game := PoolMatch.new(PoolMatch.TABLE, PoolMatch.PARAMS, number)
	game.sim.place(PoolSim.CUE, Vector2(100, 90 + number % 50))
	game.sim.strike(PoolShot.make((game.table.foot_spot() - game.sim.pos[PoolSim.CUE]).normalized(), 0.95))
	for tick in 900:
		game.sim.step()
	game.sim.halt()
	if not game.sim.on_table(PoolSim.CUE) or not game.sim.on_table(PoolSim.EIGHT):
		return null
	game.breaking = false
	game.in_hand = false
	game.groups = PackedInt32Array([Group.SOLIDS, Group.STRIPES])
	return game


func _pot_rates() -> void:
	var rates := PackedInt32Array()
	for index in LEVELS.size():
		var level := LEVELS[index]
		var potted := 0
		var fouls := 0
		var tables := 0
		var number := 0
		while tables < TABLES:
			number += 1
			var game := _table(number)
			if game == null:
				continue
			tables += 1
			_turn(game, _decide(level, game, number))
			if game.last_foul != PoolRules.Foul.NONE:
				fouls += 1
			elif game.phase == PoolMatch.Phase.FINISHED or game.turn == 0:
				potted += 1
		rates.append(potted)
		check(potted >= BANDS[index].x and potted <= BANDS[index].y, "Level %s pots on %d to %d of %d tables (%d)" % [level.level_id, BANDS[index].x, BANDS[index].y, TABLES, potted])
		check(fouls <= 25, "Level %s fouls on at most a quarter of them (%d)" % [level.level_id, fouls])
		print("pool %s: potted on %d of %d tables, fouled on %d" % [level.level_id, potted, TABLES, fouls])
	check(rates[0] < rates[1] and rates[1] < rates[2], "A higher level pots more often")


## Whole games: seat 0 plays `first`, seat 1 `second`; the breaker alternates. The winner of each.
func _match(first: PoolAIParams, second: PoolAIParams, games: int) -> PackedInt32Array:
	var wins := PackedInt32Array([0, 0, 0])
	var longest := 0
	for number in games:
		var game := PoolMatch.new(PoolMatch.TABLE, PoolMatch.PARAMS, number + 500, number % 2)
		var shots := 0
		while game.phase != PoolMatch.Phase.FINISHED and shots < 200:
			var level := first if game.turn == 0 else second
			if not _turn(game, _decide(level, game, number * 1000 + shots)):
				break
			shots += 1
		longest = maxi(longest, shots)
		if game.phase == PoolMatch.Phase.FINISHED:
			wins[game.winner] += 1
		else:
			wins[2] += 1
	print("pool %s against %s: %d to %d, %d unfinished, longest game %d shots" % [first.level_id, second.level_id, wins[0], wins[1], wins[2], longest])
	return wins


func _games() -> void:
	var hard_easy := _match(LEVELS[2], LEVELS[0], 10)
	check_eq(hard_easy[2], 0, "Ten games of hard against easy all end")
	check(hard_easy[0] >= 8, "Hard wins at least 8 of 10 against easy (%d)" % hard_easy[0])
	var normal_easy := _match(LEVELS[0], LEVELS[1], 10)
	check_eq(normal_easy[2], 0, "Ten games of easy against normal all end")
	check(normal_easy[1] >= 6, "Normal wins at least 6 of 10 against easy (%d)" % normal_easy[1])
	var same := _match(LEVELS[1], LEVELS[1], 6)
	check_eq(same[2], 0, "Six games of normal against normal all end")
