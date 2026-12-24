extends SceneTree
## Prints the numbers of WalkLinkRun over every link, for a before and after comparison:
##   godot --headless --path game --script res://tests/support/walk_link_print.gd


func _initialize() -> void:
	_main.call_deferred()


func _main() -> void:
	for link: Array in WalkLinkRun.LINKS:
		var uneven := 0
		var frames := 0
		var delay := 0.0
		var largest := 0.0
		for rng_seed in range(1, 6):
			var run := WalkLinkRun.new(self, link, rng_seed)
			uneven += run.uneven
			frames += run.walking_frames
			delay += run.delay / 5.0
			largest = maxf(largest, run.largest_step)
		print("%-22s uneven frames: %5d of %d (%.1f%%)   delay: %4.0f ms   largest step: %5.1f px" % [link[0], uneven, frames,
				100.0 * uneven / frames, delay, largest])
	quit()
