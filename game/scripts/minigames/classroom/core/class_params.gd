class_name ClassParams
extends Resource
## Tuning of the classroom minigame (PD-067, CLASSROOM.md §6, §8.2), read-only at runtime:
## data/minigames/classroom/classroom.tres. The score table was approved by the owner on 2026-11-23.

@export_group("Lesson")
## Two rounds since 2026-11-24: the owner dropped round 3 (running to a mat, C5).
@export var rounds: int = 2
@export var questions_per_round: int = 5
## Real players and NPC classmates together, never fewer than this.
@export var min_class: int = 12
## Rounds the server plays: both since C4.
@export var rounds_played: int = 2

@export_group("Timing (milliseconds)")
## From the first real player sitting down to the start of the lesson.
@export var lobby_ms: int = 60000
## A question shows without its answers first, so speed measures thinking, not reading.
@export var read_ms: int = 3000
@export var reveal_ms: int = 2000
@export var board_ms: int = 2000
## The reveal of a projector question (C8): its clip plays the explanation.
@export var clip_reveal_ms: int = 3500
## The final ranking stays up this long before the next lobby.
@export var result_ms: int = 10000
## The top three stand on the podium this long before the result (C6); 0 skips the podium.
@export var podium_ms: int = 6000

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
## After the reading time: how long hands may go up. Two hands close it at once.
@export var r2_hand_ms: int = 5000
## A hand raised during the reading time locks that player out for this long once hands may go up.
@export var r2_early_lock_ms: int = 1000
## How long the one answering has.
@export var r2_answer_ms: int = 8000
## The pause after a wrong first answer, before the second hand's turn.
@export var r2_pass_ms: int = 1500
## Round 2's reveal stays longer than round 1's: it tells one or two turns and the guesses on them.
@export var r2_reveal_ms: int = 3500

@export_group("Events")
## The golden question multiplies its points; any wrong answer to it costs `golden_wrong` instead of the usual penalty.
@export var golden_multiplier: int = 3
@export var golden_wrong: int = -500
@export var roll_call_miss: int = -200
## The chance that a lesson has a golden question (never the first), and a surprise roll call.
@export var golden_chance: float = 0.6
@export var roll_call_chance: float = 0.6
## How long a called player has to answer "Có!"; the board that carries the roll call stays that long.
@export var roll_call_ms: int = 3000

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
## Per persona: the chance to raise a hand in round 2, and how fast (milliseconds after hands may go up). Audit
## MG-classroom-03: no NPC before 800 ms, so a player whose hand reaches the server 900 ms after hands may go up is
## first in at least 70% of questions (CLASSROOM.md §10; classroom_session_test measures it).
@export var bot_hand_chance: PackedFloat32Array = PackedFloat32Array([0.7, 0.15, 0.9, 0.35])
@export var bot_hand_min_ms: PackedInt32Array = PackedInt32Array([1200, 2500, 800, 1500])
@export var bot_hand_max_ms: PackedInt32Array = PackedInt32Array([3000, 4800, 2200, 4000])
## Every persona: the chance to guess "Right" on someone answering in round 2.
@export var bot_guess_right: float = 0.6
## Every persona: when it guesses, from the start of the turn (milliseconds).
@export var bot_guess_min_ms: int = 600
@export var bot_guess_max_ms: int = 4000
## Per persona: the name an NPC classmate shows ("Bot <name>", numbered when it repeats).
@export var bot_names: PackedStringArray = PackedStringArray(["Mọt sách", "Ngủ gật", "Hăng hái", "Theo đám đông"])
## Per persona: the chance to miss a surprise roll call.
@export var bot_roll_call_miss: PackedFloat32Array = PackedFloat32Array([0.0, 0.35, 0.05, 0.05])
