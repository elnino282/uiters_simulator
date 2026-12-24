class_name FootballModeMenu
extends VersusModeMenu
## Sân bóng đá: Vào trận of head football (PD-066), the shared menu with Thử một cú sút in its last row. A view only:
## FootballWiring listens to its signals.

signal first_shot_chosen


func _ready() -> void:
	super()
	(%FirstShot as Button).pressed.connect(first_shot_chosen.emit)
	(%Fives as Button).pressed.connect(mode_chosen.emit.bind(FivesRules.MODE))


func set_online_enabled(on: bool, others: int = 0, matches: bool = false) -> void:
	super(on, others, matches)
	%Fives.disabled = not on
	if on and matches and others == 0:
		%Line1.text = "Phòng vắng · Rủ bạn bằng mã"


func set_touch_enabled(on: bool) -> void:
	super(on)
	TouchUi.apply_min_height(%Fives, on)
