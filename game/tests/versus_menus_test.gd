extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/versus_menus_test.gd
## G8: the view-only screens of Đối kháng, each alone under the root at 640x360 (copy of the v2 frames, G8R). Vào trận
## (PX-12): one press on Chơi ngay plays at the level lit, the levels say what was reached there, Chơi với người is off
## outside a room and lit only when someone else is in it. Cách chơi (109:522): the six actions, their keys and the
## rules, to read only. Tạm dừng
## (64:81): hidden at first, the online line only online, Cài đặt locked, Esc left to the match screen. Kết quả
## (109:642): win and loss, the score, the player's and the opponent's statistics side by side (with Úp rổ and Siêu
## ném), unrated (one line, no Elo side) and rated (the Elo change and the top five).
## Every screen: the Figma copy verbatim, inside the screen on whole pixels, text that fits, Esc and focus.

const DIR := "res://scenes/minigames/basketball/"
const SCREEN := Rect2(0, 0, 640, 360)
const TEST_SETTINGS := "user://test_versus_menus_settings.cfg"
const SAFE := Rect2(8, 8, 624, 344)
const MODE_TEXT := {
	"BackPanel/Row/EscKey": "Esc", "BackPanel/Row/BackLabel": "Quay lại", "TitleFrame/Heading": "Đối kháng",
	"Cards/Npc1v1Card/Rows/Head/Title": "Đấu với máy", "Cards/Npc1v1Card/Rows/Head/Chip/ChipLabel": "60 giây",
	"%Easy": "Dễ", "%Normal": "Vừa", "%Hard": "Khó", "Cards/Npc1v1Card/Rows/Line1": "NPC phản ứng chậm, ít cướp bóng",
	"%Npc1v1": "Chơi ngay · máy Dễ",
	"Cards/Friend1v1Card/Row/Text/Title": "Chơi với người", "%Line1": VersusModeMenu.OFFLINE_LINE, "%Friend1v1": "Đấu tại chỗ",
	"Cards/TutorialCard/Row/Line1": "3 chương · 12 bài ngắn", "%Tutorial": "Học chơi",
}
const CHAPTERS_TEXT := {
	"BackPanel/Row/EscKey": "Esc", "BackPanel/Row/BackLabel": "Quay lại", "TitleFrame/Heading": "Học chơi",
	"%Title0": "Chương 1", "%Name0": "Cơ bản", "%Blurb0": "5 bài · Chạy, lướt, ném và úp rổ", "%Start0": "Học lại",
	"%Title1": "Chương 2", "%Name1": "Phòng thủ", "%Blurb1": "3 bài · Cướp, chặn ném và đứng chắn", "%Start1": "Bắt đầu",
	"%Title2": "Chương 3", "%Name2": "Khắc chế & Siêu", "%Blurb2": "4 bài · Phản đòn và Siêu ném", "%Start2": "Bắt đầu",
	"Card0/Rows/Head/Done0/DoneLabel": "Đã xong",
	"NotePanel/Note": "Mỗi bài: xem máy làm mẫu rồi tự làm theo · Esc: tạm dừng, xem lại hoặc bỏ qua bài",
}
const LESSON_PAUSE_TEXT := {
	"Center/Card/Rows/Title": "Tạm dừng", "%Resume": "Tiếp tục", "%Replay": "Xem mẫu lại", "%Skip": "Bỏ qua bài",
	"%Chapters": "Chọn chương", "%Leave": "Thoát",
}
## Each action of Cách chơi (v2): its row, its keys ("/" between alternatives) and its line.
const HOW_TO_ACTIONS := [
	["Left/Run", ["A", "D"], "Chạy"],
	["Left/Jump", ["W"], "Nhảy"],
	["Left/Shoot", ["J"], "Ném · Cướp"],
	["Right/Steal", ["S"], "Giả · Thủ"],
	["Right/Dash", ["Shift"], "Lướt"],
	["Right/Super", ["I"], "Siêu ném"],
]
const HOW_TO_TEXT := {
	"BackPanel/Row/EscKey": "Esc", "BackPanel/Row/BackLabel": "Quay lại", "TitleFrame/Heading": "Cách chơi",
	"Panel/Rows/Rules": "Trận 60 giây, hòa thì hiệp phụ 15 giây · 2 điểm trong vạch, 3 điểm ngoài vạch, úp rổ 2 · Đầy năng lượng: Siêu ném",
}
const PAUSE_TEXT := {
	"Center/Card/Rows/Title": "Tạm dừng", "%Resume": "Tiếp tục", "%HowTo": "Cách chơi", "%Settings": "Cài đặt",
	"%Leave": "Rời trận (xử thua)", "%OnlineNote": "Trận online vẫn đang chạy",
}
const RESULT_LEFT := "Center/Card/Columns/Left/"
const RESULT_TEXT := {
	RESULT_LEFT + "ScoreRow/RedChip": "ĐỎ", RESULT_LEFT + "ScoreRow/GreenChip": "XANH LÁ",
	RESULT_LEFT + "Table/TableRows/Header/Cells/Mine": "Bạn", RESULT_LEFT + "Table/TableRows/Points/Cells/Name": "Điểm",
	RESULT_LEFT + "Table/TableRows/Shots/Cells/Name": "Ném vào / ném", RESULT_LEFT + "Table/TableRows/Threes/Cells/Name": "Ném 3 điểm",
	RESULT_LEFT + "Table/TableRows/Dunks/Cells/Name": "Úp rổ", RESULT_LEFT + "Table/TableRows/Supers/Cells/Name": "Siêu ném",
	RESULT_LEFT + "Table/TableRows/Steals/Cells/Name": "Cướp", RESULT_LEFT + "Table/TableRows/Blocks/Cells/Name": "Chặn",
	"%Unrated": "Đấu NPC không tính Elo", "%Rematch": "Đấu lại", "%Leave": "Rời sân",
	"%EloColumn/EloBox/EloRows/EloTitle": "Elo đối kháng", "%EloColumn/BoardTitle": "Bảng xếp hạng Elo",
}
const STATS := {"shots": 8, "makes": 5, "threes": 1, "dunks": 2, "steals": 3, "blocks": 4, "supers": 1}
const OPPONENT_STATS := {"shots": 10, "makes": 4, "threes": 0, "dunks": 1, "steals": 1, "blocks": 2, "supers": 2}
const STAT_VALUES := ["%PointsValue", "%ShotsValue", "%ThreesValue", "%DunksValue", "%SupersValue", "%StealsValue", "%BlocksValue"]
const STAT_THEIRS := ["%PointsTheirs", "%ShotsTheirs", "%ThreesTheirs", "%DunksTheirs", "%SupersTheirs", "%StealsTheirs", "%BlocksTheirs"]
## The Elo leaderboard of Figma 64:161.
const BOARD := {"top": [
	{"rank": 1, "name": "Khánh Linh · KHMT", "score": 1612}, {"rank": 2, "name": "Đức Trí · ATTT", "score": 1540},
	{"rank": 3, "name": "Bảo Ngọc · HTTT", "score": 1497}, {"rank": 4, "name": "Quốc Huy · KTPM", "score": 1466},
	{"rank": 5, "name": "Thu Hà · MMT", "score": 1430}], "own": {"rank": 37, "score": 1258}}
