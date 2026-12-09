extends SceneTreeTest
## godot --headless --path game --script res://tests/dialogue_runner_test.gd
## DialogueRunner unit + signal tests (linear and flag-conditioned lines), and integrity of every
## authored dialogue resource.


## A choice button's text room: the button minus the menu cursor and its gap on each side.
const CHOICE_ROOM := DialogueBox.CHOICE_SIZE.x - 2.0 * (UiMenuButton.CURSOR_GAP + UiMarks.CURSOR_SIZE.x + 2.0)
## The stair dialogues of a ConfirmLevelExit (PD-091): their first choice changes the floor.
const LEAVING: Array[String] = ["toa_a_up_f2.tres", "toa_a_down_f1.tres", "toa_b_up_f1.tres"]


func run_tests() -> void:
	_test_linear_flow()
	_test_guards()
	_test_conditions()
	_test_conditions_without_state()
	_test_authored_dialogue()
	_test_choices()
	_test_authored_choices()


func _make(count: int) -> DialogueData:
	var data := DialogueData.new()
	data.dialogue_id = &"test"
	for i in count:
		var line := DialogueLine.new()
		line.speaker = "S"
		line.text = "line %d" % i
		data.lines.append(line)
	return data


func _line(text: String, requires: Array[StringName] = [], blocks: Array[StringName] = []) -> DialogueLine:
	var line := DialogueLine.new()
	line.speaker = "S"
	line.text = text
	line.requires_flags = requires
	line.blocks_flags = blocks
	return line


func _conditional() -> DialogueData:
	var data := DialogueData.new()
	data.dialogue_id = &"test_conditional"
	data.lines.append(_line("always"))
	data.lines.append(_line("letter", [&"has_admission_letter"]))
	data.lines.append(_line("card", [&"has_student_card"]))
	data.lines.append(_line("no card yet", [], [&"has_student_card"]))
	data.lines.append(_line("letter, no card", [&"has_admission_letter"], [&"has_student_card"]))
	return data


func _texts(runner: DialogueRunner, data: DialogueData) -> Array[String]:
	var texts: Array[String] = []
	var lines := record(runner.line_started)
	if not runner.start(data, &"npc_x"):
		return texts
	while runner.is_active():
		runner.advance()
	for call in lines:
		texts.append((call[0] as DialogueLine).text)
		if (call[2] as int) != lines.size():
			texts.append("<bad count %d>" % call[2])
	return texts


func _test_conditions() -> void:
	var state := GameState.new()
	var runner := DialogueRunner.new(state)
	check(runner.state == state, "Runner keeps the injected GameState")
	var data := _conditional()
	check_eq(_texts(runner, data), ["always", "letter", "no card yet", "letter, no card"] as Array[String], "New game (letter, no card)")
	state.has_student_card = true
	check_eq(_texts(runner, data), ["always", "letter", "card"] as Array[String], "Letter and card")
	state.has_admission_letter = false
	check_eq(_texts(runner, data), ["always", "card"] as Array[String], "Card only")
	state.has_student_card = false
	check_eq(_texts(runner, data), ["always", "no card yet"] as Array[String], "No papers")
	check_eq(data.lines.size(), 5, "Filtering never changes the DialogueData")
	check_eq(runner.available_lines(data).size(), 2, "available_lines matches what plays")
	check(runner.available_lines(null).is_empty(), "available_lines(null) is empty")

	var gated := DialogueData.new()
	gated.lines.append(_line("card only", [&"has_student_card"]))
	var started := record(runner.started)
	check(not runner.start(gated, &"npc_x"), "start() fails when no line applies")
	check(started.is_empty() and not runner.is_active(), "No signal and idle when no line applies")


func _test_conditions_without_state() -> void:
	var runner := DialogueRunner.new()
	check(runner.state == null, "Default runner has no state")
	check_eq(_texts(runner, _conditional()), ["always", "no card yet"] as Array[String], "Without state every flag reads false")
	check_eq(_texts(runner, _make(2)), ["line 0", "line 1"] as Array[String], "Unconditional lines play unchanged")


func _test_linear_flow() -> void:
	var runner := DialogueRunner.new()
	var started := record(runner.started)
	var lines := record(runner.line_started)
	var finished := record(runner.finished)
	check(not runner.is_active(), "Idle before start")
	check(runner.start(_make(3), &"npc_x"), "Start succeeds")
	check(runner.is_active() and runner.subject_id() == &"npc_x", "Active with subject")
	check_eq(started.size(), 1, "started emitted once")
	check_eq(lines.size(), 1, "First line emitted on start")
	check_eq(lines[0][1], 0, "First line index")
	check_eq(lines[0][2], 3, "Line count reported")
	runner.advance()
	runner.advance()
	check_eq(lines.size(), 3, "One line_started per advance")
	check_eq((lines[2][0] as DialogueLine).text, "line 2", "Lines in authored order")
	check(finished.is_empty(), "Not finished on last line")
	runner.advance()
	check_eq(finished.size(), 1, "finished after last line")
	check_eq(finished[0][0], &"npc_x", "finished carries subject id")
	check(not runner.is_active() and runner.current_line() == null, "Idle after finish")
	runner.advance()
	check_eq(finished.size(), 1, "advance() while idle is a no-op")


func _test_guards() -> void:
	var runner := DialogueRunner.new()
	check(not runner.start(null, &"a"), "Null data rejected")
	check(not runner.start(_make(0), &"a"), "Empty data rejected")
	check(runner.start(_make(1), &"a"), "Valid start")
	check(not runner.start(_make(1), &"b"), "Second start rejected while active")
	check_eq(runner.subject_id(), &"a", "Running conversation unchanged")


