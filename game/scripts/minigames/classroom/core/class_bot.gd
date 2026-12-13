class_name ClassBot
extends RefCounted

## Four classmates with different confidence, only voting among visible choices.
static func suggest(q: ClassQuestion, hidden: Array, persona: int, rng: RandomNumberGenerator) -> int:
	var chance: float = 0.85 - (q.difficulty - 1) / 28.0 + [0.12, -0.12, 0.04, -0.04][persona % 4]
	var wrong := [0, 1, 2, 3]
	wrong.erase(q.answer)
	for index: int in hidden:
		wrong.erase(index)
	if rng.randf() < maxf(chance, 1.0 / (wrong.size() + 1)):
		return q.answer
	return wrong[rng.randi_range(0, wrong.size() - 1)]