const BIG := [&"OnlineHeading"]
const BOLD := [&"OnlineTitle", &"OnlineOnDark"]


func run_tests() -> void:
	await _test_mode_menu()
	await _test_how_to()
	await _test_pause()
	await _test_result()
	await _test_tutorial_screens()
	await _test_lobby_confirm()
	check(true, "Ran to the end")


## `figma` false: a screen with no Figma frame yet (it says so in its metadata).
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


func _test_mode_menu() -> void:
	var menu := await _open("versus_mode_menu") as VersusModeMenu
	_check_screen(menu, MODE_TEXT, "Vào trận")
	var chosen := record(menu.mode_chosen)
	var backs := record(menu.back_requested)
	menu.focus_default()
	check(_focused() == menu.get_node("%Npc1v1"), "Vào trận: focus starts on Chơi ngay")
	await tap_action(&"ui_accept")
	check_eq(chosen, [[&"npc_1v1"]], "Vào trận: Enter plays the computer at once")
	await _click(menu.get_node("%Npc1v1"))
	check_eq(chosen.size(), 2, "Vào trận: so does a click")
	check_eq(menu.level(), &"easy", "Vào trận: Dễ is lit at first")
	for level: Array in [[&"hard", "%Hard", "Khó"], [&"normal", "%Normal", "Vừa"], [&"easy", "%Easy", "Dễ"]]:
		await _click(menu.get_node(level[1]))
		check_eq(menu.level(), level[0], "Vào trận: a click picks %s" % level[2])
		check_eq(_text(menu, "%Npc1v1"), "Chơi ngay · máy " + level[2], "Vào trận: Chơi ngay names the level")
		check_eq(_text(menu, "Cards/Npc1v1Card/Rows/Line1"), menu.level_lines[MatchEntry.LEVELS.find(level[0])], "Vào trận: the line tells how it plays")
		_check_screen(menu, {}, "Vào trận at " + level[2])
	await _click(menu.get_node("%Easy"))
	check(menu.level() == &"easy" and chosen.size() == 2, "Vào trận: a second click keeps the level, and picking one starts nothing")
	await _test_levels(menu)
	await _test_people(menu, chosen)
	await tap_action(&"pause")
	check_eq(backs.size(), 1, "Vào trận: Esc goes back")
	await _click(menu.get_node("%Back"))
	check_eq(backs.size(), 2, "Vào trận: Quay lại goes back")
	var learn := record(menu.tutorial_chosen)
	await _click(menu.get_node("%Tutorial"))
	check_eq(learn.size(), 1, "Vào trận: Học chơi opens the lessons (G8T-5)")
	# Thử 30 giây is basketball's: football and badminton use this menu too.
	var quick := record(menu.quick_chosen)
	check(not (menu.get_node("%Quick") as Control).visible, "Vào trận: no Thử 30 giây until it is asked for")
	menu.enable_quick()
	await ticks(2)
	_check_screen(menu, {}, "Vào trận with Thử 30 giây")
	await _click(menu.get_node("%Quick"))
	check_eq(quick.size(), 1, "Vào trận: Thử 30 giây")
	menu.hide()
	await tap_action(&"pause")
	check_eq(backs.size(), 2, "Vào trận: hidden, Esc is not taken")
	await _close(menu)


