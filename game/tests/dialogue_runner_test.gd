extends SceneTreeTest
## godot --headless --path game --script res://tests/dialogue_runner_test.gd
## DialogueRunner unit + signal tests (linear and flag-conditioned lines), the lines that depend on what NpcMemory knows
## of the player and never repeat early (PX-32), and integrity of every authored dialogue resource.


## A choice button's text room: the button minus the menu cursor and its gap on each side.
const CHOICE_ROOM := DialogueBox.CHOICE_SIZE.x - 2.0 * (UiMenuButton.CURSOR_GAP + UiMarks.CURSOR_SIZE.x + 2.0)
const TEST_SETTINGS := "user://test_npc_memory_settings.cfg"
## 2026-12-22 09:00 in Việt Nam.
const MORNING := 1797904800
const HOUR := 3600
const NPC_ID := &"npc_x"


func run_tests() -> void:
	_test_linear_flow()
	_test_guards()
	_test_conditions()
	_test_conditions_without_state()
	_test_authored_dialogue()
	_test_choices()
	_test_authored_choices()
	_test_condition_fields()
	_test_match_facts()
	_test_no_repeat()
	_test_memory_kept()
	_test_authored_talks()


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
	check_eq(no_card.lines[0].requires_flags, [&"has_admission_letter"] as Array[StringName], "gate_no_card uses a flag condition")
	check_eq(DialogueRunner.new(GameState.new()).available_lines(no_card).size(), no_card.lines.size(), "gate_no_card plays in full with the letter")
	var old := load("res://data/dialogue/an_completed.tres") as DialogueData
	check_eq(DialogueRunner.new(GameState.new()).available_lines(old), old.lines, "Dialogue without conditions plays every line")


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
				check(not choice.reply.is_empty(), "Choice has a reply: '%s' in %s" % [choice.text, file])
	check(with_choices >= 5, "The gate and the card desk offer choices (%d)" % with_choices)


# --- What the NPCs know of the player (PX-32) ---

func _memory(at: int = MORNING) -> NpcMemory:
	var memory := NpcMemory.new()
	memory.clock = func() -> int: return at
	return memory


func _when(fields: Dictionary) -> DialogueCondition:
	var condition := DialogueCondition.new()
	for field: StringName in fields:
		condition.set(field, fields[field])
	return condition


func _summary(changes: Dictionary = {}) -> Dictionary:
	var summary := {"winner": 0, "my_team": 0, "score": [9, 7], "mode": "npc_1v1", "level_name": "Vừa", "opponent": "Gia Huy"}
	summary.merge(changes, true)
	return summary


## Every field of a condition, with what makes it hold, what does not, and nothing known (never a guess).
func _test_condition_fields() -> void:
	var unknown := DialogueFacts.new()
	check(DialogueCondition.new().fits(unknown), "A condition that asks nothing always holds")
	var memory := _memory()
	check(_when({&"first_talk": true}).fits(memory.facts_for(NPC_ID)), "First talk: nothing remembered")
	memory.note_talk(NPC_ID)
	check(not _when({&"first_talk": true}).fits(memory.facts_for(NPC_ID)), "First talk: not after one")
	check(_when({&"first_talk": true}).fits(memory.facts_for(&"npc_y")), "First talk: each NPC has its own")
	var away := _when({&"min_days_away": 7})
	check(not away.fits(unknown) and not away.fits(memory.facts_for(NPC_ID)), "Away: neither unknown nor today")
	memory.clock = func() -> int: return MORNING + 6 * 86400
	check(not away.fits(memory.facts_for(NPC_ID)), "Away: six days are not seven")
	memory.clock = func() -> int: return MORNING + 7 * 86400 - 8 * HOUR
	check(away.fits(memory.facts_for(NPC_ID)), "Away: seven days, counted from midnight")
	memory.clock = func() -> int: return MORNING - 9 * 86400
	check(not away.fits(memory.facts_for(NPC_ID)), "Away: a clock set back is no absence")

	var morning := _when({&"periods": ["Sáng"] as Array[String]})
	check(morning.fits(_memory().facts_for(NPC_ID)) and not morning.fits(_memory(MORNING + 3 * HOUR).facts_for(NPC_ID))
			and not morning.fits(unknown), "Period: 9:00 is Sáng, 12:00 is not")
	var third := _when({&"badges": [3, 4] as Array[int]})
	memory = _memory()
	check(not third.fits(memory.facts_for(NPC_ID)), "Year: not known yet")
	memory.badge = 3
	check(third.fits(memory.facts_for(NPC_ID)) and memory.facts_for(NPC_ID).fill("Năm {year}") == "Năm 3", "Year: 3")
	memory.badge = 5
	check(not third.fits(memory.facts_for(NPC_ID)) and memory.facts_for(NPC_ID).fill("Năm {year}") == "", "Year: a graduate has none")
	var xmas := _when({&"event_id": &"xmas_2026"})
	check(not xmas.fits(memory.facts_for(NPC_ID)), "Event: not known yet")
	memory.set_event(&"xmas_2026")
	check(xmas.fits(memory.facts_for(NPC_ID)), "Event: the server runs it")
	memory.clock = func() -> int: return MORNING + 86400
	check(not xmas.fits(memory.facts_for(NPC_ID)), "Event: past midnight it may be over")
	memory.set_event(&"")
	check(not xmas.fits(memory.facts_for(NPC_ID)), "Event: none runs")


