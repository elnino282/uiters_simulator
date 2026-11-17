class_name VersusSounds
extends Resource
## The sounds of the versus match (G8S S1, PD-060), all made by tools/audio/make_bb_sfx.py: the cues by name, how loud
## each one is, which match event plays which cue by itself, and the two loops (the crowd, the music). View only:
## VersusAudio plays them, VersusScreen decides the cues that depend on the moment (a basket, a perfect release).

## Cue name → sound. Two names may share a sound at different levels (a dribble and a loose bounce).
@export var cues: Dictionary[StringName, AudioStream] = {}
## Cue name → decibels added (a missing name: 0).
@export var cue_db: Dictionary[StringName, float] = {}
## Match event → the cue it plays by itself.
@export var event_cues: Dictionary[StringName, StringName] = {}
## Players for the cues; a new cue takes the oldest one when all are busy.
@export var voices: int = 10
## A cue's pitch varies by up to this share, so repeats do not sound the same.
@export_range(0.0, 0.2) var pitch_jitter: float = 0.04

@export_group("Loops")
## The crowd's murmur, on the SFX bus; louder when the match is tense.
@export var crowd: AudioStream
@export var crowd_calm_db: float = -14.0
@export var crowd_tense_db: float = -6.0
## Decibels per frame the crowd moves towards its level.
@export var crowd_slew_db: float = 0.2
## The music bed, on the Music bus.
@export var music: AudioStream
@export var music_db: float = -12.0

@export_group("Tension")
## The match is tense in its last seconds, or while the score is this close (points).
@export var tense_seconds: int = 10
@export var tense_margin: int = 1
