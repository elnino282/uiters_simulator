extends SceneTree
## Prints the numbers of WalkLinkRun over every link, for a before and after comparison:
##   godot --headless --path game --script res://tests/support/walk_link_print.gd


func _initialize() -> void:
	_main.call_deferred()


func _main() -> void:
	for speed: float in [NetMovementRules.MAX_SPEED, NetMovementRules.MAX_SPEED * Player.SPRINT_FACTOR]:
		print("%d px/s" % roundi(speed))
		for link: Array in WalkLinkRun.LINKS:
			_print_link(link, speed)
	quit()


func _print_link(link: Array, speed: float) -> void:
	var uneven := 0
	var frames := 0
	var delay := 0.0
	var largest := 0.0
	var held := 0.0
	for rng_seed in range(1, 6):
		var run := WalkLinkRun.new(self, link, rng_seed, 60, speed)
		uneven += run.uneven
		frames += run.walking_frames
		delay += run.delay / 5.0
		largest = maxf(largest, run.largest_step)
		held = maxf(held, run.held_back)
	print("%-22s uneven frames: %5d of %d (%.1f%%)   delay: %4.0f ms   largest step: %5.1f px   held back: %5.1f px" % [link[0], uneven, frames,
			100.0 * uneven / frames, delay, largest, held])
