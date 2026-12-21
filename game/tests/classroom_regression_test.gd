extends SceneTreeTest
## godot --headless --path game --script res://tests/classroom_regression_test.gd
const A := ClassRules.Action
var last := {}


func run_tests() -> void:
	var s := ClassSession.new(ClassParams.new(), QuestionBank.load_bank([&"practice"]), _receive, func() -> Array: return [1,2], 7)
	s.sit(1, "Lan", 2, 0)
	s.act(1, s.run_id, 0, A.JOIN, -1, 0)
	s.tick(s.deadline)
	s.act(1, s.run_id, 1, A.FRIEND, 0, 2000)
	s.tick(s.deadline)
	check(last.advice.begins_with("NPC"), "Offline fallback")
	var end := s.deadline
	check(s.hold(1) and s.take_back(1, 2, 4600), "Seat restored")
	check(s.host == 2 and s.seat_of(2) == 2 and last.used.size() == 1 and s.deadline == end, "Same run")
	s.act(2, s.run_id, 1, A.LOCK, s.current_question().answer, end)
	s.tick(s.deadline)
	check(last.result.reason == "Hết giờ" and not last.result.has("saved"), "Deadline is exclusive")
	check(str(last.result.history.back()).contains("\nHết giờ\nĐáp án: "), "The review says the time ran out")
	s.tick(s.deadline)
	s.act(2, s.run_id, 0, A.JOIN, -1, s.deadline)
	s.tick(s.deadline)
	s.act(2, s.run_id, 1, A.LOCK, s.current_question().answer, s.deadline - 10)
	s.tick(s.deadline)
	s.tick(s.deadline)
	s.act(2, s.run_id, 2, A.STOP, 0, s.deadline - 1)
	check_eq(last.result.score, 100, "Walk away")
	var game := (load("res://scenes/main/game.tscn") as PackedScene).instantiate() as GameShell
	root.add_child(game)
	current_scene = game
	await ticks(3)
	var level := game.level_host.enter(&"level_toa_c_classroom", &"front_door")
	await ticks(3)
	var wiring := game.minigames.classroom
	level.minigame_entries[0].interact(game.gameplay.player)
	check(wiring.is_open() and wiring.screen.practice, "Offline seat")
	if wiring.is_open():
		await tap_action(&"cl_lock")
		check_eq(wiring.screen.state.phase, "intro", "Starts locally")
		wiring.close()
		check(game.gameplay.modes.is_exploring(), "Returns controls")
	game.queue_free()
	await ticks()


func _receive(peer: int, kind: StringName, data: Dictionary) -> void:
	if kind == &"state" and data.get("mine", false):
		last = data
