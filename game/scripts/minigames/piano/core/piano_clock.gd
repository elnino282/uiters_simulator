class_name PianoClock
extends RefCounted
## The song clock of the piano minigame (G7, PD-051). Song time never adds up frame deltas: it is a monotonic clock
## anchored at the start of the play, steered to the audio clock (the playback position of the song's track, PianoVoices)
## whenever that is running. The Web spike of 2026-11-17 showed the audio position advancing at the wall-clock rate in
## steps of about 11 ms, so the monotonic clock gives the smooth value and the audio clock the true one: a small
## difference is closed gradually, a large one (the track started late, the tab slept) at once. Without audio (headless
## tests, a muted device) it is the monotonic clock alone. The caller passes the time; nothing here reads a clock.

## A difference above this (ms) is taken over at once.
const SNAP_MS := 60.0
## The share of a smaller difference closed per sync(). Small: the audio position is uneven by some milliseconds, and the
## falling notes must not shake with it.
const PULL := 0.02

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


## Steers the clock to the audio clock's song time `audio_ms`; below 0 means the audio clock is not running.
func sync(now_usec: int, audio_ms: float) -> void:
	if audio_ms < 0.0 or _paused_at >= 0 or not running:
		return
	var error := audio_ms - (float(now_usec) - _anchor_usec) / 1000.0
	_anchor_usec -= (error if absf(error) > SNAP_MS else error * PULL) * 1000.0
