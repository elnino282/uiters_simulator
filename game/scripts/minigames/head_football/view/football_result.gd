class_name FootballResult
extends Control
## Kết quả (PD-066): won, lost or drawn, the score and who it was against. Đấu lại plays the same level again; Rời sân
## (or Esc) goes back to the campus. A view only: FootballWiring listens.

signal rematch_requested
signal leave_requested

const HEADINGS := {0: "Thắng!", 1: "Thua", -1: "Hòa"}


func _ready() -> void:
	(%Rematch as Button).pressed.connect(rematch_requested.emit)
	(%Leave as Button).pressed.connect(leave_requested.emit)


## `summary` is FootballVersusScreen's: {winner, my_team, score, difficulty, level_name, opponent, seconds}.
func show_result(summary: Dictionary) -> void:
	var winner := int(summary.get("winner", -1))
	var outcome := -1 if winner < 0 else (0 if winner == int(summary.get("my_team", 0)) else 1)
	(%Heading as Label).text = HEADINGS[outcome]
	var score: Array = summary.get("score", [0, 0])
	(%Score as Label).text = "Bạn  %d  –  %d  %s" % [int(score[0]), int(score[1]), str(summary.get("opponent", ""))]
	(%Detail as Label).text = "Đấu máy · %s · %d giây" % [str(summary.get("level_name", "")), int(summary.get("seconds", 0))]


func focus_default() -> void:
	(%Rematch as Button).grab_focus()


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not event.is_echo() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		leave_requested.emit()