## The level played last is lit, and each level says what the player reached there on this device.
func _test_levels(menu: VersusModeMenu) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var settings := LocalSettings.new(TEST_SETTINGS)
	menu.show_levels(settings, "basketball")
	check(menu.level() == &"easy" and _text(menu, "%Easy") == "Dễ", "Nothing played yet: Dễ, with no mark")
	MatchEntry.remember(settings, "basketball", &"normal")
	MatchEntry.keep_marks(settings, "basketball", {"winner": 0, "my_team": 0, "difficulty": "easy"})
	MatchEntry.keep_marks(settings, "basketball", {"winner": 1, "my_team": 0, "difficulty": "normal"})
	menu.show_levels(settings, "basketball")
	await ticks(1)
	check_eq(menu.level(), &"normal", "The level played last is lit")
	check_eq([_text(menu, "%Easy"), _text(menu, "%Normal"), _text(menu, "%Hard")], ["Dễ · 1/3 sao", "Vừa", "Khó"], "A level beaten has its first star; a lost match does not count")
	MatchEntry.keep_marks(settings, "basketball", {"winner": 0, "my_team": 0, "difficulty": "easy", "stats": {"blocks": 2}})
	menu.show_levels(settings, "basketball")
	(menu.get_node("%Easy") as Button).button_pressed = true
	check_eq(_text(menu, "%Easy"), "Dễ · 2/3 sao", "Another win adds its own star")
	check_eq([_text(menu, "%Ask1"), _text(menu, "%Ask2"), _text(menu, "%Ask3")], ["Thắng", "Ném vào từ 50%", "Một cú chặn"], "What the stars ask is said before the match")
	check_eq([1, 2, 3].map(func(i: int) -> bool: return (menu.get_node("%%Star%d" % i) as UiCheckMark).checked), [true, false, true], "with the held ones ticked")
	settings.set_value("basketball", MatchEntry.LEVEL_KEY, "brutal")
	check_eq(MatchEntry.last_level(settings, "basketball"), &"easy", "A level nobody knows counts as Dễ")
	_check_screen(menu, {}, "Vào trận with marks")
	menu.show_levels(null, "basketball")
	check(menu.level() == &"easy" and _text(menu, "%Easy") == "Dễ", "Without settings nothing is remembered")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


