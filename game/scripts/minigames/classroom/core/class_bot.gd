class_name ClassBot
extends RefCounted
## An NPC classmate (PD-067, CLASSROOM.md §8.2), driven by the server's ClassSession. Each bot has its own seeded RNG,
## so a lesson replays the same way from the same seed. The persona's numbers are in ClassParams. NPCs are ranked in
## the lesson like anyone, but never get rewards, titles or a place on the server's leaderboards.

## NERD answers fast and right and often raises a hand; SLEEPY is slow and may miss the roll call; EAGER raises a hand
## first and often answers wrong; FOLLOWER goes to the most crowded mat in round 3.
enum Persona { NERD, SLEEPY, EAGER, FOLLOWER }

const PERSONAS := 4

var persona: Persona
var _params: ClassParams
var _rng := RandomNumberGenerator.new()


func _init(bot_persona: Persona, params: ClassParams, bot_seed: int) -> void:
	persona = bot_persona
	_params = params
	_rng.seed = bot_seed


## `count` personas, as even a mix as the count allows, in a random order.
static func personas(count: int, rng: RandomNumberGenerator) -> Array[Persona]:
	var result: Array[Persona] = []
	for index in count:
		result.append((index % PERSONAS) as Persona)
	for i in range(count - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := result[i]
		result[i] = result[j]
		result[j] = swap
	return result


## Whether this bot gets a question right (by its persona's accuracy).
func knows() -> bool:
	return _rng.randf() < _params.bot_accuracy[persona]


## The choice this bot taps for `question`: the right one when it knows it, else one of the three others.
func choose(question: ClassQuestion) -> int:
	return question.answer if knows() else _wrong(question.answer, ClassQuestion.CHOICES)


## When this bot taps its answer, in milliseconds from the start of the answer time.
func answer_delay_ms() -> int:
	return _rng.randi_range(_params.bot_answer_min_ms[persona], _params.bot_answer_max_ms[persona])


## Round 2: when this bot raises its hand after the question shows, or -1 when it does not.
func hand_delay_ms() -> int:
	if _rng.randf() >= _params.bot_hand_chance[persona]:
		return -1
	return _rng.randi_range(_params.bot_hand_min_ms[persona], _params.bot_hand_max_ms[persona])


## Round 2: this bot's Right/Wrong guess on someone answering (true is "Right").
func guess() -> bool:
	return _rng.randf() < _params.bot_guess_right


func misses_roll_call() -> bool:
	return _rng.randf() < _params.bot_roll_call_miss[persona]


## Round 3: the mat (0..3) this bot ends on. `right` is the right mat; `crowd` counts who stands on each mat now.
## A FOLLOWER goes where most stand (when anyone stands anywhere); the others go by what they know.
func pick_mat(right: int, crowd: PackedInt32Array) -> int:
	if persona == Persona.FOLLOWER:
		var most := 0
		for mat in range(1, crowd.size()):
			if crowd[mat] > crowd[most]:
				most = mat
		if crowd.size() > 0 and crowd[most] > 0:
			return most
	return right if knows() else _wrong(right, ClassQuestion.CHOICES)


func _wrong(right: int, count: int) -> int:
	var pick := _rng.randi_range(0, count - 2)
	return pick if pick < right else pick + 1
