class_name FootballModeMenu
extends VersusModeMenu
## Sân bóng đá: the Kiểu đấu screen of head football (PD-066). Over the shared one it adds Đá ngay, a match against the
## Dễ computer at once (the default button; "Chọn độ khó" keeps the way through the levels and the controls), and Thử
## một cú sút, which the first-time card offers too. A view only: FootballWiring listens to its signals.

signal play_now_chosen
signal first_shot_chosen


func _ready() -> void:
	super()
	(%PlayNow as Button).pressed.connect(play_now_chosen.emit)
	(%FirstShot as Button).pressed.connect(first_shot_chosen.emit)


func default_button() -> Button:
	return %PlayNow as Button


func _accept_offer() -> void:
	first_shot_chosen.emit()
