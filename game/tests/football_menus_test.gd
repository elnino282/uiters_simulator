extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/football_menus_test.gd
## PD-066: the head-football screens share the basketball versus frame (inherited scenes): every one fills the
## 640x360 screen, keeps its panels in the safe margin on whole pixels, fits its text and says the football copy;
## the backdrop is the pitch, not the basketball court. The result reads the football statistics and knows a draw.

const DIR := "res://scenes/minigames/head_football/"
const SCREEN := Rect2(0, 0, 640, 360)
const SAFE := Rect2(8, 8, 624, 344)
const BIG := [&"OnlineHeading"]
const BOLD := [&"OnlineTitle", &"OnlineOnDark"]
const MODE_TEXT := {
	"TitleFrame/Heading": "Sân bóng đá",
	"Npc1v1Card/Rows/Head/Title": "Đấu máy 1v1",
	"Npc1v1Card/Rows/Line1": "Trận 60 giây · không tính Elo",
	"Npc1v1Card/Rows/PlayNow": "Đá ngay · máy Dễ",
	"Npc1v1Card/Rows/Npc1v1": "Chọn độ khó",
	"TutorialCard/Row/FirstShot": "Thử một cú sút",
	"Friend1v1Card/Rows/Head/Title": "Bạn bè 1v1",
	"TutorialCard/Row/Text/Line1": "2 chương · 8 bài ngắn",
}
const DIFFICULTY_TEXT := {
	"TitleFrame/Heading": "Đấu máy 1v1",
	"LevelPanel/Rows/Easy/Row/Text": "Máy phản ứng chậm, hay sút hụt",
	"LevelPanel/Rows/Normal/Row/Text": "Đoán điểm rơi, biết chọn cú sút",
	"LevelPanel/Rows/Hard/Row/Text": "Phản ứng nhanh, hay đánh đầu, móc bóng",
	"RulesPanel/Rows/Rule1": "· Nhìn ngang · 1 đấu 1 · 2 khung thành",
	"RulesPanel/Rows/Rule2": "· Trận 60 giây · bằng điểm là hòa",
	"RulesPanel/Rows/Rule3": "· Bóng qua hết vạch, dưới xà là bàn",
	"RulesPanel/Rows/Rule4": "· Mỗi bên một Siêu sút (I)",
	"RulesPanel/Rows/Rule5": "· Không phạm lỗi · không tính Elo",
}
## The controls: each row's keys and what they do.
const HOW_TO_ROWS := {
	"Panel/Rows/Columns/Left/Run": [["A", "D"], "Chạy"],
	"Panel/Rows/Columns/Left/Jump": [["W"], "Nhảy · Đánh đầu"],
	"Panel/Rows/Columns/Left/Shoot": [["S"], "Sút · Vô-lê · Hất bổng"],
	"Panel/Rows/Columns/Right/Steal": [["I"], "Siêu sút (1 lần)"],
	"Panel/Rows/Columns/Right/Dash": [["W", "S"], "Nhảy rồi sút: móc bóng"],
	"Panel/Rows/Columns/Right/Super": [["Esc"], "Tạm dừng"],
}
const RESULT_ROWS := {"Points": "Bàn thắng", "OwnGoals": "Phản lưới", "Shots": "Sút trúng / sút", "Threes": "Đánh đầu", "Dunks": "Vô-lê · móc bóng",
		"Supers": "Siêu sút", "Steals": "Cứu thua", "Blocks": "Đệm bóng"}


func run_tests() -> void:
	await _test_mode_menu()
	await _test_difficulty()
	await _test_how_to()
	await _test_result()
	await _test_tutorial_menu()
	check(true, "Ran to the end")


func _open(scene: String, figma: bool = true) -> Control:
	var screen := (load(DIR + scene + ".tscn") as PackedScene).instantiate() as Control
	root.add_child(screen)
	await ticks(2)
	check_eq(screen.size, SCREEN.size, "%s fills the 640x360 screen" % screen.name)
	var meta := str(screen.get_meta(&"figma", ""))
	check(meta.begins_with("x5P1rmDvcDGn8Jp3A7Yxiz ") if figma else meta.begins_with("No frame yet"), "%s names its Figma node" % screen.name)
	return screen


func _close(screen: Control) -> void:
	screen.queue_free()
	await ticks(1)


func _focused() -> Control:
	return root.gui_get_focus_owner()


## A real left click in the middle of `control`.
func _click(control: Control) -> void:
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = control.get_global_rect().get_center()
		root.push_input(click, true)
		await ticks(1)


