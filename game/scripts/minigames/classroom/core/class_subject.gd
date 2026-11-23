class_name ClassSubject
extends Resource
## A subject of the classroom minigame (PD-067, CLASSROOM.md §2): its stable ID (the questions file
## data/minigames/classroom/questions/<subject_id>.json and the leaderboard variant) and its name.

@export var subject_id: StringName
## As shown in the lobby and in titles ("Thủ khoa <display_name>").
@export var display_name: String