func _test_people(menu: VersusModeMenu, chosen: Array) -> void:
	var here := menu.get_node("%Friend1v1") as Button
	var by_code := menu.get_node("%Matches") as Button
	var asked := record(menu.matches_requested)
	var before := chosen.size()
	check(here.disabled and not by_code.visible, "Out of a room there is nobody to play")
	await _click(here)
	check_eq(chosen.size(), before, "and a click chooses nothing")
	menu.set_online_enabled(true, 0, true)
	await ticks(2)
	check(not here.disabled and here.theme_type_variation == &"OnlineButton" and _text(menu, "%Line1") == VersusModeMenu.ALONE_LINE,
			"Alone in the room: both ways are open, neither is lit, and the line says why")
	_check_screen(menu, {}, "Vào trận alone in a room")
	await _click(by_code)
	check_eq(asked.size(), 1, "Mã, link, xếp hạng asks for the matches")
	menu.set_online_enabled(true, 3, true)
	await ticks(2)
	check(here.theme_type_variation == &"OnlinePrimary" and _text(menu, "%Line1") == "3 người khác đang ở trong phòng", "With others there Đấu tại chỗ is lit")
	_check_screen(menu, {}, "Vào trận with others in the room")
	await _click(here)
	check_eq(chosen.back(), [&"friend_1v1"], "Đấu tại chỗ chooses the match with people")
	menu.set_online_enabled(false)
	check(here.disabled and not by_code.visible, "Out of the room both are off again")


func _test_how_to() -> void:
	var screen := await _open("versus_how_to") as VersusHowTo
	var copy := HOW_TO_TEXT.duplicate()
	for action: Array in HOW_TO_ACTIONS:
		var row := "Panel/Rows/Columns/%s/Row/" % action[0]
		copy[row + "Name"] = action[2]
		var keys := PackedStringArray()
		for key in screen.get_node(row + "Keys").get_children():
			keys.append(key.get("text"))
		check_eq(keys, PackedStringArray(action[1]), "Cách chơi: keys of %s" % action[2])
	check_eq(copy.size(), HOW_TO_TEXT.size() + 6, "Cách chơi lists six actions")
	check(not screen.has_node("Panel/Rows/Tips"), "Cách chơi: the buttons and what they do, no tips under them")
	check(not screen.has_node("Panel/Rows/Columns/Right/Pass") and not screen.has_node("Panel/Rows/Columns/Right/Block"), "Cách chơi: no pass and no L block row (PD-059)")
	_check_screen(screen, copy, "Cách chơi")
	check(not screen.has_node("%Start"), "Cách chơi is read only: no match waits for it")
	var backs := record(screen.back_requested)
	await _check_one_scheme(screen, "Cách chơi")
	await tap_action(&"pause")
	await _click(screen.get_node("%Back"))
	check_eq(backs.size(), 2, "Cách chơi: Quay lại and Esc go back")
	await _close(screen)


## The page shows the controls of the device in use only (owner, 2026-12-02): no PC/Android tabs; the keys on a PC,
## the touch buttons on touch, and back to PC when touch goes off.
func _check_one_scheme(screen: VersusHowTo, what: String) -> void:
	var keys := screen.get_node("Panel/Rows/Columns") as Control
	var touch := screen.get_node("%AndroidColumns") as Control
	check(not screen.has_node("Panel/Rows/Tabs") and not screen.has_node("%PcTab") and not screen.has_node("%AndroidTab"), "%s: no PC/Android tabs" % what)
	check(keys.visible and not touch.visible and not (screen.get_node("%TouchSoon") as Control).visible, "%s on a PC: the keys only" % what)
	screen.set_touch_enabled(true)
	await ticks(1)
	check(touch.visible and not keys.visible, "%s on touch: the touch buttons only" % what)
	for label in touch.find_children("*", "Label", true, false):
		var line := (label as Label).text
		check(_keyboard_keys(line).is_empty(), "%s on touch: %s names no key (%s)" % [what, label.name, ", ".join(_keyboard_keys(line))])
	var paper := (screen.get_node("Panel") as Control).get_global_rect()
	check(paper.position.y >= 0.0 and paper.end.y <= 360.0, "%s on touch: the paper stays on the screen (%s)" % [what, paper])
	screen.set_touch_enabled(false)
	await ticks(1)
	check(keys.visible and not touch.visible, "%s: touch off brings the keys back" % what)