func _test_match_facts() -> void:
	var won := _when({&"last_match": DialogueCondition.LastMatch.WON})
	var close := _when({&"last_match": DialogueCondition.LastMatch.WON_CLOSE})
	var lost := _when({&"last_match": DialogueCondition.LastMatch.LOST})
	var text := "{day} {game} {opponent}"
	var memory := _memory()
	for condition: DialogueCondition in [won, close, lost]:
		check(not condition.fits(memory.facts_for(NPC_ID)), "Match: none is known")
	memory.note_match(&"badminton", _summary())
	var facts := memory.facts_for(NPC_ID)
	check(won.fits(facts) and close.fits(facts) and not lost.fits(facts), "Match: a close win")
	check_eq(facts.fill(text), "hôm nay cầu lông Gia Huy", "Match: its words")
	memory.clock = func() -> int: return MORNING + 86400
	check_eq(memory.facts_for(NPC_ID).fill(text), "hôm qua cầu lông Gia Huy", "Match: yesterday")
	memory.clock = func() -> int: return MORNING + 2 * 86400
	check(not won.fits(memory.facts_for(NPC_ID)) and memory.facts_for(NPC_ID).fill(text) == "", "Match: two days ago is no news")
	memory = _memory()
	memory.note_match(&"badminton", _summary({"score": [11, 2]}))
	check(won.fits(memory.facts_for(NPC_ID)) and not close.fits(memory.facts_for(NPC_ID)), "Match: a clear win")
	memory.note_match(&"badminton", _summary({"winner": 1, "score": [7, 9]}))
	check(lost.fits(memory.facts_for(NPC_ID)) and not won.fits(memory.facts_for(NPC_ID)), "Match: only the latest counts")
	memory.note_match(&"football", _summary({"winner": -1, "score": [1, 1]}))
	check(not lost.fits(memory.facts_for(NPC_ID)) and not won.fits(memory.facts_for(NPC_ID)), "Match: a draw is neither")
	memory.note_match(&"basketball", _summary({"winner": 1, "my_team": 1, "score": [10, 12]}))
	check(close.fits(memory.facts_for(NPC_ID)), "Match: won from the second seat")
	memory.note_match(&"pool", _summary({"score": [8, 7]}))
	check(won.fits(memory.facts_for(NPC_ID)) and not close.fits(memory.facts_for(NPC_ID)), "Match: a rack's score does not say it was close")
	memory.note_match(&"pingpong", _summary({"opponent": "Vừa"}))
	check(won.fits(memory.facts_for(NPC_ID)) and memory.facts_for(NPC_ID).fill(text) == "", "Match: a level is not a name")
	memory.note_match(&"basketball", _summary({"mode": "friend_1v1", "opponent": "Lan"}))
	facts = memory.facts_for(NPC_ID)
	check(won.fits(facts) and not close.fits(facts) and not facts.words.has("opponent"), "Match: a friend is not named and may have left early")
	memory.note_match(&"basketball", _summary({"winner": 1, "my_team": -1}))
	check(won.fits(memory.facts_for(NPC_ID)), "Match: one the player only watched is not theirs")


