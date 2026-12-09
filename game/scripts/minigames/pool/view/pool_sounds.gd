class_name PoolSounds
extends Resource
## The sounds of the pool table (PD-102) and how PoolAudio plays them: several recordings of each cue, how loud each
## cue is, how its loudness and pitch follow the strength of the hit, and the two loops (balls rolling, the room).
## Data only: swapping a sound for a better one is a change of this resource, not of code.

## Cue name → its variants; one is picked at random, never the same twice in a row.
@export var cues: Dictionary[StringName, Array] = {}
## Cue name → decibels added (a missing name: 0).
@export var cue_db: Dictionary[StringName, float] = {}
## Cues a busy pool never takes a player from (a ball dropping, the end of the game).
@export var kept: Array[StringName] = []
## Players for the cues.
@export_range(4, 32) var voices: int = 12

@export_group("Hits")
## A hit of strength 0 is this much quieter than one of strength 1 (decibels); between them the loudness follows
## the square root of the strength, as the ear does.
@export var quiet_db: float = -22.0
## A hit of strength 0 and one of strength 1 play at these pitches: a harder hit rings a little brighter.
@export var pitch_soft: float = 0.94
@export var pitch_hard: float = 1.05
## Each play is this share higher or lower, at random, so repeats do not sound the same.
@export_range(0.0, 0.2) var pitch_jitter: float = 0.05
## Closing speeds (px/s) under which a touch is silent, and from which a ball hit is ordinary and hard.
@export var silent_speed: float = 14.0
@export var ball_speed: float = 170.0
@export var hard_speed: float = 620.0
## The break's own sound plays when the first hit of the break closes at least this fast.
@export var break_speed: float = 500.0
## At most this many ball, cushion and pocket sounds start in one tick (the hardest ones).
@export var per_tick: Vector3i = Vector3i(3, 2, 2)
## The same two balls, or a ball and the same cushion, are silent for this many ticks after they sounded.
@export var repeat_ticks: int = 5
## How far a sound at the table's end sits to that side: 0 centre, 1 all the way.
@export_range(0.0, 1.0) var pan_width: float = 0.6

@export_group("Loops")
## Balls rolling on the cloth; its level and pitch follow how fast the balls move in all.
@export var roll: AudioStream
@export var roll_quiet_db: float = -40.0
@export var roll_loud_db: float = -14.0
## The summed speed of the balls (px/s) at which the roll is at its loudest.
@export var roll_full_speed: float = 2400.0
## Decibels per tick the roll moves towards its level.
@export var roll_slew_db: float = 2.5
## The room around the table, under everything.
@export var room: AudioStream
@export var room_db: float = -30.0


## How strong a hit closing at `speed` is, 0 to 1, against the table's top speed.
func strength(speed: float, top_speed: float) -> float:
	return clampf((speed - silent_speed) / maxf(top_speed - silent_speed, 1.0), 0.0, 1.0)


## Decibels for a hit of `power` 0 to 1.
func level_db(power: float) -> float:
	return lerpf(quiet_db, 0.0, sqrt(clampf(power, 0.0, 1.0)))


## Pitch for a hit of `power` 0 to 1, before the random share.
func pitch_of(power: float) -> float:
	return lerpf(pitch_soft, pitch_hard, clampf(power, 0.0, 1.0))


## The ball cue for a closing speed.
func ball_cue(speed: float) -> StringName:
	return &"ball_hard" if speed >= hard_speed else (&"ball" if speed >= ball_speed else &"ball_soft")