func _test_authored_dialogue() -> void:
	var ids := {}
	for file in DirAccess.get_files_at("res://data/dialogue"):
		if not file.ends_with(".tres"):
			continue
		var data := load("res://data/dialogue/" + file) as DialogueData
		check(data != null, "Loads as DialogueData: " + file)
		if data == null:
			continue
		check(not data.lines.is_empty(), "Has lines: " + file)
		check_eq(String(data.dialogue_id), file.get_basename(), "dialogue_id matches file name")
		check(not ids.has(data.dialogue_id), "Unique dialogue id: " + file)
		ids[data.dialogue_id] = true
		for line in data.lines:
			check(line != null and not line.speaker.is_empty() and not line.text.is_empty(), "Line has speaker and text: " + file)
			if line == null:
				continue
			for flag in line.requires_flags + line.blocks_flags:
				check(GameState.is_known_flag(flag), "Known flag '%s' in %s" % [flag, file])
		# Every authored conversation still has at least one line for a new game.
		check(not DialogueRunner.new(GameState.new()).available_lines(data).is_empty(), "Plays in a new game: " + file)
	check(ids.has(&"gate_no_card") and ids.has(&"gate_refused"), "Gate dialogues exist")
	var no_card := load("res://data/dialogue/gate_no_card.tres") as DialogueData
	check_eq(no_card.lines[1].requires_flags, [&"has_admission_letter"] as Array[StringName], "gate_no_card uses a flag condition")
	check_eq(DialogueRunner.new(GameState.new()).available_lines(no_card).size(), no_card.lines.size(), "gate_no_card plays in full with the letter")
	for file in ["an_completed", "binh_default"]:
		var old := load("res://data/dialogue/%s.tres" % file) as DialogueData
		var conditional := false
		for line in old.lines:
			conditional = conditional or not line.requires_flags.is_empty() or not line.blocks_flags.is_empty()
		check(not conditional, "Existing dialogue has no conditions: " + file)
		check_eq(DialogueRunner.new(GameState.new()).available_lines(old), old.lines, "Existing dialogue plays every line: " + file)


func _choice(label: String, reply: PackedStringArray) -> DialogueChoice:
	var choice := DialogueChoice.new()
	choice.text = label
	choice.reply = reply
	return choice


func _test_choices() -> void:
	var data := _make(2)
	data.lines[0].choices = [_choice("A", PackedStringArray(["a1", "a2"])), _choice("B", PackedStringArray(["b1"]))] as Array[DialogueChoice]
	var runner := DialogueRunner.new()
	var offered := record(runner.choices_offered)
	var made := record(runner.choice_made)
	var lines := record(runner.line_started)
	check(runner.start(data, &"npc_test"), "A conversation with choices starts")
	check_eq(offered.size(), 1, "The first line offers its choices")
	check_eq(runner.current_choices().size(), 2, "Two choices pending")
	runner.advance()
	check_eq(runner.current_line(), data.lines[0], "advance() waits while a choice is pending")
	check(not runner.choose(5) and not runner.choose(-1), "Out-of-range choices are refused")
	check(runner.choose(0), "A valid choice is taken")
	check_eq(made, [[0, data.lines[0].choices[0]]], "choice_made reports the index and the choice")
	check_eq(runner.current_line().text, "a1", "The reply plays next")
	check_eq(runner.current_line().speaker, data.lines[0].speaker, "The reply keeps the speaker")
	check_eq(lines.back()[2], 4, "count includes the inserted reply")
	check(runner.current_choices().is_empty() and not runner.choose(0), "A reply line has no choices")
	runner.advance()
	check_eq(runner.current_line().text, "a2", "The whole reply plays")
	runner.advance()
	check_eq(runner.current_line(), data.lines[1], "Then the authored conversation goes on")
	check_eq(data.lines.size(), 2, "The DialogueData is not changed")
	runner.advance()
	check(not runner.is_active(), "The conversation ends after the last line")
	# A choice without a reply: the conversation goes straight on, here to its end (a stair that takes the player up).
	var ask := _make(1)
	ask.lines[0].choices = [_choice("Go", PackedStringArray()), _choice("Stay", PackedStringArray(["s1"]))] as Array[DialogueChoice]
	var asking := DialogueRunner.new()
	var ended := record(asking.finished)
	check(asking.start(ask, &"npc_test") and asking.choose(0), "A choice without a reply is taken")
	check(not asking.is_active() and ended.size() == 1, "and ends the conversation at once when it was the last line")


func _test_authored_choices() -> void:
	var with_choices := 0
	for file in DirAccess.get_files_at("res://data/dialogue"):
		if not file.ends_with(".tres"):
			continue
		var data := load("res://data/dialogue/" + file) as DialogueData
		for line in data.lines:
			for choice in line.choices:
				with_choices += 1
				check(not choice.text.is_empty() and text_width(choice.text, true) <= CHOICE_ROOM, "Choice fits one button: '%s' in %s" % [choice.text, file])
				# The answer that takes the player to another floor says nothing more: the floor changes at once.
				var leaves := file in LEAVING and choice == line.choices[0]
				check(choice.reply.is_empty() == leaves, "Choice has a reply, unless it changes the floor: '%s' in %s" % [choice.text, file])
	check(with_choices >= 5, "The gate and the card desk offer choices (%d)" % with_choices)