## Keyboard keys a line names as words of their own.
static func _keyboard_keys(line: String) -> PackedStringArray:
	var found := PackedStringArray()
	for word in line.replace("·", " ").replace(":", " ").replace("+", " ").replace("(", " ").replace(")", " ").split(" ", false):
		if word in ["J", "S", "I", "W", "A", "D", "K", "L", "Shift", "Space", "Esc"]:
			found.append(word)
	return found

func _test_pause() -> void:
	var pause := await _open("versus_pause") as VersusPause
	check(not pause.visible, "Tạm dừng starts hidden")
	var resumes := record(pause.resume_requested)
	var how_tos := record(pause.how_to_requested)
	var leaves := record(pause.leave_requested)
	var settings_asked := record(pause.settings_requested)
	var note := pause.get_node("%OnlineNote") as Label
	pause.open(true, false)
	await ticks(2)
	check(pause.visible and note.visible, "Tạm dừng online: shown with the online line")
	check(_focused() == null, "Tạm dừng: open without focus takes no focus")
	_check_screen(pause, PAUSE_TEXT, "Tạm dừng online")
	var online_card := (pause.get_node("Center/Card") as Control).get_global_rect()
	pause.close()
	check(not pause.visible, "Tạm dừng: close hides it")
	pause.open(false)
	await ticks(2)
	check(pause.visible and not note.visible, "Tạm dừng offline: no online line")
	check_eq((pause.get_node("%Leave") as Button).text, "Rời trận", "Tạm dừng offline: Rời trận costs nothing and says nothing")
	check(_focused() == pause.get_node("%Resume"), "Tạm dừng: focus starts on Tiếp tục")
	_check_screen(pause, {}, "Tạm dừng offline")
	var card := (pause.get_node("Center/Card") as Control).get_global_rect()
	check(card.size.y < online_card.size.y and is_equal_approx(card.get_center().x, 320.0) and absf(card.get_center().y - 180.0) <= 0.5,
			"Tạm dừng offline: the card shrinks and stays in the middle (%s)" % card)
	var settings := pause.get_node("%Settings") as Button
	check(not settings.disabled and settings.tooltip_text.is_empty(), "Tạm dừng: Cài đặt is no longer locked (MENU-02)")
	await _click(settings)
	check_eq([resumes.size(), how_tos.size(), leaves.size(), settings_asked.size()], [0, 0, 0, 1],
			"Tạm dừng: a click on Cài đặt asks for the settings once, and nothing else")
	check(pause.visible, "Tạm dừng stays open under the settings")
	(pause.get_node("%Resume") as Button).grab_focus()
	await tap_action(&"ui_accept")
	check_eq(resumes.size(), 1, "Tạm dừng: Enter resumes")
	await _click(pause.get_node("%HowTo"))
	await _click(pause.get_node("%Leave"))
	check_eq([resumes.size(), how_tos.size(), leaves.size(), settings_asked.size()], [1, 1, 1, 1],
			"Tạm dừng: Cách chơi and Rời trận ask once each")
	await tap_action(&"pause")
	check(pause.visible and [resumes.size(), how_tos.size(), leaves.size()] == [1, 1, 1], "Tạm dừng leaves Esc to the match screen")
	await _close(pause)


func _summary(winner: int, my_team: int, score: Array, rated: bool) -> Dictionary:
	return {"winner": winner, "my_team": my_team, "score": score, "mode": "npc_1v1", "difficulty": "normal",
			"seconds": 185, "stats": STATS, "opponent_stats": OPPONENT_STATS, "opponent": "Gia Huy", "rated": rated}


func _text(screen: Node, path: String) -> String:
	return str(screen.get_node(path).get("text"))


func _check_result_buttons(result: VersusResult) -> void:
	var card := (result.get_node("Center/Card") as Control).get_global_rect()
	var columns := (result.get_node("Center/Card/Columns") as Control).get_global_rect()
	var rematch := (result.get_node("%Rematch") as Button).get_global_rect()
	var leave := (result.get_node("%Leave") as Button).get_global_rect()
	check(rematch.position.x == card.position.x and rematch.end.y == card.end.y, "Đấu lại sits at the bottom left")
	check_eq(leave.end, card.end, "Rời sân sits at the bottom right")
	check(rematch.position.y == leave.position.y and rematch.position.y > columns.end.y and rematch.end.x < leave.position.x,
			"The two actions share a row below the stats and any Elo board")


