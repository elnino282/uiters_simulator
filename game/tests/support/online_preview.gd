extends Control
## Preview-only glue for scenes/tests/gallery/online_preview.tscn (G2b): the room screen with sample data and the HUD
## room panel for a private room and for the shared room. The UI scenes hide themselves in _ready; they are shown here.
## G2c adds the HUD of Figma 57:76: the chat box with the Figma lines, the emote bar, the key hints, and four players
## (paperdolls since G4) with their name tags, one with a chat bubble. G3 adds the login screen (Figma 56:42) as a third
## screen, in its desktop development mode. G4 adds the character creator (Figma 56:85) below the row; G5b adds the
## wardrobe (Figma 85:110) beside it, after the first quest (card, polo, cap worn). G6a adds the basketball screens:
## the court menu (Figma 61:49), a first-person Ném bóng round while aiming just after a Hoàn hảo (17:38), its pause
## (07b) and its result (59:146); G6b fills the menu and the result with a sample leaderboard from the server.

## Name, head-top point, look, chat bubble.
const PLAYERS := [
	["Minh Anh", Vector2(243, 236), '{"skin":"skin_light","hair_style":"ponytail","top":"tee","bottom":"kaki"}', "Ra sân bóng không?"],
	["Bạn", Vector2(313, 226), '{"skin":"skin_medium","hair_style":"short","top":"shirt","bottom":"jeans"}', ""],
	["Gia Huy", Vector2(408, 241), '{"skin":"skin_tan","hair_style":"side_part","top":"hoodie","bottom":"jeans"}', ""],
	["Thu Trang", Vector2(513, 246), '{"skin":"skin_light","hair_style":"long","hair_colour":"hair_dark_brown","top":"tee","bottom":"jeans"}', ""],
]

## G6b: a leaderboard as ServerScores sends it.
const BOARD := {"week": {"top": [{"rank": 1, "name": "Minh Anh", "score": 52, "mine": false}, {"rank": 2, "name": "Nguyễn Văn A", "score": 41, "mine": true}, {"rank": 3, "name": "Gia Huy", "score": 38, "mine": false}, {"rank": 4, "name": "Thu Trang", "score": 30, "mine": false}, {"rank": 5, "name": "Lan", "score": 24, "mine": false}], "own": {"rank": 2, "score": 41}}, "all": {"top": [{"rank": 1, "name": "Bảo Ngọc", "score": 66, "mine": false}], "own": {"rank": 4, "score": 41}}, "best": 41, "watching": 3}

@export var samples: Array[Control] = []
@export var room_screen: RoomScreen
@export var private_panel: RoomPanel
@export var shared_panel: RoomPanel
@export var chat_panel: ChatPanel
@export var players: Node2D
@export var login_screen: LoginScreen
@export var character_screen: CharacterScreen
@export var wardrobe_screen: WardrobeScreen
@export var shootout_screen: ShootoutScreen
@export var shootout_result: ShootoutResult
@export var shootout_pause: ShootoutScreen
@export var court_menu: CourtMenu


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
	login_screen.open(true, "", "", "Nguyễn Văn A", false)
	login_screen.get_viewport().gui_release_focus()
	# G4: the character creator (Figma 56:85), below the online row.
	character_screen.open("Nguyễn Văn A", &"major_se")
	character_screen.get_viewport().gui_release_focus()
	# G5b: the wardrobe after the first quest.
	var look := AvatarLook.from_json('{"top":"uit_polo","accessory":"freshman_cap","lanyard":true}', wardrobe_screen.catalog)
	var owned: Array[ItemDefinition] = [load("res://data/items/item_uit_shirt.tres"), load("res://data/items/item_freshman_cap.tres")]
	wardrobe_screen.open(look, "Nguyễn Văn A", &"major_se", true, owned)
	wardrobe_screen.get_viewport().gui_release_focus()
	# G6a: an Arcade round in progress, aiming from the top spot just after a Hoàn hảo; its pause; a result.
	shootout_screen.start(21)
	shootout_screen.set_process(false)
	var rules := shootout_screen.rules
	rules.makes = 12
	rules.attempts = 18
	rules.streak = 3
	rules.points = 31
	rules.time_left = 42.0
	rules.clock_started = true
	rules.spot_index = 2
	shootout_screen._hold(shootout_screen.params.spot_point(2))
	(shootout_screen.get_node("%AimHint") as AimHint).dismiss()
	shootout_screen.aiming = true
	shootout_screen.swipe = shootout_screen.camera.swipe_for_rim(shootout_screen.ball.position)
	shootout_screen._sync_aim()
	(shootout_screen.get_node("%Hud") as ShootoutHud).show_state(rules)
	var fx := shootout_screen.get_node("%ShotFx") as ShotFx
	fx.play(ShootoutRules.Grade.PERFECT, {"gained": 7, "extra": 2, "bonus": 2, "streak": 3}, shootout_screen.hoop_screen(), true)
	fx._process(0.2)
	fx.set_process(false)
	shootout_pause.start(21)
	shootout_pause.set_process(false)
	(shootout_pause.get_node("%AimHint") as AimHint).dismiss()
	shootout_pause.pause()
	shootout_result.show_summary({"makes": 18, "attempts": 26, "points": 41, "accuracy": 0.69, "best_streak": 6,
			"bonus_points": 8, "clean_makes": 7, "perfect_makes": 2}, true)
	shootout_result.show_online(true)
	shootout_result.show_saved({"saved": true, "new_record": true, "items": []})
	shootout_result.show_board(BOARD)
	court_menu.show_record(41)
	court_menu.show_online(true)
	court_menu.show_board(BOARD)
	shootout_result.get_viewport().gui_release_focus()
	chat_panel.add_message("Minh Anh", "ra sân bóng không?")
	chat_panel.add_message("Gia Huy", "đợi tui đánh xong bài này")
	chat_panel.add_system("Thu Trang đã vào phòng")
	for entry: Array in PLAYERS:
		var body := (load("res://scenes/characters/paperdoll.tscn") as PackedScene).instantiate() as Paperdoll
		body.position = (entry[1] as Vector2) + Vector2(0, Paperdoll.HEAD_TOP)
		players.add_child(body)
		body.apply(AvatarLook.from_json(entry[2], body.catalog))
		var overhead := (load("res://scenes/ui/overhead_labels.tscn") as PackedScene).instantiate() as OverheadLabels
		overhead.position = entry[1]
		overhead.bubble_seconds = INF
		players.add_child(overhead)
		overhead.set_display_name(entry[0])
		if not (entry[3] as String).is_empty():
			overhead.say(entry[3])
