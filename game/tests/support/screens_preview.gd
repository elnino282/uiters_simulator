extends Control
## Preview-only glue for scenes/tests/gallery/screens_preview.tscn: three 640x360 screens side by side.
## Every sample is frozen (no process, input, focus or mouse), so the page is static, leaves the tree
## unpaused and never competes for the host page's focus. The focused look is drawn, not taken.

@export var samples: Array[Control] = []

@onready var _title: TitleScreen = $ScreenTitle/TitleScreen
@onready var _pause: PauseMenu = $ScreenPause/PauseMenu
@onready var _hud: QuestHud = $ScreenPause/QuestHud
@onready var _journal: JournalScreen = $ScreenJournal/JournalScreen


func _ready() -> void:
	for sample in samples:
		sample.process_mode = PROCESS_MODE_DISABLED
		sample.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
		sample.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
		sample.show()
	_hud.show()
	(_title.get_node("%Start") as UiMenuButton).focus_look = true
	(_pause.get_node("%Resume") as UiMenuButton).focus_look = true
	_journal.set_progress(40)
	_journal.set_entry(0, 0, "Mục đã xong", true)