func _talks(texts: Array[String]) -> DialogueData:
	var data := DialogueData.new()
	data.one_at_a_time = true
	for text in texts:
		data.lines.append(_line(text))
	return data


## One talk: the text said.
func _say(runner: DialogueRunner, data: DialogueData, subject: StringName = NPC_ID) -> String:
	if not runner.start(data, subject):
		return ""
	var text := runner.current_line().text
	while runner.is_active():
		if runner.current_choices().is_empty():
			runner.advance()
		else:
			runner.choose(0)
	return text


func _test_no_repeat() -> void:
	var data := _talks(["morning", "a", "b", "c"])
	data.lines[0].condition = _when({&"periods": ["Sáng"] as Array[String]})
	var runner := DialogueRunner.new()
	runner.memory = _memory(MORNING + 5 * HOUR)
	var said: Array[String] = []
	for i in 6:
		said.append(_say(runner, data))
	check_eq(said, ["a", "b", "c", "a", "b", "c"] as Array[String], "Each line once, then the one heard longest ago")
	check_eq(_say(runner, data, &"npc_y"), "a", "Another NPC starts its own round")
	runner.memory.clock = func() -> int: return MORNING + 86400
	check_eq(_say(runner, data), "morning", "A line that fits for the first time comes first")
	check_eq([_say(runner, data), _say(runner, data), _say(runner, data), _say(runner, data)], ["a", "b", "c", "morning"],
			"and does not come back before the others")
	check_eq(data.lines[1].text, "a", "The DialogueData is not changed")

	# The words count: a win over somebody else is another line, the same win a day later is not.
	data = _talks(["{day} thắng {opponent}", "a"])
	runner = DialogueRunner.new()
	runner.memory = _memory()
	check_eq(_say(runner, data), "a", "A line with a word that is not known is left out")
	runner.memory.note_match(&"football", _summary())
	check_eq(_say(runner, data), "hôm nay thắng Gia Huy", "Known, it is said with its words")
	check_eq(data.lines[0].text, "{day} thắng {opponent}", "on a copy of the line")
	runner.memory.clock = func() -> int: return MORNING + 86400
	check_eq(_say(runner, data), "a", "The same win a day later is no new line")
	runner.memory.note_match(&"football", _summary({"opponent": "Lan Chi"}))
	check_eq(_say(runner, data), "hôm nay thắng Lan Chi", "A win over somebody else is")


## Kept on this device per account; before the account is known, for the session only.
func _test_memory_kept() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var data := _talks(["a", "b"])
	var runner := DialogueRunner.new()
	runner.memory = _memory()
	runner.memory.settings = LocalSettings.new(TEST_SETTINGS)
	check_eq(_say(runner, data), "a", "No account yet: a talk")
	check(not FileAccess.file_exists(TEST_SETTINGS), "is not saved")
	runner.memory.use_account("26990001")
	check_eq(_say(runner, data), "a", "An account starts with its own memory")
	runner.memory.note_match(&"badminton", _summary())
	check(not FileAccess.get_file_as_string(TEST_SETTINGS).contains("26990001"), "The student number itself is not written")
	runner.memory.use_account("26990002")
	check(runner.memory.facts_for(NPC_ID).days_away < 0 and runner.memory.facts_for(NPC_ID).match_result.is_empty(),
			"Another account on the same device: no talk and no match of the first")
	check_eq(_say(runner, data), "a", "and it hears the first line")

	var later := DialogueRunner.new()
	later.memory = _memory(MORNING + 86400)
	later.memory.settings = LocalSettings.new(TEST_SETTINGS)
	later.memory.use_account("26990001")
	var facts := later.memory.facts_for(NPC_ID)
	check(facts.days_away == 1 and facts.match_result == DialogueFacts.WON and facts.match_close, "The next start remembers the talk and the match")
	check_eq(_say(later, data), "b", "and goes on with the line not heard yet")
	check_eq(_say(later, data, &"sign_x"), "a", "A sign talks too")
	check(later.memory.facts_for(&"sign_x").days_away < 0, "but remembers nobody")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


