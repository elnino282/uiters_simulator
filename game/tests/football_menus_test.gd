extends MenuScreensTest
## godot --headless --path game --fixed-fps 60 --script res://tests/football_menus_test.gd
## PD-066: the head-football screens share the basketball versus frame (inherited scenes): every one fills the
## 640x360 screen, keeps its panels in the safe margin on whole pixels, fits its text and says the football copy;
## the backdrop is the pitch, not the basketball court. The result reads the football statistics and knows a draw.

const DIR := "res://scenes/minigames/head_football/"
const MODE_TEXT := {
	"TitleFrame/Heading": "Bóng đá đối kháng",
	"Cards/Npc1v1Card/Rows/Head/Title": "Đấu với máy",
	"Cards/Npc1v1Card/Rows/Line1": "Máy phản ứng chậm, hay sút hụt",
	"%Npc1v1": "Đá ngay · máy Dễ",
	"%Line1": VersusModeMenu.OFFLINE_LINE,
	"%FirstShot": "Thử một cú sút",
	"Cards/TutorialCard/Row/Line1": "2 chương · 8 bài ngắn",
}
## The controls: each row's keys and what they do.
const HOW_TO_ROWS := {
	"Panel/Rows/Columns/Left/Run": [["A", "D"], "Chạy"],
	"Panel/Rows/Columns/Left/Jump": [["W"], "Nhảy · Đánh đầu"],
	"Panel/Rows/Columns/Left/Shoot": [["J"], "Sút · Vô-lê · Hất bổng"],
	"Panel/Rows/Columns/Right/Steal": [["I"], "Siêu sút (1 lần)"],
	"Panel/Rows/Columns/Right/Dash": [["W", "J"], "Nhảy rồi sút: móc bóng"],
	"Panel/Rows/Columns/Right/Super": [["Esc"], "Tạm dừng"],
}
const RESULT_ROWS := {"Points": "Bàn thắng", "OwnGoals": "Phản lưới", "Shots": "Sút trúng / sút", "Threes": "Đánh đầu", "Dunks": "Vô-lê · móc bóng",
		"Supers": "Siêu sút", "Steals": "Cứu thua", "Blocks": "Đệm bóng"}


func run_tests() -> void:
	dir = DIR
	await _test_entry()
	await _test_mode_menu()
	await _test_how_to()
	await _test_result()
	await _test_tutorial_menu()
	check(true, "Ran to the end")


func _check_backdrop(screen: Control) -> void:
	var back := screen.get_node("CourtBack")
	check(back is FootballPitchView and (back as FootballPitchView).standalone and not (screen.get_node("CourtFront") as CanvasItem).visible,
			"%s stands on the pitch, not the basketball court" % screen.name)


func _test_entry() -> void:
	var host := Control.new()
	host.size = SCREEN.size
	root.add_child(host)
	var flow := FootballWiring.new(ModeController.new(), host)
	check(flow.open(&"loc_football_pitch"), "Pitch entry")
	var menu := flow.screen as FootballModeMenu
	menu.set_touch_enabled(true)
	await ticks(2)
	_check_screen(menu, {"TitleFrame/Heading": "Sân bóng đá", "Formats/Duel/Title": "Chơi đối kháng",
			"Formats/Duel/Details": "Bóng đá đối kháng  ·  1v1  ·  60 giây", "Formats/Team/Title": "Chơi sân 5"}, "Two formats")
	check(_focused() == menu.get_node("%Duel"), "Head football initially has focus")
	check(not menu.get_node("Cards").visible and not menu.get_node("FivesCards").visible, "Forms initially hidden")
	for choice: String in ["Duel", "Team"]:
		var button := menu.get_node("Formats/" + choice) as Button
		check(button.size.x >= 44 and button.size.y >= 44, "The entire format card is tappable")
		await _click(button.get_node("Preview"))
		check(not menu.get_node("Formats").visible, "Clicking the preview opens a form")
		check_eq(menu.get_node("Cards").visible, choice == "Duel", "Exclusive head football form")
		check_eq(menu.get_node("FivesCards").visible, choice == "Team", "Exclusive team form")
		check(_focused() == menu.get_node("%Npc1v1" if choice == "Duel" else "%Solo"), "Focus moves to play")
		if choice == "Duel":
			await _click(menu.get_node("%Hard"))
			await _click(menu.get_node("%Back"))
		else:
			await _click(menu.get_node("%FivesNormal"))
			await _click(menu.get_node("%Invite"))
			var panel := menu.get_child(-1) as MatchLobby
			check(panel != null and panel.team and panel.offline, "Shared team entry is available offline")
			check(not panel._field.editable, "No offline join")
			for b: Button in panel.find_children("*", "Button", true, false):
				if not b.is_visible_in_tree():
					continue
				check(b.size.y >= 44 and b.disabled == (b.text != "Quay lại"), "Offline action " + b.text)
			await tap_action(&"pause")
			check(menu.get_node("%Invite").has_focus(), "Invite back restores the team form")
			await _click(menu.get_node("%TeamHelp"))
			check(menu.get_node("TeamGuide/%AndroidColumns").is_visible_in_tree(), "Touch guide from the form")
			_check_screen(menu, {"TeamGuide/TitleFrame/Heading": "Cách chơi Sân 5"}, "Touch instructions")
			await _click(menu.get_node("TeamGuide/%Back"))
			check(menu.get_node("%TeamHelp").has_focus(), "Controls back restores focus")
			menu.set_touch_enabled(false)
			await ticks(2)
			await _click(menu.get_node("%TeamHelp"))
			check(menu.get_node("TeamGuide/Panel/Rows/Columns").is_visible_in_tree(), "Keyboard guide from the form")
			_check_screen(menu, {"TeamGuide/TitleFrame/Heading": "Cách chơi Sân 5"}, "Keyboard instructions")
			await tap_action(&"pause")
			check(menu.get_node("%TeamHelp").has_focus(), "Esc closes only the guide")
			await tap_action(&"pause")
		check(_focused() == button and menu.get_node("Formats").visible, "Back restores focus to the chosen card")
	check_eq(menu.level(), &"hard", "Menu navigation keeps head football difficulty")
	check_eq(menu.fives_level, &"normal", "Menu navigation keeps team difficulty")
	await _click(menu.get_node("%Back"))
	check(not flow.is_open() and flow.modes.is_exploring(), "Back at the entrance returns to campus")
	host.queue_free()
	await ticks(2)


