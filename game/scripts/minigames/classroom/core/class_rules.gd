class_name ClassRules
extends RefCounted
## Scoring of the classroom minigame (PD-067, CLASSROOM.md §6), used by the server's ClassSession. Static, no state.
## Points of one question never include the round 1 streak bonus; a golden question multiplies only the question's
## points, and any wrong answer to it costs `golden_wrong`. Not answering is never "wrong": it scores 0.

## The game's ID in the scores table and on the wire.
const GAME_ID := "classroom"


## Round 1: a right answer `elapsed_ms` after the answers showed, or a wrong one.
static func round1_points(correct: bool, elapsed_ms: int, golden: bool, params: ClassParams) -> int:
	if not correct:
		return params.golden_wrong if golden else 0
	var left := params.r1_answer_ms - clampi(elapsed_ms, 0, params.r1_answer_ms)
	var points := params.r1_correct + params.r1_speed_max * left / params.r1_answer_ms
	return points * (params.golden_multiplier if golden else 1)


## Round 1: the bonus of a right answer that makes a run of `streak` right answers in a row (1 for the first).
static func streak_bonus(streak: int, params: ClassParams) -> int:
	return clampi((streak - 1) * params.r1_streak_step, 0, params.r1_streak_cap)


## Round 2: the answer of the first (`order` 1) or second (2) to raise a hand.
static func round2_points(order: int, correct: bool, golden: bool, params: ClassParams) -> int:
	if not correct:
		if golden:
			return params.golden_wrong
		return params.r2_first_wrong if order == 1 else 0
	var points := params.r2_first_correct if order == 1 else params.r2_second_correct
	return points * (params.golden_multiplier if golden else 1)


## Round 2: a classmate's Right/Wrong guess on the one answering.
static func guess_points(guessed_right: bool, params: ClassParams) -> int:
	return params.r2_guess if guessed_right else 0


## Round 3: standing on the right mat when the question locks.
static func round3_points(survived: bool, params: ClassParams) -> int:
	return params.r3_survive if survived else 0


## Round 3: the bonus of the last one standing, or of each still standing after the last question.
static func last_standing_bonus(params: ClassParams) -> int:
	return params.r3_last_bonus


static func roll_call_points(answered: bool, params: ClassParams) -> int:
	return 0 if answered else params.roll_call_miss


## Grade book: whether a lesson with `correct` of `total` right answers counts for its subject.
static func lesson_passed(correct: int, total: int, params: ClassParams) -> bool:
	return total > 0 and correct >= ceili(total * params.pass_ratio - 0.00001)


## Grade book: whether `passed_lessons` lessons pass the subject.
static func subject_passed(passed_lessons: int, params: ClassParams) -> bool:
	return passed_lessons >= params.lessons_to_pass

