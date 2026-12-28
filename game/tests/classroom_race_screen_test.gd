extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/classroom_race_screen_test.gd
const A := ClassRules.Action
const LOBBY := {"phase": "lobby", "number": 0, "mine": false, "queue": [], "position": -1,
		"hidden": [], "used": [], "ms": 0, "line": "", "run": 12, "who": "", "screen": {}}
var ui := ClassroomScreen.new()
var race: ClassRace
var sent: Array
var bank := QuestionBank.load_bank(QuestionBank.SUBJECTS)
var rng := RandomNumberGenerator.new()


func run_tests() -> void:
	rng.seed = 25
	root.add_child(ui)
	sent = record(ui.action)
	await ticks(2)
	await _entry()
	await _waiting()
	await _immediate()
	await _touch()
	_all_wrong()
	await _withdraw()
	await _watch()
	await _result()
	await _safe_area()
	ui.queue_free()
	await ticks(2)


func _buttons(title: String) -> Array:
	return ui._body.get_children().filter(func(node: Node) -> bool: return node is Button and node.text.begins_with(title))


func _group(count: int) -> void:
	sent.clear()
	race = ClassRace.new(ClassParams.new(), 17)
	for seat in count:
		race.join(seat, ["An", "Bảo", "Ngọc Anh", "Nguyễn Trường Giang"][seat], "")


func _play() -> void:
	_group(4)
	var deck := bank.demo_lesson()
	deck.append_array(bank.playoffs(rng, deck.back()))
	race.start(0, deck, 0)
	race.tick(race.deadline, rng)


func _show(seat: int = 0) -> void:
	var state := LOBBY.merged({"race": race.snapshot(seat, maxi(0, race.deadline - 5000))})
	ui.show_state(JSON.parse_string(JSON.stringify(state)))


func _entry() -> void:
	ui.show_state(LOBBY)
	check(_buttons("Đấu kiến thức").is_empty(), "No entry on an older server")
	ui.show_state(LOBBY.merged({"race_run": -17, "race_count": 2}))
	await ticks(2)
	var join := _buttons("Đấu kiến thức")[0] as Button
	check(not join.disabled and join.text.ends_with("2/4"), "Offers current attendance")
	await tap_gui(join.get_global_rect().get_center())
	check_eq(sent.back(), [-17, 0, A.RACE_JOIN, -1], "The join uses the advertised run")
	for count in [4, -1]:
		ui.show_state(LOBBY.merged({"race_run": -17, "race_count": count}))
		check(_buttons("Đấu kiến thức" if count == 4 else "Đang thi đấu")[0].disabled, "Closed group")


func _waiting() -> void:
	_group(1)
	_show()
	check(ui._buttons["cl_lock"].disabled, "Cannot start alone")
	_group(4)
	_show(2)
	check(_buttons("Bắt đầu").is_empty(), "Guests wait")
	_show()
	var dolls := ui._body.get_children().filter(func(n: Node) -> bool: return n is Paperdoll)
	check_eq(dolls.size(), 4, "All players shown")
	await tap_action(&"cl_lock")
	check_eq(sent.back(), [-17, 0, A.RACE_START, -1], "Captain starts")


func _immediate() -> void:
	_play()
	_show()
	for key: StringName in [&"cl_half", &"cl_poll", &"cl_friend", &"cl_stop", &"cl_lock"]:
		await tap_action(key)
	check(sent.is_empty() and ui._menu == "", "No hot-seat shortcuts")
	await tap_action(&"cl_answer_3")
	await tap_action(&"cl_answer_4")
	check_eq(sent, [[-17, 1, A.RACE_ANSWER, 2]], "First key sends immediately")


func _touch() -> void:
	TouchSettings.note_touch_event(InputEventScreenTouch.new())
	_play()
	_show()
	await ticks(2)
	var wrong := (race.current_question().answer + 1) % 4
	await tap_gui(ui._tiles[wrong].get_global_rect().get_center())
	check_eq(sent, [[-17, 1, A.RACE_ANSWER, wrong]], "A tap submits once")
	race.answer(0, wrong, race.deadline - 10)
	_show()
	check(ui._tiles[wrong].text.begins_with("Đã gửi") and ui._tiles[wrong].disabled, "Only my choice is marked")
	race.answer(1, race.current_question().answer, race.deadline - 5)
	_show()
	check(ui._tiles[wrong].text.begins_with("Sai"), "Reveal shows wrong choice")
	check((ui._body.get_node("RaceInfo") as Label).text.contains("Bảo +1"), "Scorer visible")
	TouchSettings.reset_session_touch()


func _all_wrong() -> void:
	_play()
	var correct := race.current_question().answer
	var wrong := (correct + 1) % 4
	var now := race.deadline - 8000
	for seat in 3:
		race.answer(seat, wrong, now)
	_show()
	check(ui._clock != null and ui._bar != null and not ui.state.race.has("answer"), "Last player still has time")
	race.answer(3, wrong, now)
	_show()
	check(ui._clock == null and ui._bar == null, "No thinking timer during the solution")
	check(ui._tiles[correct].text.begins_with("Đúng") and ui._tiles[wrong].text.begins_with("Sai"),
			"The last miss reveals the solution and marks my mistake")
	check((ui._body.get_node_or_null("RaceAnswer") as Label) != null
			and ui._body.get_node("RaceAnswer").text == "Đáp án " + "ABCD"[correct], "The answer replaces the clock")
	race.tick(race.deadline, rng)
	_show()
	check(ui._clock != null and ui._bar != null and not ui.state.race.has("answer"), "Next question has its own timer")


