extends SceneTree
## Prints the numbers of FootballLinkRun over every link, for a before and after comparison:
##   godot --headless --path game --script res://tests/support/football_link_print.gd


func _initialize() -> void:
	for link: Array in FootballLinkRun.LINKS:
		var tugs := 0
		var drawn := 0
		var largest := 0.0
		var ticks := 0
		for rng_seed in range(1, 6):
			var run := FootballLinkRun.new(link, rng_seed).run()
			tugs += run.tugs
			drawn += run.drawn_tugs
			largest = maxf(largest, run.largest)
			ticks += run.live_ticks
		print("%-22s tugs > 8 px: %4d   drawn: %4d   largest: %6.1f px   (%d live player-ticks)" % [link[0], tugs, drawn, largest, ticks])
	quit()
