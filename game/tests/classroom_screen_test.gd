extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/classroom_screen_test.gd
## The hot seat's HUD (UI_STYLE.md §11): where things are at 640x360 and in a phone's safe area, the MC's expression
## in each phase, and that the lock waits for a pick.
const LINES: TeacherLines = preload("res://data/minigames/classroom/teacher_lines.tres")
const QUESTION := {"phase": "question", "number": 7, "run": 1, "ms": 12000, "total_ms": 15000, "who": "Lan", "line": "Câu 7",
		"mine": true, "screen": {}, "hidden": [], "used": [], "queue": [], "position": -1, "friends": [], "look": "",
		"text": "Trong hệ điều hành, thuật toán lập lịch nào có thể gây ra hiện tượng đói tài nguyên (starvation) khi hàng đợi luôn có việc ngắn?",
		"choices": ["Round Robin", "Shortest Job First", "First Come First Served", "Hàng đợi nhiều mức có phản hồi"]}


func run_tests() -> void:
	var screen := ClassroomScreen.new()
	root.add_child(screen)
	await ticks(2)
	screen.show_state(QUESTION)
	await ticks(2)
	_inside(screen, Rect2(0, 0, 640, 360), "640x360")
	for key: String in ["cl_answer_1", "cl_answer_4", "cl_lock", "cl_stop", "cl_half", "cl_poll", "cl_friend"]:
		check(screen._buttons.has(key) and screen._buttons[key].size.y >= 44, "%s is a 44 px target" % key)
	check(screen._buttons["cl_half"].position.x >= 640 - ClassroomScreen.LADDER_WIDTH, "The lifelines sit on top of the ladder")
	check(screen._buttons["cl_lock"].disabled, "The lock waits for a pick")
	check_eq(_face(screen), &"default", "The MC listens during a question")
	check_eq(_mc(screen).texture, LINES.busts[&"default"], "as the 96 px bust")
	screen._tiles[1].pressed.emit()
	await ticks(1)
	check(not screen._buttons["cl_lock"].disabled and screen.picked == 1, "A pick opens the lock")
	check_eq((screen._body.get_node("Speech") as Label).text, LINES.confirm, "and the MC asks whether the player is sure")
	screen.show_state(QUESTION.merged({"used": [ClassRules.Action.HALF], "hidden": [0, 2], "distribution": [0, 70, 0, 30]}, true))
	await ticks(1)
	check(screen._buttons["cl_half"].disabled and screen._buttons["cl_half"].text.ends_with("Hết"), "A used lifeline says so")
	check(screen._tiles[0].disabled and screen._tiles[0].text == "—", "50:50 empties two answers")
	screen.show_state(QUESTION.merged({"phase": "locked", "choice": 1, "ms": 1000}, true))
	check_eq(_face(screen), &"thinking", "The MC thinks while the answer is locked")
	check(not screen._buttons.has("cl_lock"), "and nothing is left to press")
	screen.show_state(QUESTION.merged({"phase": "reveal", "choice": 1, "answer": 1, "why": "Vì thế.", "ms": 2000}, true))
	check_eq(_face(screen), &"happy", "happy at a right answer")
	screen.show_state(QUESTION.merged({"phase": "reveal", "number": 8, "choice": 2, "answer": 1, "why": "Vì thế.", "ms": 2000}, true))
	check_eq(_face(screen), &"sorry", "sorry at a wrong one")
	check_eq((screen._body.get_node("Info") as Label).text, "Vì thế.", "with the explanation in the bottom row")
	screen.show_state(QUESTION.merged({"mine": false}, true))
	await ticks(1)
	check(screen._tiles[1].disabled and screen._buttons["cl_half"].disabled, "A watcher cannot answer or use a lifeline")
	screen.show_state(QUESTION.merged({"phase": "lobby", "number": 0, "mine": false, "queue": ["Lan", "Huy"], "position": 1}, true))
	await ticks(1)
	_inside(screen, Rect2(0, 0, 640, 360), "the lobby")
	screen._open("week")
	await ticks(1)
	var titles: Array = screen._body.get_children().filter(func(node: Node) -> bool: return node is Button).map(
			func(node: Button) -> String: return node.text)
	check(titles.has("Tuần này") and titles.has("Mọi lúc") and not titles.has("Sổ cũ"), "The boards are this week and all time; no old grade book")
	screen._open("")
	# A phone's safe area: narrower than WIDE, so the ladder folds and the lifelines form a row.
	screen.apply_safe_area({"left": 30, "right": 30, "top": 8, "bottom": 8})
	screen.show_state(QUESTION)
	await ticks(2)
	_inside(screen, Rect2(30, 8, 580, 344), "the safe area")
	check_eq(_mc(screen).texture, ClassroomScreen.LECTURER.portraits[&"default"], "Narrow: the MC is the 48 px portrait")
	check(screen._buttons["cl_half"].position.y < screen._tiles[0].position.y and screen._buttons["cl_half"].size.y >= 44,
			"and the lifelines are a row over the answers")
	var question := screen._body.get_node("Question") as Label
	check(question.get_line_count() <= question.get_visible_line_count(), "The longest question shows whole (%d lines)" % question.get_line_count())
	screen.queue_free()
	await ticks(1)


func _mc(screen: ClassroomScreen) -> TextureRect:
	return screen._body.get_node("Mc") as TextureRect


func _face(screen: ClassroomScreen) -> StringName:
	return _mc(screen).get_meta(&"face")


func _inside(screen: ClassroomScreen, area: Rect2, where: String) -> void:
	var out: Array[String] = []
	for node: Node in screen._body.get_children():
		if node is Control and not area.grow(0.5).encloses((node as Control).get_global_rect()):
			out.append("%s %s" % [node.name, (node as Control).get_global_rect()])
	check(out.is_empty(), "Everything stays inside %s %s" % [where, out])
