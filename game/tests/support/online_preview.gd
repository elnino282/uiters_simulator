extends Control
## Preview-only glue for scenes/tests/gallery/online_preview.tscn (G2b): the room screen with sample data and the HUD
## room panel for a private room and for the shared room. The UI scenes hide themselves in _ready; they are shown here.

@export var samples: Array[Control] = []
@export var room_screen: RoomScreen
@export var private_panel: RoomPanel
@export var shared_panel: RoomPanel


func _ready() -> void:
	room_screen.open("Nguyễn Văn A")
	room_screen.set_room_info(12, PackedStringArray(["Minh Anh", "Gia Huy", "Thu Trang", "Lan"]))
	var code_input := room_screen.get_node("%CodeInput") as LineEdit
	code_input.text = "K7F2Q"
	code_input.text_changed.emit(code_input.text)
	room_screen.get_viewport().gui_release_focus()
	private_panel.show_room("K7F2QA", 8)
	shared_panel.show_room(RoomRules.PUBLIC_CODE, 12)