func _withdraw() -> void:
	_play()
	_show()
	await tap_action(&"pause")
	check_eq(ui._menu, "withdraw", "Back offers withdrawal")
	await ticks(2)
	var card := ui._body.find_children("*", "PanelContainer", false, false).back() as Control
	var back := (_buttons("Quay lại")[0] as Button).get_rect()
	var confirm := (_buttons("Xác nhận dừng")[0] as Button).get_rect()
	check(card.size.x <= 340 and card.size.y <= 160 and card.get_rect().get_center() == ui._body.size / 2,
			"Withdrawal uses a compact, centred card")
	check(back.size == confirm.size and back.size.y >= 44 and back.position.y == confirm.position.y
			and back.end.x < confirm.position.x, "Separate equal-sized touch actions share the bottom row")
	check(card.get_rect().grow(-10).encloses(back) and card.get_rect().grow(-10).encloses(confirm),
			"Both actions clear the frame")
	await tap_action(&"cl_answer_1")
	check(sent.is_empty(), "No input behind the confirmation")
	await tap_action(&"pause")
	check_eq(ui._menu, "", "Back cancels")
	await tap_gui((_buttons("Xin dừng")[0] as Button).get_global_rect().get_center())
	await tap_gui((_buttons("Quay lại")[0] as Button).get_global_rect().get_center())
	check(ui._menu == "" and sent.is_empty(), "Quay lại resumes without withdrawing")
	await tap_gui((_buttons("Xin dừng")[0] as Button).get_global_rect().get_center())
	race.tick(race.deadline, rng)
	_show()
	check_eq(ui._menu, "withdraw", "Still open through reveal")
	await tap_gui((_buttons("Xác nhận dừng")[0] as Button).get_global_rect().get_center())
	check_eq(sent.back(), [-17, 1, A.RACE_LEAVE, -1], "Quit the race and keep the seat")


func _watch() -> void:
	_play()
	for i in 15:
		if i < 14:
			race.answer(i % 2, race.current_question().answer, race.deadline - 1)
		else:
			race.tick(race.deadline, rng)
		race.tick(race.deadline, rng)
	_show(3)
	check_eq((ui._body.get_node("RaceRound") as Label).text, "Câu phụ 1 / 3", "Playoff label")
	check((ui._body.get_node("RaceInfo") as Label).text.contains("đang xem"), "Explains the lock")
	for i in ClassQuestion.CHOICES:
		var tile := ui._tiles[i]
		check(tile.disabled and tile.text.ends_with(race.current_question().choices[i]), "Spectators can read locked answers")
		check(tile.get_theme_color("font_disabled_color") != tile.get_theme_color("font_color"), "Locked answers look disabled")
	await tap_gui(ui._tiles[0].get_global_rect().get_center())
	await tap_action(&"cl_answer_1")
	check(sent.is_empty(), "Spectator cannot buzz in")
	_show(1)
	check(not ui._tiles[0].disabled, "Leader may play")
	var wrong := (race.current_question().answer + 1) % 4
	var now := race.deadline - 25000
	race.answer(0, wrong, now)
	race.answer(1, wrong, now)
	_show(3)
	check(ui._clock == null and ui._tiles[race.current_question().answer].text.begins_with("Đúng"),
			"Two misses end the playoff question without waiting for spectators")
	race.tick(race.deadline, rng)
	var correct := race.current_question().answer
	race.answer(1, correct, race.deadline - 1)
	_show(3)
	check(ui._tiles[correct].text.begins_with("Đúng"), "Spectators see the correct answer on reveal")


func _result() -> void:
	_play()
	for i in 18:
		race.tick(race.deadline, rng)
		race.tick(race.deadline, rng)
	_show()
	check((ui._body.get_node("RaceTitle") as Label).text.contains(str(ui.state.race.winner)), "Winner shown")
	check(ui._body.get_children().any(func(n: Node) -> bool: return n is Label and n.text.contains("Bốc thăm")), "Lottery disclosed")
	await tap_action(&"cl_lock")
	check_eq(sent.back(), [-17, 18, A.RACE_LEAVE, -1], "Dismiss results")
	ui.show_state(LOBBY)
	check(not _buttons("Vào ghế nóng").is_empty(), "Original lobby restored")


func _safe_area() -> void:
	for area: Rect2 in [Rect2(0, 0, 640, 360), Rect2(80, 30, 480, 300)]:
		ui.apply_safe_area({"left": area.position.x, "right": area.position.x, "top": area.position.y, "bottom": area.position.y})
		_group(4)
		for playing in [false, true]:
			if playing:
				_play()
			_show()
			await ticks(2)
			for child: Node in ui._body.get_children():
				if child is Control:
					check(area.grow(0.5).encloses(child.get_global_rect()), "Inside safe area: %s" % child.name)
				if child is Button:
					check(child.size.y >= 44, "44px: %s" % child.text)
				if child is Label:
					check(child.get_line_count() <= child.get_visible_line_count(), "Full label: %s" % child.text)
