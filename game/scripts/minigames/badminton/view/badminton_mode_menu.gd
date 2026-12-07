class_name BadmintonModeMenu
extends VersusModeMenu
## Sân cầu lông: the Kiểu đấu screen of badminton (PD-074). Over the shared one it adds Tập trả cầu (BadmintonDrillScreen),
## which the first-time card offers too. A view only: BadmintonWiring listens to its signals.

signal drill_chosen


func _ready() -> void:
	super()
	(%Drill as Button).pressed.connect(drill_chosen.emit)


func _accept_offer() -> void:
	drill_chosen.emit()