func _test_result() -> void:
	var result := await _open("versus_result") as VersusResult
	var rematches := record(result.rematch_requested)
	var leaves := record(result.leave_requested)
	var heading := result.get_node("%Heading") as Label
	var elo := result.get_node("%EloColumn") as Control
	var unrated := result.get_node("%Unrated") as Label
	for chip: Array in [["ScoreRow/RedChip", "914b4b"], ["ScoreRow/GreenChip", "365b3d"]]:
		var box := (result.get_node(RESULT_LEFT + chip[0]) as Label).get_theme_stylebox(&"normal") as StyleBoxFlat
		check_eq(box.bg_color.to_html(false), chip[1], "Kết quả: team colour of %s" % chip[0])

	result.show_result(_summary(0, 0, [11, 8], false))
	await ticks(2)
	_check_screen(result, RESULT_TEXT, "Kết quả thắng")
	_check_result_buttons(result)
	check_eq(heading.text, "Thắng!", "Kết quả: the winner reads Thắng!")
	check_eq(heading.get_theme_color(&"font_color").to_html(false), "365b3d", "Kết quả: Thắng! is green")
	check_eq(_text(result, "%Score"), "11 – 8", "Kết quả: the score, red first")
	check_eq(STAT_VALUES.map(func(path: String) -> String: return _text(result, path)),
			["11", "5/8", "1", "2", "1", "3", "4"], "Kết quả: the player's column of statistics, Úp rổ and Siêu ném in it")
	check_eq(STAT_THEIRS.map(func(path: String) -> String: return _text(result, path)),
			["8", "4/10", "0", "1", "2", "1", "2"], "Kết quả: the opponent's column beside it")
	check_eq(_text(result, "%Opponent"), "Gia Huy", "Kết quả: the opponent's column is named")
	check(unrated.visible and not elo.visible, "Kết quả NPC: one line, no Elo side")
	var small := (result.get_node("Center/Card") as Control).get_global_rect()
	check(is_equal_approx(small.get_center().x, 320.0), "Kết quả NPC: the card stays in the middle (%s)" % small)
	result.focus_default()
	check(_focused() == result.get_node("%Rematch"), "Kết quả: focus starts on Đấu lại")
	await tap_action(&"ui_accept")
	check_eq(rematches.size(), 1, "Kết quả: Enter asks for a rematch")

	result.show_result(_summary(1, 0, [6, 11], false))
	await ticks(2)
	check_eq(heading.text, "Thua!", "Kết quả: the loser reads Thua!")
	check_eq(heading.get_theme_color(&"font_color").to_html(false), "222034", "Kết quả: Thua! is ink")
	check_eq([_text(result, "%Score"), _text(result, "%PointsValue")], ["6 – 11", "6"], "Kết quả thua: the score and the player's points")
	_check_screen(result, {}, "Kết quả thua")
	_check_result_buttons(result)
	result.show_result(_summary(1, 1, [6, 11], false))
	check_eq([heading.text, _text(result, "%PointsValue")], ["Thắng!", "11"], "Kết quả: the green team's player wins with 11")

	result.show_result(_summary(0, 0, [11, 8], true))
	result.show_unsaved()
	await ticks(2)
	check(not elo.visible and unrated.visible and unrated.text == VersusResult.UNSAVED, "Kết quả chưa lưu: no Elo side, and one line says the rating was not saved")
	_check_screen(result, {}, "Kết quả chưa lưu")
	result.show_result(_summary(1, -1, [6, 11], true))
	await ticks(2)
	check(heading.text == VersusResult.SIDE_WON[1] and not elo.visible, "Kết quả của người xem: which side won, no Thua! and no Elo side")
	_check_screen(result, {}, "Kết quả của người xem")

	result.show_result(_summary(0, 0, [11, 8], true))
	await ticks(2)
	check(elo.visible and not unrated.visible, "Kết quả online: the Elo side shows, the NPC line does not")
	check_eq([_text(result, "%EloChange"), result.row_count()], ["…", 0], "Kết quả online: Elo waits for the server")
	check(not (result.get_node("%EloAfter") as Control).visible and not (result.get_node("%EloRank") as Control).visible, "Kết quả online: no Elo or rank yet")
	_check_screen(result, {}, "Kết quả online, waiting")
	result.show_elo(1240, 1258, BOARD)
	await ticks(2)
	check_eq([_text(result, "%EloChange"), _text(result, "%EloAfter"), _text(result, "%EloRank")], ["+18", "1258", "Hạng 37"], "Kết quả online: Elo +18 → 1258 and the rank")
	check((result.get_node("%EloArrow") as Control).is_visible_in_tree(), "Kết quả online: the arrow is drawn between the two numbers")
	check_eq((result.get_node("%EloChange") as Label).get_theme_color(&"font_color").to_html(false), "a4bb72", "Kết quả online: gained Elo is green")
	check_eq(result.row_count(), 7, "Kết quả online: the top five, the dots and the player's own row")
	var rows := result.get_node("%BoardRows").get_children()
	for i in 5:
		var entry: Dictionary = BOARD.top[i]
		check_eq(rows[i].get_child(0).get_children().map(func(label: Label) -> String: return label.text),
				[str(entry.rank), entry.name, str(entry.score)], "Kết quả online: row %d of the leaderboard" % (i + 1))
	check_eq((rows[5] as Label).text, "···", "Kết quả online: the dots before the player's own row")
	check_eq(rows[6].get_child(0).get_children().map(func(label: Label) -> String: return label.text), ["37", "Bạn", "1258"], "Kết quả online: the player's own row")
	check_eq((rows[6] as Control).theme_type_variation, &"ScoreChip", "Kết quả online: the player's own row is lit")
	_check_screen(result, RESULT_TEXT.merged({"%Unrated": unrated.text}), "Kết quả online")
	_check_result_buttons(result)
	var top_mine: Dictionary = BOARD.duplicate(true)
	top_mine.top[2].mine = true
	top_mine.own = {"rank": 3, "score": 1497}
	result.show_elo(1509, 1497, top_mine)
	await ticks(2)
	check_eq([_text(result, "%EloChange"), _text(result, "%EloAfter"), _text(result, "%EloRank")], ["-12", "1497", "Hạng 3"], "Kết quả online: lost Elo")
	check_eq((result.get_node("%EloChange") as Label).get_theme_color(&"font_color").to_html(false), "c46c56", "Kết quả online: lost Elo is red")
	check_eq(result.row_count(), 5, "Kết quả online: inside the top five there is no extra row")
	check_eq((result.get_node("%BoardRows").get_child(2) as Control).theme_type_variation, &"ScoreChip", "Kết quả online: the player's row in the top five is lit")
	_check_screen(result, {}, "Kết quả online, in the top five")
	result.show_result(_summary(0, 0, [11, 8], false))
	check(not elo.visible and result.row_count() == 0, "Kết quả: an NPC match after a rated one hides Elo again")
	await ticks(2)
	check_eq((result.get_node("Center/Card") as Control).get_global_rect(), small, "The card shrinks and recenters when Elo disappears")

	await _click(result.get_node("%Rematch"))
	await _click(result.get_node("%Leave"))
	check_eq([rematches.size(), leaves.size()], [2, 1], "Kết quả: Đấu lại and Rời sân")
	await tap_action(&"pause")
	check_eq(leaves.size(), 2, "Kết quả: Esc leaves")
	await _close(result)


