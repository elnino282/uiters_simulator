extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/classroom_screen_test.gd
## The hot seat's HUD (UI_STYLE.md §11): where things are at 640x360 and in a phone's safe area, the MC's expression
## in each phase, and that the lock waits for a pick.
const A := ClassRules.Action
const LINES: TeacherLines = preload("res://data/minigames/classroom/teacher_lines.tres")
const QUESTION := {"phase": "question", "number": 7, "run": 1, "ms": 12000, "total_ms": 20000, "who": "Lan", "line": "Câu 7",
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
	for tick in 12:
		check_eq(_mc(screen).scale, Vector2.ONE, "The MC keeps native pixels during the bounce")
		check_eq(_mc(screen).position, _mc(screen).position.round(), "The expression stays on the pixel grid")
		await ticks(1)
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
	await _confirmations(screen)
	await _explains(screen)
	await _lifelines(screen)
	await _cards(screen)
	await _touch_lobby(screen)
	screen.queue_free()
	await ticks(1)


func _confirmations(screen: ClassroomScreen) -> void:
	screen.show_state(QUESTION.merged({"number": 15}, true))
	for menu: String in ["stop", "leave"]:
		var actions := record(screen.action)
		var leaves := record(screen.leave_requested)
		screen._open(menu)
		await ticks(2)
		var card := screen._body.find_children("*", "PanelContainer", false, false).back() as Control
		var buttons := screen._body.find_children("*", "Button", false, false)
		var back := buttons[-2] as Button
		var confirm := buttons[-1] as Button
		check(card.size.y <= 150 and card.size.x <= 336 and card.get_rect().get_center() == screen._body.size / 2,
				"Compact confirmation centred in the safe area")
		check(back.size == confirm.size and back.size.y >= 44 and back.position.y == confirm.position.y
				and back.get_rect().end.x < confirm.position.x, "Equal-sized actions in one row")
		check(screen._clock.text.ends_with(" s") and screen._clock.get_rect().end.y <= back.position.y,
				"Countdown stays visible above the actions")
		var confirm_at := confirm.get_global_rect().get_center()
		await tap_gui(back.get_global_rect().get_center())
		check(screen._menu == "" and leaves.is_empty() and actions.is_empty(), "Back cancels the confirmation")
		screen._open(menu)
		await tap_gui(confirm_at)
		if menu == "stop":
			check(actions == [[1, 15, A.STOP, -1]] and leaves.is_empty(), "Confirm keeps the score")
		else:
			check(leaves.size() == 1 and actions.is_empty(), "Confirm leaves the classroom")
	screen._open("")
	screen.show_state(QUESTION)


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


func _texts(screen: ClassroomScreen) -> Array:
	var out: Array = []
	for node: Node in screen._body.get_children():
		if node is Label or node is Button:
			out.append(str(node.get("text")))
	return out


func _label(screen: ClassroomScreen, node_name: String) -> String:
	var label := screen._body.get_node_or_null(node_name) as Label
	return label.text if label != null else "(none)"


## What the bottom row and the MC tell the player: the stakes, the last seconds, and the explanation whole.
func _explains(screen: ClassroomScreen) -> void:
	var why := "Round Robin chia đều thời gian nên không tiến trình nào phải chờ mãi."
	check_eq(why.length(), 69, "The longest explanation of the bank")
	for narrow: bool in [true, false]:
		screen.apply_safe_area({"left": 30, "right": 30, "top": 8, "bottom": 8} if narrow else {})
		screen.show_state(QUESTION.merged({"phase": "reveal", "choice": 2, "answer": 1, "why": why, "ms": 3500}, true))
		await ticks(2)
		var info := screen._body.get_node("Info") as Label
		check(info.get_line_count() <= info.get_visible_line_count(), "The explanation shows whole (narrow: %s, %d lines)" % [narrow, info.get_line_count()])
	screen.show_state(QUESTION)
	await ticks(2)
	check_eq(_label(screen, "Info"), "Câu này 4.000 · Sai về 1.000 · Dừng giữ 2.000", "The stakes of question 7")
	screen.show_state(QUESTION.merged({"mine": false}, true))
	check(_label(screen, "Info").begins_with("Đang xem Lan"), "A watcher reads who plays")
	screen.show_state(QUESTION.merged({"ms": 2500}, true))
	await ticks(2)
	check_eq(_label(screen, "Speech"), "Sắp hết giờ, chọn một đáp án nhé!", "The last 3 seconds without a pick")
	screen._tiles[1].pressed.emit()
	await ticks(1)
	check_eq(_label(screen, "Speech"), "Bấm Chốt đi em!", "and with a pick not locked yet")
	check_eq(InputMap.action_get_events(&"cl_answer_3").size(), 2, "An answer has its digit and its letter")


func _lifelines(screen: ClassroomScreen) -> void:
	var help := QUESTION.merged({"phase": "help", "ms": 8000, "used": [A.POLL]}, true)
	var sent := record(screen.action)
	screen.show_state(QUESTION)
	screen._tiles[1].pressed.emit()
	screen.show_state(help)
	await ticks(1)
	check_eq(screen.picked, 1, "The pick stays while the class votes")
	check_eq(_label(screen, "Info"), "Đồng hồ câu hỏi tạm dừng", "The player reads that its clock waits")
	check(_texts(screen).has("Cả lớp đang bình chọn…"), "and that the class is voting")
	screen.show_state(help.merged({"used": [A.POLL, A.FRIEND]}, true))
	check(_texts(screen).has("Đang chờ bạn trả lời…"), "or that its friend is answering")
	screen.show_state(QUESTION.merged({"used": [A.POLL, A.FRIEND], "advice": "Huy chọn B"}, true))
	await ticks(1)
	check(screen.picked == 1 and not screen._buttons["cl_lock"].disabled, "Back on the question the pick is still there")
	check_eq(_label(screen, "Info"), "Huy chọn B", "with the advice in the bottom row")
	# A watcher asked to vote.
	screen.show_state(help.merged({"mine": false, "poll": true}, true))
	await ticks(1)
	check(_label(screen, "Speech").contains("bình chọn giúp Lan") and not screen._tiles[2].disabled, "A watcher is asked to vote")
	check_eq(screen.audio.played.back(), &"tick", "with a sound")
	screen._tiles[2].pressed.emit()
	check_eq(sent.back(), [1, 7, A.VOTE, 2], "A tap votes")
	screen.show_state(help.merged({"mine": false, "poll": false}, true))
	await ticks(1)
	check(screen._tiles[2].text.begins_with("Phiếu · ") and screen._tiles[2].disabled, "The vote shows on its answer")
	check_eq(_label(screen, "Info"), "Đã gửi phiếu · Cảm ơn bạn", "and is acknowledged")
	# A friend asked for a hint.
	screen.show_state(help.merged({"mine": false, "hint": true, "used": [A.FRIEND]}, true))
	await ticks(1)
	check(_label(screen, "Speech").begins_with("Lan nhờ bạn giúp!") and _texts(screen).has("Từ chối"), "A friend reads who asks, and may decline")
	# Hỏi bạn with no friend seated asks before the NPC answers.
	screen.show_state(QUESTION)
	await ticks(1)
	var before := sent.size()
	await tap_action(&"cl_friend")
	check(sent.size() == before and screen._menu == "friend" and _texts(screen).has("Hỏi NPC"), "No friend in class: H asks before using the lifeline")
	_inside(screen, Rect2(0, 0, 640, 360), "the friend card")
	for node: Node in screen._body.get_children():
		if node is Button and (node as Button).text == "Hỏi NPC":
			(node as Button).pressed.emit()
			break
	await ticks(1)
	check_eq(sent.back(), [1, 7, A.FRIEND, 0], "Hỏi NPC uses it")
	check(screen._menu == "" and not _texts(screen).has("Hỏi NPC"), "and the card closes without waiting for the server")
	await tap_action(&"cl_half")
	check_eq(sent.back(), [1, 7, A.HALF, -1], "F asks for 50:50")
	await tap_action(&"cl_poll")
	check_eq(sent.back(), [1, 7, A.POLL, -1], "P asks the class")
	# Online the state comes through JSON: its numbers are floats.
	var wire: Dictionary = JSON.parse_string(JSON.stringify(QUESTION.merged({"used": [A.HALF], "hidden": [0, 2]}, true)))
	screen.show_state(wire)
	await ticks(1)
	check(screen._buttons["cl_half"].disabled and screen._buttons["cl_half"].text.ends_with("Hết") and not screen._buttons["cl_poll"].disabled,
			"A state from the wire locks the used lifeline only")
	check(screen._tiles[0].disabled and screen._tiles[2].text == "—" and not screen._tiles[1].disabled, "and empties the removed answers only")


## The lobby and the cards: whose turn it is, how to play, the result and the boards.
func _cards(screen: ClassroomScreen) -> void:
	var lobby := QUESTION.merged({"phase": "lobby", "number": 0, "mine": false, "queue": ["Lan", "Huy"], "position": 0, "ms": 9000}, true)
	screen.show_state(lobby)
	await ticks(1)
	check_eq(_label(screen, "QueueTitle"), "Đến lượt bạn! Bấm Vào ghế nóng", "First in the queue reads that it is its turn")
	screen.show_state(lobby.merged({"position": 1}, true))
	check_eq(_label(screen, "QueueTitle"), "Hàng chờ · Đang mời Lan", "The others read who is asked")
	check(_texts(screen).has("Cách chơi"), "The lobby offers the rules")
	for narrow: bool in [false, true]:
		screen.apply_safe_area({"left": 30, "right": 30, "top": 8, "bottom": 8} if narrow else {})
		screen._open("guide")
		await ticks(2)
		_inside(screen, Rect2(30, 8, 580, 344) if narrow else Rect2(0, 0, 640, 360), "the rules card")
		var guide := screen._body.get_node("Guide") as Label
		check(guide.text.contains("Câu 1–5: 10 giây · Câu 6–10: 20 giây · Câu 11–15: 30 giây"), "The guide lists all three time limits")
		check(guide.text.contains("50:50") and guide.get_line_count() <= guide.get_visible_line_count(),
				"The rules show whole (narrow: %s, %d lines)" % [narrow, guide.get_line_count()])
	screen.apply_safe_area({})
	screen.show_board({"week": {"top": [{"rank": 1, "name": "Huy", "score": 32000, "helps": 1}, {"rank": 2, "name": "Lan", "score": 4000, "helps": 0}],
			"own": {"rank": 2, "score": 4000}}})
	screen._open("week")
	await ticks(1)
	var own := screen._body.get_node_or_null("OwnRow") as Control
	check(own != null and _texts(screen).has("32.000") and _texts(screen).has("Hạng của bạn: 2"), "The board is a table with the player's rank")
	var mine := own != null
	for node: Node in screen._body.get_children():
		if mine and node is Label and (node as Label).text == "Lan":
			mine = is_equal_approx((node as Label).position.y, own.position.y)
	check(mine, "and the player's own row is the marked one")
	_inside(screen, Rect2(0, 0, 640, 360), "the board")
	screen._open("")
	var result := {"step": 7, "correct": 7, "score": 4000, "reason": "Dừng cuộc chơi", "helps": 1, "history": ["1. Câu\nEm chọn: A · Đúng\nVì thế."],
			"saved": true, "new_record": true, "drl": 3, "best": 4000, "week_rank": 2}
	screen.show_state(QUESTION.merged({"phase": "result", "number": 8, "result": result, "ms": 6500}, true))
	await ticks(1)
	check_eq(_label(screen, "Record"), "KỶ LỤC MỚI!", "A new best is called out")
	_inside(screen, Rect2(0, 0, 640, 360), "the result")
	result.new_record = false
	screen.show_state(QUESTION.merged({"phase": "result", "number": 8, "run": 2, "result": result, "ms": 6500}, true))
	check_eq(_label(screen, "Record"), "(none)", "and only then")


func _touch_lobby(screen: ClassroomScreen) -> void:
	TouchSettings.note_touch_event(InputEventScreenTouch.new())
	var lobby := QUESTION.merged({"phase": "lobby", "number": 0, "mine": false, "line": ""}, true)
	var sent := record(screen.action)
	for offline: bool in [true, false]:
		screen.practice = offline
		screen.apply_safe_area({"left": 30, "right": 30, "top": 8, "bottom": 8} if offline else {})
		screen.show_state(lobby)
		await ticks(2)
		var texts := _texts(screen)
		check(texts.has("UITERS BILLIONAIRE") and texts.has("Vào ghế nóng"), "Touch uses the same title and start button in both modes")
		check(texts.has("Bảng xếp hạng") != offline, "Rankings require a room")
		check("\n".join(texts).contains("Không lưu điểm") == offline, "Only the offline lobby warns that points are not saved")
		_inside(screen, Rect2(30, 8, 580, 344) if offline else Rect2(0, 0, 640, 360), "the touch lobby")
		for node: Node in screen._body.get_children():
			if node is Button and (node as Button).text == "Cách chơi":
				(node as Button).pressed.emit()
				break
		check(_label(screen, "Guide").contains("Chạm một đáp án"), "The guide explains how to play by touch")
		screen._open("")
		(screen._buttons["cl_lock"] as Button).pressed.emit()
		check_eq(sent.pop_back(), [1, 0, A.JOIN, -1], "The touch button requests the hot seat")
	TouchSettings.reset_session_touch()
