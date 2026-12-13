class_name ClassQuestion
extends RefCounted
## One question of the classroom minigame (PD-067), read by QuestionBank from
## data/minigames/classroom/questions/<subject>.json. Read-only data, no nodes.

const CHOICES := 4

## Stable ID, q_<subject>_NNN.
var id: StringName
var subject: StringName
var difficulty: int
var category: StringName
var text: String
## Four answers; `answer` is the index of the right one.
var choices: PackedStringArray
var answer: int
## text, or clip (C8: the projector shows `clip`, a ProjectorClip); rebus (C8) comes later.
var kind: StringName
var clip: Dictionary = {}
## Why the answer is right, in one line; "" when the question has none.
var why: String
## For the content review only (source, doubts); never shown.
var note: String


## A copy with its answers in another order (and `answer` following the right one).
func shuffled(rng: RandomNumberGenerator) -> ClassQuestion:
	var order: Array[int] = [0, 1, 2, 3]
	for i in range(CHOICES - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := order[i]
		order[i] = order[j]
		order[j] = swap
	var copy := ClassQuestion.new()
	copy.id = id
	copy.subject = subject
	copy.category = category
	copy.difficulty = difficulty
	copy.text = text
	copy.kind = kind
	copy.clip = clip
	copy.why = why
	copy.note = note
	for index in order:
		copy.choices.append(choices[index])
	copy.answer = order.find(answer)
	return copy