func _fits(control: Control) -> bool:
	var font := control.get_theme_font(&"font")
	var size := control.get_theme_font_size(&"font_size")
	var room := control.size.x - control.get_theme_stylebox(&"normal").get_minimum_size().x
	return font.get_string_size(control.get("text"), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= room + 0.5


## Copy, inside the screen (panels in the safe margin, on whole pixels) and fitting text of a screen.
func _check_screen(screen: Control, copy: Dictionary, label: String) -> void:
	for path: String in copy:
		check_eq(screen.get_node(path).get("text"), copy[path], "%s copy: %s" % [label, path])
	for node in screen.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree():
			continue
		var rect := control.get_global_rect()
		check(SCREEN.encloses(rect), "%s: %s stays inside the screen (%s)" % [label, screen.get_path_to(node), rect])
		if control is PanelContainer:
			check(SAFE.encloses(rect) and rect.position == rect.position.round() and rect.size == rect.size.round(),
					"%s: %s stays in the safe margin on whole pixels (%s)" % [label, screen.get_path_to(node), rect])
		if not (control is Label or control is Button) or str(control.get("text")).is_empty():
			continue
		if control is Label and (control as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
			var around := (control.get_parent() as Control).get_global_rect()
			check(around.grow(0.5).encloses(rect), "%s wrapped text stays in its panel: %s" % [label, node.name])
		elif control is Label and (control as Label).clip_text:
			check(text_width(control.get("text"), control.theme_type_variation in BOLD) <= control.size.x + 0.5,
					"%s text is not clipped: %s '%s'" % [label, node.name, control.get("text")])
		else:
			check(_fits(control), "%s text fits: %s '%s'" % [label, node.name, control.get("text")])


func _check_backdrop(screen: Control) -> void:
	var back := screen.get_node("CourtBack")
	check(back is FootballPitchView and (back as FootballPitchView).standalone and not (screen.get_node("CourtFront") as CanvasItem).visible,
			"%s stands on the pitch, not the basketball court" % screen.name)


func _test_mode_menu() -> void:
	var menu := await _open("football_mode_menu", false) as FootballModeMenu
	menu.set_online_enabled(false)
	await ticks(1)
	_check_screen(menu, MODE_TEXT, "Kiểu đấu")
	_check_backdrop(menu)
	check((menu.get_node("%Friend1v1") as Button).disabled and (menu.get_node("%Friend1v1Soon") as Control).visible,
			"Bạn bè 1v1 is locked as Sắp có")
	var chosen := record(menu.mode_chosen)
	var now := record(menu.play_now_chosen)
	var shot := record(menu.first_shot_chosen)
	var lessons := record(menu.tutorial_chosen)
	menu.focus_default()
	check(_focused() == menu.get_node("%PlayNow"), "Đá ngay has the focus")
	await _click(menu.get_node("%PlayNow"))
	check(now.size() == 1 and chosen.is_empty(), "Đá ngay is chosen by a click")
	await _click(menu.get_node("Npc1v1Card/Rows/Line1"))
	check(now.size() == 2 and chosen.is_empty(), "A tap on the card is Đá ngay too")
	await _click(menu.get_node("%Npc1v1"))
	check(chosen.size() == 1 and chosen[0][0] == &"npc_1v1" and now.size() == 2, "Chọn độ khó keeps the way through the levels")
	await _click(menu.get_node("%FirstShot"))
	check(shot.size() == 1 and lessons.is_empty(), "Thử một cú sút is chosen by a click, and is not Học chơi")
	await _click(menu.get_node("%Tutorial"))
	check(shot.size() == 1 and lessons.size() == 1, "Học chơi still opens the lessons")
	menu.show_offer()
	await ticks(1)
	_check_screen(menu, {"Offer/Center/Card/Rows/Title": "Lần đầu chơi bóng đá?", "%OfferYes": "Thử một cú sút"}, "Câu hỏi lần đầu")
	await _click(menu.get_node("%OfferYes"))
	check(shot.size() == 2 and lessons.size() == 1, "The first-time card offers Thử một cú sút")
	await _close(menu)


func _test_difficulty() -> void:
	var page := await _open("football_difficulty", false) as VersusDifficulty
	_check_screen(page, DIFFICULTY_TEXT, "Độ khó")
	_check_backdrop(page)
	var chosen := record(page.difficulty_chosen)
	await _click(page.get_node("%Hard"))
	await _click(page.get_node("%Start"))
	check(chosen.size() == 1 and chosen[0][0] == &"hard", "Khó then Bắt đầu trận chooses it")
	await _close(page)


func _test_how_to() -> void:
	var page := await _open("football_how_to", false) as VersusHowTo
	page.setup(true)
	await ticks(1)
	var copy := {}
	for row: String in HOW_TO_ROWS:
		copy[row + "/Row/Name"] = HOW_TO_ROWS[row][1]
	_check_screen(page, copy, "Cách chơi")
	_check_backdrop(page)
	for row: String in HOW_TO_ROWS:
		var keys := PackedStringArray()
		for cap in (page.get_node(row + "/Row/Keys") as Node).get_children():
			keys.append((cap as KeyCap).text)
		check(keys == PackedStringArray(HOW_TO_ROWS[row][0]), "Cách chơi keys of %s: %s" % [row.get_file(), keys])
	for tip in 6:
		var text := (page.get_node("Panel/Rows/Tips/Tip%d/Text" % (tip + 1)) as Label).text
		check(not text.contains("ném") and not text.contains("J "), "Tip %d is about football: %s" % [tip + 1, text])
	await _close(page)


func _test_result() -> void:
	var result := await _open("football_result", false) as VersusResult
	var stats := {"shots": 7, "on_target": 4, "headers": 2, "volleys": 1, "supers": 1, "saves": 3, "traps": 2, "own_goals": 1}
	var theirs := {"shots": 5, "on_target": 2, "headers": 1, "volleys": 0, "supers": 0, "saves": 1, "traps": 0, "own_goals": 0}
	result.show_result({"winner": 0, "my_team": 0, "score": [3, 1], "stats": stats, "opponent_stats": theirs,
			"opponent": "Minh Anh", "rated": false})
	await ticks(1)
	var copy := {"Center/Card/Columns/Left/ScoreRow/Heading": "Thắng!", "Center/Card/Columns/Left/ScoreRow/RedChip": "XANH",
			"Center/Card/Columns/Left/ScoreRow/GreenChip": "TRẮNG", "Center/Card/Columns/Left/Unrated": "Đấu máy không tính Elo"}
	for row: String in RESULT_ROWS:
		copy["Center/Card/Columns/Left/Table/TableRows/%s/Cells/Name" % row] = RESULT_ROWS[row]
	_check_screen(result, copy, "Kết quả")
	check(not result.stat_keys.has(""), "No empty stat key: the Web export drops an override that starts with one")
	for path in ["res://scenes/minigames/head_football/football_result.tscn", "res://scenes/minigames/badminton/badminton_result.tscn"]:
		var state := (load(path) as PackedScene).get_state()
		var packed := []
		for i in state.get_node_property_count(0):
			if typeof(state.get_node_property_value(0, i)) == TYPE_PACKED_STRING_ARRAY:
				packed.append(state.get_node_property_name(0, i))
		check(packed.is_empty(), "%s keeps its lists as Array[String] (the Web export dropped PackedStringArray overrides): %s"
				% [path.get_file(), packed])
	var table := result.get_node("Center/Card/Columns/Left/Table/TableRows") as Control
	check(table.get_child(1).name == &"Points" and table.get_child(2).name == &"OwnGoals",
			"Phản lưới sits right under Bàn thắng")
	_check_backdrop(result)
	var mine := ["3", "1", "4/7", "2", "1", "1", "3", "2"]
	var other := ["1", "0", "2/5", "1", "0", "0", "1", "0"]
	var rows := RESULT_ROWS.keys()
	for i in rows.size():
		check_eq((result.get_node("%%%sValue" % rows[i]) as Label).text, mine[i], "Bạn: %s" % RESULT_ROWS[rows[i]])
		check_eq((result.get_node("%%%sTheirs" % rows[i]) as Label).text, other[i], "Đối thủ: %s" % RESULT_ROWS[rows[i]])
	result.show_result({"winner": -1, "my_team": 0, "score": [2, 2], "stats": stats, "opponent_stats": theirs, "rated": false})
	check_eq((result.get_node("%Heading") as Label).text, "Hòa!", "A drawn match says Hòa!")
	await _close(result)


func _test_tutorial_menu() -> void:
	var menu := await _open("football_tutorial_menu", false) as VersusTutorialMenu
	_check_screen(menu, {"%Name0": "Cơ bản", "%Name1": "Nâng cao", "%Blurb0": "4 bài · Sút, hất bổng, đánh đầu, đệm bóng"},
			"Chọn chương")
	_check_backdrop(menu)
	check(not (menu.get_node("Card2") as Control).visible, "Only the two football chapters show")
	await _close(menu)