## Học chơi (G8T-5, PD-065; no Figma frame yet): the chapter screen, and the lesson panel of every lesson (with its
## hint), the lesson's pause and the chapter's end card fit the screen.
func _test_tutorial_screens() -> void:
	var chapters := await _open("versus_tutorial_menu", false) as VersusTutorialMenu
	chapters.setup([0])
	await ticks(1)
	_check_screen(chapters, CHAPTERS_TEXT, "Học chơi · chương")
	await _close(chapters)
	var tutorial := await _open("versus_tutorial", false) as VersusTutorial
	tutorial.screen.set_physics_process(false)
	for chapter in 3:
		tutorial.start(chapter, 2)
		for index in tutorial.lessons.size():
			tutorial.open_lesson(index)
			tutorial.skip_demo()
			tutorial.rules.fails = TutorialRules.HINT_AFTER
			tutorial.screen._physics_process(1.0 / 60.0)
			await ticks(1)
			check((tutorial.get_node("%Hint") as Label).visible, "%s: the hint shows" % tutorial.lesson().id)
			_check_screen(tutorial.get_node("%Panel"), {}, "Học chơi · %s" % tutorial.lesson().id)
			check(tutorial.get_node("%Panel").get_global_rect().end.y <= 160.0, "%s: the panel stays above the hoops' rims" % tutorial.lesson().id)
	tutorial.pause()
	await ticks(1)
	_check_screen(tutorial.get_node("%PauseMenu"), LESSON_PAUSE_TEXT, "Học chơi · tạm dừng")
	tutorial.resume()
	tutorial.next_lesson()
	await ticks(1)
	_check_screen(tutorial.get_node("%Done"), {"%DoneTitle": "Xong chương 3 · Khắc chế & Siêu", "%Play": "Vào trận",
			"%DoneChapters": "Chọn chương"}, "Học chơi · xong chương")
	await _close(tutorial)


