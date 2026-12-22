class_name BadmintonModeMenu
extends VersusModeMenu
## Sân cầu lông: Vào trận of badminton (PD-074), the shared menu with Tập trả cầu (BadmintonDrillScreen) in its last row. A
## view only: BadmintonWiring listens to its signals.

signal drill_chosen


func _ready() -> void:
	super()
	(%Drill as Button).pressed.connect(drill_chosen.emit)
