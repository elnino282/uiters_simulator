class_name PoolSounds
extends Resource
## The sounds of the pool table (PD-102) and how PoolAudio plays them: several recordings of each cue, how loud each
## cue is, how its loudness and pitch follow the strength of the hit, and the sound of balls rolling. The levels leave
## room for the hits of a break to sound together without their sum passing full scale: on the Web the browser plays
## each sound itself and nothing limits the sum.
## Data only: swapping a sound for a better one is a change of this resource, not of code.

## Cue name → its variants; one is picked at random, never the same twice in a row.
@export var cues: Dictionary[StringName, Array] = {}
## Cue name → decibels added (a missing name: 0).
@export var cue_db: Dictionary[StringName, float] = {}
## Cues a busy pool never takes a player from (a ball dropping, the end of the game).
@export var kept: Array[StringName] = []
## Players for the cues.
@export_range(4, 32) var voices: int = 16
## A busy pool gives a new sound a player whose own sound ends within this many ticks; cutting a sound earlier is a
## click.
@export var steal_ticks: int = 2

@export_group("Hits")
## Trim for secondary collisions within a burst.
@export var secondary_db: float = 0.0
## A hit of strength 0 is this much quieter than one of strength 1 (decibels); between them the loudness follows
## the square root of the strength, as the ear does.
@export var quiet_db: float = -14.0
## A hit of strength 0 and one of strength 1 play at these pitches: a harder hit rings a little brighter.
@export var pitch_soft: float = 0.97
@export var pitch_hard: float = 1.03
## Each play is this share higher or lower, at random, so repeats do not sound the same.
@export_range(0.0, 0.2) var pitch_jitter: float = 0.03
## Closing speeds (px/s) under which a touch is silent, and from which a ball hit is ordinary and hard.
@export var silent_speed: float = 14.0
@export var ball_speed: float = 170.0
@export var hard_speed: float = 620.0
## The break's own sound plays when the first hit of the break closes at least this fast.
@export var break_speed: float = 500.0
## At most this many ball, cushion and pocket sounds start in one tick (the hardest ones). The break's own sound
## counts as one ball sound.
@export var per_tick: Vector3i = Vector3i(2, 1, 1)
## The same two balls, or a ball and the same cushion, are silent for this many ticks after they sounded.
@export var repeat_ticks: int = 5
## How far a sound at the table's end sits to that side: 0 centre, 1 all the way.
@export_range(0.0, 1.0) var pan_width: float = 0.6

@export_group("Roll")
## Balls rolling on the cloth: one long sound, not a loop (the Web build repeats a loop by starting it again, with
## a gap every time round). Its level follows how fast the balls move in all, its pitch never changes. It starts
## and stops at roll_quiet_db, which is too quiet to hear, so neither is a click. Nothing sounds while the balls
## are at rest: the table has no sound of its own.
@export var roll: AudioStream
@export var roll_quiet_db: float = -48.0
@export var roll_loud_db: float = -22.0
## The summed speed of the balls (px/s) from which the roll sounds, and at which it is at its loudest.
@export var roll_min_speed: float = 60.0
@export var roll_full_speed: float = 2400.0
## Decibels per tick the roll moves towards its level.
@export var roll_slew_db: float = 1.5
## The playing roll is set to a new level only when it is this far from it (decibels): a level set every tick is
## heard as a rattle.
@export var roll_step_db: float = 1.0


## How strong a hit closing at `speed` is, 0 to 1, against the table's top speed.
func strength(speed: float, top_speed: float) -> float:
	return clampf((speed - silent_speed) / maxf(top_speed - silent_speed, 1.0), 0.0, 1.0)


## Decibels for a hit of `power` 0 to 1.
func level_db(power: float) -> float:
	return lerpf(quiet_db, 0.0, sqrt(clampf(power, 0.0, 1.0)))


## Pitch for a hit of `power` 0 to 1, before the random share.
func pitch_of(power: float) -> float:
	return lerpf(pitch_soft, pitch_hard, clampf(power, 0.0, 1.0))


## Every sound of the list, each once: what PoolAudio hands the browser before the game starts.
func streams() -> Array[AudioStream]:
	var out: Array[AudioStream] = []
	for cue: StringName in cues:
		for variant: AudioStream in cues[cue]:
			if not out.has(variant):
				out.append(variant)
	if roll != null:
		out.append(roll)
	return out


## The ball cue for a closing speed.
func ball_cue(speed: float) -> StringName:
	return &"ball_hard" if speed >= hard_speed else (&"ball" if speed >= ball_speed else &"ball_soft")
