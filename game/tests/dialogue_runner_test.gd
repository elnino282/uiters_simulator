extends SceneTreeTest
## godot --headless --path game --script res://tests/dialogue_runner_test.gd
## DialogueRunner unit + signal tests, and integrity of every authored dialogue resource.


func run_tests() -> void:
	_test_linear_flow()
	_test_guards()
	_test_authored_dialogue()


func _make(count: int) -> DialogueData:
	var data := DialogueData.new()
	data.dialogue_id = &"test"
	for i in count:
		var line := DialogueLine.new()
		line.speaker = "S"
		line.text = "line %d" % i
		data.lines.append(line)
	return data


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