## Someone left the lobby and the host starts all the same: the card asks before a match against the computer.
func _test_lobby_confirm() -> void:
	var lobby := await _open_lobby()
	var starts := record(lobby.start_requested)
	var readies := record(lobby.ready_toggled)
	var backs := record(lobby.back_requested)
	var card := lobby.get_node("%Confirm") as Control
	var state := {"mode": "friend_1v1", "host": 1, "can_start": true, "rated": false, "candidates": [], "confirm_npc": false, "seats": [
		{"seat": 0, "team": 0, "npc": false, "name": "An", "ready": true, "peer_id": 1},
		{"seat": 1, "team": 1, "npc": true, "name": "", "ready": false, "peer_id": 0}]}
	lobby.my_peer = 1
	lobby.show_state(state)
	check(not card.visible, "Phòng chờ: no question at first")
	state.confirm_npc = true
	lobby.my_peer = 2
	lobby.show_state(state)
	check(not card.visible, "Phòng chờ: only the host is asked")
	lobby.my_peer = 1
	lobby.show_state(state)
	await ticks(2)
	check(card.visible and _focused() == lobby.get_node("%ConfirmNo"), "Phòng chờ: the host is asked, on Chờ bạn")
	_check_screen(card, {}, "Phòng chờ question")
	await _click(lobby.get_node("%Start"))
	check(starts.is_empty(), "Phòng chờ: the card covers Bắt đầu")
	# The keyboard stays in the question: Tab goes between its two answers, never to the lobby's buttons behind.
	var teams := record(lobby.team_requested)
	var ready_before := readies.size()
	await tap_action(&"ui_focus_next")
	check(_focused() == lobby.get_node("%ConfirmYes"), "Phòng chờ: Tab goes to Đấu máy")
	await tap_action(&"ui_focus_next")
	check(_focused() == lobby.get_node("%ConfirmNo"), "Phòng chờ: Tab again comes back to Chờ bạn, not to Đổi đội")
	await tap_action(&"ui_focus_prev")
	check(_focused() == lobby.get_node("%ConfirmYes"), "Phòng chờ: Shift+Tab stays in the question too")
	for action: StringName in [&"ui_up", &"ui_down", &"ui_left", &"ui_right"]:
		await tap_action(action)
		check(_focused() == lobby.get_node("%ConfirmYes") or _focused() == lobby.get_node("%ConfirmNo"), "Phòng chờ: %s stays in the question" % action)
	(lobby.get_node("%ConfirmNo") as Button).grab_focus()
	await tap_action(&"ui_focus_next")
	await tap_action(&"ui_focus_next")
	check(teams.is_empty() and readies.size() == ready_before and starts.is_empty() and card.visible, "Phòng chờ: no lobby button behind the question was reached")
	await _click(lobby.get_node("%ConfirmYes"))
	check_eq(starts.size(), 1, "Phòng chờ: Đấu máy · Không tính Elo starts")
	await _click(lobby.get_node("%ConfirmNo"))
	check(not card.visible and readies.back() == [false] and starts.size() == 1, "Phòng chờ: Chờ bạn takes Sẵn sàng back")
	check(_focused() == lobby.get_node("%Ready") and (lobby.get_node("%Start") as Button).focus_mode == Control.FOCUS_ALL, "Phòng chờ: with the question gone the lobby's buttons take the keyboard again")
	lobby.show_state(state)
	await ticks(2)
	await tap_action(&"pause")
	check(not card.visible and backs.is_empty(), "Phòng chờ: Esc closes the question, not the lobby")
	await tap_action(&"pause")
	check_eq(backs.size(), 1, "Phòng chờ: the next Esc leaves")
	await _close(lobby)


func _open_lobby() -> VersusLobby:
	var lobby := (load(DIR + "versus_lobby.tscn") as PackedScene).instantiate() as VersusLobby
	root.add_child(lobby)
	await ticks(2)
	return lobby
