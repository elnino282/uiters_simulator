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


func set_online_enabled(on: bool) -> void:
	super(on)
	($Friend1v1Card/Rows/Head/Chip as Control).visible = on
	if not on:
		(%Friend1v1 as Button).tooltip_text = "Vào phòng để đấu với bạn"


func enable_matches(basketball: bool) -> void:
	super(basketball)
	var tutorial := ($TutorialCard as Control).get_rect()
	var gap := tutorial.position.y - ($Npc1v1Card as Control).get_rect().end.y
	($Matches as Button).position = Vector2(tutorial.position.x, tutorial.end.y + gap)
