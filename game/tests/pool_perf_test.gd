extends SceneTreeTest
## godot --headless --path game --script res://tests/pool_perf_test.gd
## What a tick of the pool table costs (PD-102). The counts of work are exact and the same on every machine; the
## times are the best of three runs, against limits with room for a slow CI machine (the Web build is measured by
## hand: PLAYTEST.md).

const TABLE: PoolTable = preload("res://data/minigames/pool/table.tres")
const PARAMS: PoolParams = preload("res://data/minigames/pool/match.tres")


func run_tests() -> void:
	_work()
	_time()
	check(true, "Ran to the end")


## The standard break: the cue ball from the head spot straight into the apex at full power.
func _break(sim: PoolSim) -> void:
	sim.rack(7)
	sim.strike(PoolShot.make(Vector2.RIGHT, 1.0))


func _work() -> void:
	var sim := PoolSim.new(TABLE, PARAMS)
	_break(sim)
	var most_cuts := 0
	var most_tests := 0
	var all_tests := 0
	var ticks := 0
	while not sim.is_at_rest() and ticks < 2000:
		sim.step()
		most_cuts = maxi(most_cuts, sim.work_cuts)
		most_tests = maxi(most_tests, sim.work_tests)
		all_tests += sim.work_tests
		ticks += 1
	var fastest_cuts := ceili(PARAMS.max_speed * PoolSim.DT / (TABLE.ball_radius * PARAMS.step_fraction))
	check(fastest_cuts <= PARAMS.max_substeps, "The fastest ball there is needs no more cuts than a tick may have (%d of %d)" % [fastest_cuts, PARAMS.max_substeps])
	check(most_cuts <= fastest_cuts, "A break never cuts a tick finer than that (%d)" % most_cuts)
	check(most_tests <= 4000, "The busiest tick of a break tests at most 4000 pairs (%d)" % most_tests)
	check(all_tests <= 250000, "A whole break tests at most 250000 pairs (%d)" % all_tests)
	check(ticks <= 600, "A break rests within ten seconds (%d ticks)" % ticks)
	print("pool break: %d ticks, most cuts %d, most pair tests %d, all pair tests %d" % [ticks, most_cuts, most_tests, all_tests])


func _time() -> void:
	var sim := PoolSim.new(TABLE, PARAMS)
	var best_worst := 1 << 30
	var best_total := 1 << 30
	for run in 3:
		_break(sim)
		var worst := 0
		var total := 0
		var ticks := 0
		while not sim.is_at_rest() and ticks < 2000:
			var start := Time.get_ticks_usec()
			sim.step()
			var took := Time.get_ticks_usec() - start
			worst = maxi(worst, took)
			total += took
			ticks += 1
		best_worst = mini(best_worst, worst)
		best_total = mini(best_total, total)
	check(best_worst <= 2000, "The slowest tick of a break takes at most 2 ms (%d us)" % best_worst)
	check(best_total <= 120000, "A whole break takes at most 120 ms (%d us)" % best_total)
	print("pool break: slowest tick %d us, whole break %d us" % [best_worst, best_total])
