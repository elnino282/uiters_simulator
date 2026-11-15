extends Control
## Preview-only glue for scenes/tests/gallery/online_preview.tscn (G2b): the room screen with sample data and the HUD
## room panel for a private room and for the shared room. The UI scenes hide themselves in _ready; they are shown here.
## G2c adds the HUD of Figma 57:76: the chat box with the Figma lines, the emote bar, the key hints, and four players
## (stand-in rects) with their name tags, one with a chat bubble. G3 adds the login screen (Figma 56:42) as a third
## screen, in its desktop development mode.

const PLAYERS := [
	["Minh Anh", Vector2(243, 236), Color("e3a77d"), "Ra sân bóng không?"],
	["Bạn", Vector2(313, 226), Color("f4f6fb"), ""],
	["Gia Huy", Vector2(408, 241), Color("9b6440"), ""],
	["Thu Trang", Vector2(513, 246), Color("b5524a"), ""],
]

@export var samples: Array[Control] = []
@export var room_screen: RoomScreen
@export var private_panel: RoomPanel
@export var shared_panel: RoomPanel
@export var chat_panel: ChatPanel
@export var players: Node2D
@export var login_screen: LoginScreen


func _ready() -> void:
	room_screen.open("Nguyễn Văn A")
	room_screen.set_room_info(12, PackedStringArray(["Minh Anh", "Gia Huy", "Thu Trang", "Lan"]))
	var code_input := room_screen.get_node("%CodeInput") as LineEdit
	code_input.text = "K7F2Q"
	code_input.text_changed.emit(code_input.text)
	room_screen.get_viewport().gui_release_focus()
	private_panel.show_room("K7F2QA", 8)
	shared_panel.show_room(RoomRules.PUBLIC_CODE, 12)
	# G3: the login screen as a development server shows it on desktop.
	login_screen.open(true, "", "Nguyễn Văn A", false)
	login_screen.get_viewport().gui_release_focus()
	chat_panel.add_message("Minh Anh", "ra sân bóng không?")
	chat_panel.add_message("Gia Huy", "đợi tui đánh xong bài này")
	chat_panel.add_system("Thu Trang đã vào phòng")
	for entry: Array in PLAYERS:
		var body := ColorRect.new()
		body.color = entry[2]
		body.position = (entry[1] as Vector2) + Vector2(-8, 0)
		body.size = Vector2(16, 24)
		players.add_child(body)
		var overhead := (load("res://scenes/ui/overhead_labels.tscn") as PackedScene).instantiate() as OverheadLabels
		overhead.position = entry[1]
		overhead.bubble_seconds = INF
		players.add_child(overhead)
		overhead.set_display_name(entry[0])
		if not (entry[3] as String).is_empty():
			overhead.say(entry[3])