func _check_duel_columns(menu: FootballModeMenu) -> void:
	var left := (menu.get_node("%Friend1v1") as Button).get_global_rect()
	var right := (menu.get_node("%Matches") as Button).get_global_rect()
	check_eq(left.size.x, right.size.x, "Both duel columns have equal width")
	for path: String in ["%FirstShot", "%Tutorial"]:
		var button := (menu.get_node(path) as Button).get_global_rect()
		check_eq(button.size.x, left.size.x, "Equal button width " + path)
		check_eq(button.position.x, left.position.x if path == "%FirstShot" else right.position.x, "Aligned " + path)


func _test_mode_menu() -> void:
	var menu := await _open("football_mode_menu", false) as FootballModeMenu
	await _click(menu.get_node("%Duel"))
	_check_screen(menu, MODE_TEXT, "Vào trận")
	_check_duel_columns(menu)
	_check_backdrop(menu)
	check((menu.get_node("%Friend1v1") as Button).disabled, "Offline the pitch only offers practice and NPC games")
	menu.set_online_enabled(true, 3, true)
	check(not (menu.get_node("%Friend1v1") as Button).disabled and (menu.get_node("%Matches") as Control).visible
			and (menu.get_node("%Line1") as Label).text == VersusModeMenu.PEOPLE_LINE % 3, "In-room and shared football matches")
	var matches := record(menu.matches_requested)
	var chosen := record(menu.mode_chosen)
	var shot := record(menu.first_shot_chosen)
	var lessons := record(menu.tutorial_chosen)
	menu.focus_default()
	check(_focused() == menu.get_node("%Npc1v1"), "Đá ngay has the focus")
	await _click(menu.get_node("%Hard"))
	check(menu.level() == &"hard" and chosen.is_empty(), "Khó is picked, and nothing starts yet")
	_check_screen(menu, {"%Npc1v1": "Đá ngay · máy Khó", "Cards/Npc1v1Card/Rows/Line1": "Phản ứng nhanh, hay đánh đầu, móc bóng"}, "Vào trận at Khó")
	await _click(menu.get_node("%Npc1v1"))
	check_eq(chosen, [[&"npc_1v1"]], "Đá ngay is chosen by a click")
	await _click(menu.get_node("%Friend1v1"))
	await _click(menu.get_node("%Matches"))
	check_eq(chosen.back(), [&"friend_1v1"], "At the pitch")
	check_eq(matches.size(), 1, "By code or ranked")
	await _click(menu.get_node("%FirstShot"))
	check(shot.size() == 1 and lessons.is_empty(), "Thử một cú sút is chosen by a click, and is not Học chơi")
	await _click(menu.get_node("%Tutorial"))
	check(shot.size() == 1 and lessons.size() == 1, "Học chơi still opens the lessons")
	menu.set_touch_enabled(true)
	menu.show_levels(null, "football")
	await ticks(2)
	_check_screen(menu, {"%Line1": VersusModeMenu.PEOPLE_LINE % 3}, "Head football on touch")
	_check_duel_columns(menu)
	_check_touch_buttons(menu, ["%Easy", "%Normal", "%Hard", "%Npc1v1", "%Friend1v1", "%Matches", "%FirstShot", "%Tutorial"])
	menu.show_page(FootballModeMenu.Page.FORMATS)
	await ticks(2)
	await _click(menu.get_node("%Team"))
	_check_screen(menu, {"TitleFrame/Heading": "Sân 5", "%Solo": "1 người đấu máy · Dễ",
			"%Coop": "2 người đấu máy · Dễ", "%Fives": "Đấu tại chỗ · 2v2",
			"%Invite": "Tạo phòng, mã, link", "%TeamHelp": "Cách chơi", "%Learn": "Học chơi"}, "Team actions on touch")
	_check_touch_buttons(menu, ["%FivesEasy", "%FivesNormal", "%FivesHard", "%Solo", "%Coop", "%Fives", "%Invite", "%TeamHelp", "%Learn"])
	var practice := record(menu.practice_chosen)
	await _click(menu.get_node("%Learn"))
	check_eq(practice.size(), 1, "Team practice is separate from 1v1 lessons")
	var private_rooms := record(menu.private_team_requested)
	await _click(menu.get_node("%Invite"))
	check_eq(private_rooms.size(), 1, "Open the shared invitation flow")
	var rooms := MatchLobby.new()
	rooms.team = true
	rooms.game = NetMatchLobby.FOOTBALL
	rooms.court = &"loc_football_pitch"
	rooms.set_touch_enabled(true)
	root.add_child(rooms)
	await ticks(2)
	var actions := record(rooms.requested)
	rooms._join("https://game.example/#room=ABC234")
	check(actions.is_empty(), "A campus code link cannot enter a match")
	rooms._join(" abc-234 ")
	rooms._join("https://game.example/#match=ABC234")
	check_eq(actions.size(), 2, "Accept codes and match links")
	check_eq(actions[0][1], "ABC234", "Normalize the code")
	check_eq(actions[0], actions[1], "Link and code have identical effect")
	rooms._compose.open_for(rooms._field)
	check(rooms._compose.is_open_for(rooms._field), "Touch keyboard")
	rooms._compose.dismiss()
	rooms.queue_free()
	await ticks(2)
	var solo := (menu.get_node("%Solo") as Button).get_global_rect()
	var pair := (menu.get_node("%Coop") as Button).get_global_rect()
	check(solo.position.y == pair.position.y and solo.end.x < pair.position.x and solo.size == pair.size,
			"Two CPU options side by side")
	for level_id: StringName in MatchEntry.LEVELS:
		await _click(menu.get_node(FootballModeMenu.CPU_BUTTONS[level_id]))
		check_eq(menu.level(), &"easy", "Head football level is independent")
		check_eq(menu.fives_level, level_id, "Selected team difficulty")
		await _click(menu.get_node("%Coop"))
		check_eq(chosen.back(), [FivesRules.COOP.find_key(level_id)], "Pair choice includes the level")
	_check_screen(menu, {"%CpuHint": FootballModeMenu.CPU_LINES[&"hard"]}, "Sân 5 on touch")
	await _close(menu)


