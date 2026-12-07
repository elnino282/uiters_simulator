class_name PianoJamLoop
extends Resource
## The backing of Đàn tự do (the piano's free play, docs/PIANO.md): a short loop the game plays by itself and the five
## pitches the player's keys sound. The keys are a pentatonic scale over the loop's chords, so any key at any time sounds
## right. Read-only at runtime: data/minigames/piano/jam_loop.tres. Pure data, no nodes.

## Beats per minute; the loop counts in eighth notes (steps).
@export var bpm: int = 84
## Steps in one turn of the loop.
@export var steps: int = 32
## The loop's notes, flat: [step, midi, velocity, …], step in 0..steps-1.
@export var notes: PackedInt32Array = PackedInt32Array()
## The pitches of the player's keys, left to right.
@export var keys: PackedInt32Array = PackedInt32Array([60, 62, 64, 67, 69])


## The length of a step (an eighth note) in milliseconds.
func step_ms() -> int:
	return 30000 / bpm


## (midi, velocity) of every note that sounds on `step` (0..steps-1).
func notes_at(step: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for index in range(0, notes.size() - 2, 3):
		if notes[index] == step:
			result.append(Vector2i(notes[index + 1], notes[index + 2]))
	return result
