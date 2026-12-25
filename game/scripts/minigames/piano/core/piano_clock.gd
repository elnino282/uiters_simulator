class_name PianoClock
extends RefCounted
## The song clock of the piano minigame (G7, PD-051). Song time never adds up frame deltas: it is a monotonic clock
## anchored at the start of the play. Every sound of the piano is started by this clock (nothing is recorded ahead), so it
## needs no audio clock, and must not follow one: on the Web the engine reports a sample's position about 1 s late, and
## a clock steered by it threw the song back by that second. How late the device sounds is the calibration's
## job. The caller passes the time; nothing here reads a clock.

## Song time is (now − this) in microseconds.
var _anchor_usec: float = 0.0
var _paused_at: int = -1
var running: bool = false


## Starts the clock at song time `from_ms` (negative: the lead-in).
func start(now_usec: int, from_ms: int) -> void:
	_anchor_usec = float(now_usec) - from_ms * 1000.0
	_paused_at = -1
	running = true


func song_ms(now_usec: int) -> int:
	return floori(exact_ms(now_usec))


## Song time with its fraction of a millisecond, for drawing.
func exact_ms(now_usec: int) -> float:
	return (float(_paused_at if _paused_at >= 0 else now_usec) - _anchor_usec) / 1000.0


func pause(now_usec: int) -> void:
	if _paused_at < 0:
		_paused_at = now_usec


## Continues from song time `from_ms` (a little before the pause: the count-in).
func resume(now_usec: int, from_ms: int) -> void:
	start(now_usec, from_ms)


func is_paused() -> bool:
	return _paused_at >= 0
