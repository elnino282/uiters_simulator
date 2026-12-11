class_name PianoParams
extends Resource
## Tuning of the piano minigame (G7, PD-051), read-only at runtime: data/minigames/piano/piano.tres.

@export_group("Timing")
## A press this close to a note (milliseconds, either side) is Perfect.
@export var perfect_ms: int = 45
## Up to this far it is Good; beyond it the note is missed.
@export var good_ms: int = 100

@export_group("Score")
@export var perfect_points: int = 100
@export var good_points: int = 50
## Every `combo_step` hits in a row add `combo_bonus_percent` to a hit's points, up to `combo_cap` steps.
@export var combo_step: int = 10
@export var combo_bonus_percent: int = 10
@export var combo_cap: int = 10
## A press that finds no note takes this many points off (never below zero) and weighs this much of a note in the
## accuracy, so pressing every key all the time scores nothing and grades D.
@export var stray_points: int = 20
@export var stray_weight: float = 0.5

@export_group("Grades")
## Lowest accuracy (0..1) of each letter, best first: S, A, B, C. Below the last one is D.
@export var grade_floors: PackedFloat32Array = PackedFloat32Array([0.95, 0.85, 0.7, 0.5])
## A play below this accuracy (0..1) does not count: not saved, no record, no daily challenge (MG-piano-01).
@export var min_counted_accuracy: float = 0.3

@export_group("View")
## How long a note falls before it reaches the keys (milliseconds).
@export var fall_ms: int = 1600
## The count-in after a pause (milliseconds).
@export var resume_ms: int = 1800

@export_group("Calibration")
## Taps asked for, the click interval, and the first taps left out of the result.
@export var calibration_taps: int = 12
@export var calibration_interval_ms: int = 500
@export var calibration_warmup: int = 2
## The offset is kept inside ± this (milliseconds).
@export var max_offset_ms: int = 300
