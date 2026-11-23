class_name ClassParams
extends Resource
## Tuning of the classroom minigame (PD-067, CLASSROOM.md §6, §8.2), read-only at runtime:
## data/minigames/classroom/classroom.tres. The score table was approved by the owner on 2026-11-23.

@export_group("Lesson")
@export var rounds: int = 3
@export var questions_per_round: int = 5
## Real players and NPC classmates together, never fewer than this.
@export var min_class: int = 12

@export_group("Round 1: tap an answer")
@export var r1_correct: int = 600
## Speed points on top of a right answer, falling linearly to 0 over the answer time.
@export var r1_speed_max: int = 400
@export var r1_answer_ms: int = 10000
## A right answer that extends a run of right answers in round 1 adds this per earlier answer in the run, up to the cap.
@export var r1_streak_step: int = 100
@export var r1_streak_cap: int = 300

@export_group("Round 2: raise a hand")
@export var r2_first_correct: int = 1000
@export var r2_first_wrong: int = -300
@export var r2_second_correct: int = 700
## A classmate's Right/Wrong guess on the one answering.
@export var r2_guess: int = 100

@export_group("Round 3: run to a mat")
@export var r3_survive: int = 1000
## The last one standing, or each of those still standing after the last question.
@export var r3_last_bonus: int = 500

@export_group("Events")
## The golden question multiplies its points; any wrong answer to it costs `golden_wrong` instead of the usual penalty.
@export var golden_multiplier: int = 3
@export var golden_wrong: int = -500
@export var roll_call_miss: int = -200

@export_group("Grade book")
## A lesson counts for the subject when at least this share of its questions were answered right.
@export var pass_ratio: float = 0.5
## Passed lessons that pass the subject.
@export var lessons_to_pass: int = 5

@export_group("NPC classmates")
## Per ClassBot.Persona (NERD, SLEEPY, EAGER, FOLLOWER): the chance of a right answer.
@export var bot_accuracy: PackedFloat32Array = PackedFloat32Array([0.75, 0.4, 0.5, 0.55])
## Per persona: the answer delay, from the start of the answer time (milliseconds).
@export var bot_answer_min_ms: PackedInt32Array = PackedInt32Array([1200, 4500, 800, 2500])
@export var bot_answer_max_ms: PackedInt32Array = PackedInt32Array([4000, 9500, 3000, 7000])
## Per persona: the chance to raise a hand in round 2, and how fast (milliseconds after the question shows).
@export var bot_hand_chance: PackedFloat32Array = PackedFloat32Array([0.7, 0.15, 0.9, 0.35])
@export var bot_hand_min_ms: PackedInt32Array = PackedInt32Array([600, 2500, 250, 1500])
@export var bot_hand_max_ms: PackedInt32Array = PackedInt32Array([2000, 4800, 900, 4000])
## Every persona: the chance to guess "Right" on someone answering in round 2.
@export var bot_guess_right: float = 0.6
## Per persona: the chance to miss a surprise roll call.
@export var bot_roll_call_miss: PackedFloat32Array = PackedFloat32Array([0.0, 0.35, 0.05, 0.05])