## Bình, the Tòa B guard and Thầy Đông in every state a player can be in: at least 4 lines in 5 talks, each one true.
func _test_authored_talks() -> void:
	var events := (load("res://data/events/events.tres") as SeasonalEventList)
	var periods: Array = WallClock.PERIODS.map(func(period: Array) -> String: return period[0])
	var said_somewhere: Dictionary[String, bool] = {}
	for file: String in ["binh_default", "toa_b_guard", "lecturer_bien_default"]:
		var data := load("res://data/dialogue/%s.tres" % file) as DialogueData
		check(data.one_at_a_time and data.lines.size() >= 8, "%s: one of %d lines a talk" % [file, data.lines.size()])
		for line in data.lines:
			if line.condition == null:
				continue
			for period in line.condition.periods:
				check(periods.has(period), "%s: known period %s" % [file, period])
			check(line.condition.event_id.is_empty() or events.find(line.condition.event_id) != null, "%s: known event" % file)
			check(line.condition.badges.all(func(badge: int) -> bool: return badge >= 1 and badge <= DrlRules.MAX_YEAR + 1), "%s: known years" % file)
		var fewest := 5
		for hour: int in [2, 9, 12, 15, 20]:
			for badge in 6:
				for event: StringName in [&"", &"xmas_2026"]:
					for last: Dictionary in [{}, {"winner": 0}, {"winner": 1, "score": [7, 9]}, {"mode": "friend_1v1", "opponent": "Lan"}]:
						for card: bool in [false, true]:
							var runner := DialogueRunner.new(GameState.new())
							runner.state.has_student_card = card
							runner.memory = _memory(MORNING + (hour - 9) * HOUR)
							runner.memory.badge = badge
							runner.memory.set_event(event)
							if not last.is_empty():
								runner.memory.note_match(&"badminton", _summary(last))
							var said: Dictionary[String, bool] = {}
							for i in 5:
								var text := _say(runner, data)
								said[text] = true
								check(not text.is_empty() and not text.contains("{"), "%s: a whole line (%s)" % [file, text])
								_check_true(text, hour, badge, event, last, card)
							fewest = mini(fewest, said.size())
							said_somewhere.merge(said)
		check(fewest >= 4, "%s: 5 talks in a row give at least 4 lines (%d)" % [file, fewest])
	check(said_somewhere.has("Nghe nói hôm nay bạn thắng Gia Huy sát nút hả? Đỉnh ghê!"), "Bình heard of the close win")
	check(said_somewhere.has("Năm 3 rồi à? Nhanh ghê. Mình vẫn năm hai nè."), "and sees the year")


## What a line claims, read from its words, against the state it was said in.
func _check_true(text: String, hour: int, badge: int, event: StringName, last: Dictionary, card: bool) -> void:
	var claims := {
		"buổi sáng": hour == 9, "Khuya": hour == 2, "năm nhất": badge == 1, "Năm 3": badge == 3, "Năm 4": badge == 4,
		"ốt nghiệp": badge == 5, "Giáng sinh": event == &"xmas_2026", "thắng": _won(last),
		"thua một trận": int(last.get("winner", 0)) == 1, "Gia Huy": _won(last) and not last.has("mode"), "sát nút": _won(last) and not last.has("mode"),
		"Lâu": false, "Nhận thẻ": not card, "ai cũng chơi thử": card,
	}
	for words: String in claims:
		check(not text.contains(words) or claims[words], "True for this player (%s): %s" % [words, text])


func _won(last: Dictionary) -> bool:
	return not last.is_empty() and int(last.get("winner", 0)) == 0
