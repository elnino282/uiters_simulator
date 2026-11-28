class_name DrlMilestone
extends Resource
## One step of the ĐRL road (G12b, PD-076; PROGRESSION.md §2.3): at `drl` points the server gives `rewards` (item IDs).
## Read-only at runtime.

@export var drl: int = 0
## A school year starts here (Năm 2 at 200 …; graduation at 800).
@export var is_year: bool = false
## What the student card's road shows, e.g. "Lên Năm 2 · áo CLB, áo Đoàn".
@export var label: String = ""
@export var rewards: Array[StringName] = []
