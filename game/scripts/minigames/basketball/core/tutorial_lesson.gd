class_name TutorialLesson
extends Resource
## One lesson of Học chơi (G8T-5, PD-065): one move of the versus match, taught by a demo the computer plays on the
## player's athlete and then practised in a staged drill until the goal is met. Read-only at runtime; the course
## (TutorialCourse, tutorial_course.tres) holds the twelve lessons. The player is seat 0 (team 0, attacking the rim at
## +x); the opponent is seat 1. Kinds of TutorBot: `opponent` sets up the situation, `demo` plays the move.

@export var id: StringName = &""
## 0, 1 or 2: Cơ bản, Phòng thủ, Khắc chế & Siêu.
@export var chapter: int = 0
@export var title: String = ""
## The one line that says what to do.
@export var instruction: String = ""
## The same line for touch controls, which have no keys ("": `instruction`).
@export var touch_instruction: String = ""
## The keys of the move, as the key caps show them (A, D, W, J, S, Shift, I).
@export var keys: PackedStringArray = PackedStringArray()
## Shown after TutorialRules.HINT_AFTER failed tries.
@export var hint: String = ""
## Said with the tick when the lesson is done.
@export var praise: String = ""

@export_group("Drill")
@export var player_x: float = 300.0
@export var opponent_x: float = 100.0
@export var player_has_ball: bool = true
## The player's Siêu ném energy at the start (0 to MatchParams.energy_max).
@export var player_energy: float = 0.0
## TutorBot kind of the opponent, and of the demo on the player's athlete.
@export var opponent: StringName = &"idle"
@export var demo: StringName = &""
## Ticks before a try that has not ended counts as missed (0: no limit).
@export var attempt_ticks: int = 0
## The drill is staged again after each success (false: the player goes on from where it is).
@export var restage: bool = true

@export_group("Goal")
## &"dash" (a dash begun), &"score" (a basket of the player's side) or the kind of a MatchSim event the player does
## (steal, block, dunk, charge, dunk_block, air_steal, bait).
@export var goal: StringName = &""
@export var goal_count: int = 1
## For &"score": only baskets worth this many points (0: any).
@export var goal_points: int = 0
## For &"score": only baskets of this shot (&"air": from a W jump, &"super": a super shot or dunk; &"": any).
@export var goal_shot: StringName = &""
## The goal as the panel shows it, before the count ("Ghi 2 bàn").
@export var goal_label: String = ""
