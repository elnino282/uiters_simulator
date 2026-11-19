class_name FootballArt
extends VersusArt
## The head-football moves of the v02 athlete (PD-066): kicks, volley, overhead kick, header, chest and thigh traps and
## running with the ball, drawn by the same rig as the basketball athlete (art_source/football_side_v01/athlete). Same
## layout and layers as VersusArt's athlete, so the same look swap applies; only the frame table differs.

const FOOTBALL_FRAMES := "res://data/minigames/head_football/athlete_fb_frames.json"


func _init() -> void:
	super()
	frames = _read(FOOTBALL_FRAMES)