func _check_touch_buttons(menu: FootballModeMenu, paths: Array[String]) -> void:
	for path in paths:
		var target := menu.get_node(path) as Control
		check(target.is_visible_in_tree() and target.size.x >= 44 and target.size.y >= 44, path + " is finger sized")


func _test_how_to() -> void:
	var page := await _open("football_how_to", false) as VersusHowTo
	var copy := {"Panel/Rows/Rules": "Trận 60 giây, bằng điểm là hòa · Bóng qua hết vạch, dưới xà là bàn · Mỗi bên một Siêu sút · Sút hụt liên tiếp thì chậm lại"}
	for row: String in HOW_TO_ROWS:
		copy[row + "/Row/Name"] = HOW_TO_ROWS[row][1]
	_check_screen(page, copy, "Cách chơi")
	_check_backdrop(page)
	for row: String in HOW_TO_ROWS:
		var keys := PackedStringArray()
		for cap in (page.get_node(row + "/Row/Keys") as Node).get_children():
			keys.append((cap as KeyCap).text)
		check(keys == PackedStringArray(HOW_TO_ROWS[row][0]), "Cách chơi keys of %s: %s" % [row.get_file(), keys])
	check(not page.has_node("Panel/Rows/Tips"), "Cách chơi: no tips under the keys")
	await _close(page)


func _test_result() -> void:
	var result := await _open("football_result", false) as VersusResult
	var stats := {"shots": 7, "on_target": 4, "headers": 2, "volleys": 1, "supers": 1, "saves": 3, "traps": 2, "own_goals": 1}
	var theirs := {"shots": 5, "on_target": 2, "headers": 1, "volleys": 0, "supers": 0, "saves": 1, "traps": 0, "own_goals": 0}
	result.show_result({"winner": 0, "my_team": 0, "score": [3, 1], "stats": stats, "opponent_stats": theirs,
			"opponent": "Minh Anh", "rated": false})
	await ticks(1)
	var copy := {"Center/Card/Columns/Left/ScoreRow/Heading": "Thắng!", "Center/Card/Columns/Left/ScoreRow/RedChip": "XANH",
			"Center/Card/Columns/Left/ScoreRow/GreenChip": "TRẮNG", "Center/Card/Columns/Left/Unrated": ""}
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
