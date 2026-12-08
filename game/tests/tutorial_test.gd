extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/tutorial_test.gd
## G8T-5 (PD-065): Học chơi of the versus match. The course has 3 chapters and 12 lessons with their copy; every
## lesson is passed by its own demo (so each demo plays the move by the current rules and each lesson can be done),
## and a player who does nothing misses every lesson with an acting opponent. TutorialRules counts only the goal asked
## for (a two is not a three, a jump shot is not an air shot), shows the hint after three misses and stops listening
## when released. MatchSim.stage_drill stages a live drill (no jump ball, no inbound, a clock that does not run out)
## that snapshot()/restore() carry exactly. The lesson screen: XEM MẪU then ĐẾN LƯỢT BẠN, the key caps lit with the
## keys pressed, Thử lại! and the hint after misses, the tick and the praise, the next lesson, the chapter's end card;
## Enter skips a demo, Esc opens the lesson's pause (Xem mẫu lại, Bỏ qua bài, Chọn chương, Thoát). The chapter screen
## marks finished chapters. VersusWiring asks once on this device, keeps the chapters finished and goes from a
## finished chapter to a match.

const COURSE: TutorialCourse = preload("res://data/minigames/basketball/tutorial_course.tres")
const PARAMS: MatchParams = preload("res://data/minigames/basketball/match.tres")
const TUTORIAL_SCENE := "res://scenes/minigames/basketball/versus_tutorial.tscn"
const MENU_SCENE := "res://scenes/minigames/basketball/versus_tutorial_menu.tscn"
const TEST_SETTINGS := "user://test_tutorial_settings.cfg"
const GOALS: Array[StringName] = [&"dash", &"score", &"steal", &"block", &"dunk", &"charge", &"dunk_block",
		&"air_steal", &"bait"]
const KEYS: PackedStringArray = ["A", "D", "W", "J", "S", "Shift", "I"]
## The longest a lesson may take its demo to pass (ticks).
const PASS_LIMIT := 1800
const DT := 1.0 / 60.0


func run_tests() -> void:
	_test_course()
	_test_demos_pass()
	_test_idle_player_misses()
	_test_rules()
	_test_stage_drill()
	await _test_lesson_screen()
	await _test_misses_and_pause()
	await _test_chapter_menu()
	await _test_wiring()
	await _test_quick()
	check(true, "Ran to the end")


func _test_course() -> void:
	check_eq(COURSE.chapter_count(), 3, "Three chapters")
	check_eq(COURSE.lessons.size(), 12, "Twelve lessons")
	check_eq([COURSE.lessons_of(0).size(), COURSE.lessons_of(1).size(), COURSE.lessons_of(2).size()], [5, 3, 4], "5, 3 and 4 lessons a chapter")
	var ids := {}
	for lesson in COURSE.lessons:
		ids[lesson.id] = true
		check(String(lesson.id).begins_with("l_"), "%s: a stable l_ id" % lesson.id)
		check(not lesson.title.is_empty() and not lesson.instruction.is_empty() and not lesson.hint.is_empty() \
				and not lesson.praise.is_empty() and not lesson.goal_label.is_empty(), "%s: title, instruction, hint, praise and goal" % lesson.id)
		check(lesson.goal in GOALS and lesson.goal_count >= 1, "%s: a goal the rules know" % lesson.id)
		check(not lesson.keys.is_empty() and Array(lesson.keys).all(func(key: String) -> bool: return key in KEYS), "%s: its keys %s" % [lesson.id, lesson.keys])
		check(not lesson.demo.is_empty(), "%s: a demo" % lesson.id)
	check_eq(ids.size(), 12, "The ids are unique")


## Plays `lesson` with `player` on seat 0 until it is passed or `limit` ticks go by, staging again 40 ticks after
## each decided try. Returns [passed, ticks, rules].
func _play(lesson: TutorialLesson, player: Variant, rng_seed: int, limit: int) -> Array:
	var sim := MatchSim.new(PARAMS, 1, rng_seed)
	var rules := TutorialRules.new(lesson, sim)
	var opponent := TutorBot.new(lesson.opponent, 1)
	rules.begin()
	var wait := -1
	var ticks_run := 0
	while ticks_run < limit and not rules.is_passed():
		ticks_run += 1
		var intents: Array[Intent] = [player.intent(sim), opponent.intent(sim)]
		sim.step(intents)
		rules.watch()
		if rules.decided and wait < 0:
			wait = 40
		elif wait > 0:
			wait -= 1
			if wait == 0:
				wait = -1
				rules.begin()
				opponent.reset()
				if player is TutorBot:
					(player as TutorBot).reset()
	return [rules.is_passed(), ticks_run, rules]


func _test_demos_pass() -> void:
	for lesson in COURSE.lessons:
		for rng_seed in [1, 7, 23]:
			var run := _play(lesson, TutorBot.new(lesson.demo, 0), rng_seed, PASS_LIMIT)
			var rules := run[2] as TutorialRules
			check(run[0], "%s (seed %d): its demo passes it (%d ticks, %d misses)" % [lesson.id, rng_seed, run[1], rules.fails])


func _test_idle_player_misses() -> void:
	for lesson in COURSE.lessons:
		if lesson.opponent == &"idle" or lesson.opponent == &"biter":
			continue
		var run := _play(lesson, TutorBot.new(&"idle", 0), 3, 900)
		var rules := run[2] as TutorialRules
		check(not run[0] and rules.fails >= 1, "%s: a player who does nothing misses (%d misses)" % [lesson.id, rules.fails])


func _lesson(id: StringName) -> TutorialLesson:
	for lesson in COURSE.lessons:
		if lesson.id == id:
			return lesson
	return null


func _test_rules() -> void:
	# A two in the three-point lesson, a jump shot in the air-shot lesson: misses.
	for case: Array in [[&"l_three", 470.0], [&"l_air_shot", 470.0]]:
		var lesson := _lesson(case[0]).duplicate() as TutorialLesson
		lesson.player_x = case[1]
		var run := _play(lesson, TutorBot.new(&"jump_shot", 0), 1, 400)
		check(not run[0] and (run[2] as TutorialRules).fails >= 1, "%s: a jump shot from %d that goes in is not the goal" % case)
	var sim := MatchSim.new(PARAMS, 1, 4)
	var rules := TutorialRules.new(_lesson(&"l_jump_shot"), sim)
	var progress := record(rules.progressed)
	var passes := record(rules.passed)
	var misses := record(rules.failed)
	rules.begin()
	sim.event.emit(sim.tick, &"score", 0, 2)
	check(rules.decided and progress == [[1]] and passes.is_empty(), "A basket counts 1/2 and ends the try")
	sim.event.emit(sim.tick, &"score", 0, 2)
	check_eq(rules.count, 1, "Nothing more counts until the drill is staged again")
	for i in TutorialRules.HINT_AFTER:
		rules.begin()
		check(not rules.hint_shown(), "No hint before %d misses" % TutorialRules.HINT_AFTER)
		sim.event.emit(sim.tick, &"score", 1, 2)
	check(misses.size() == TutorialRules.HINT_AFTER and rules.hint_shown(), "The other side scoring is a miss; the hint shows after three")
	rules.begin()
	sim.event.emit(sim.tick, &"score", 0, 3)
	check(passes.size() == 1 and rules.is_passed(), "The second basket passes the lesson")
	rules.clear()
	check(rules.count == 0 and rules.fails == 0 and not rules.hint_shown(), "clear() forgets the demo's count")
	rules.release()
	rules.begin()
	sim.event.emit(sim.tick, &"score", 0, 2)
	check_eq(rules.count, 0, "Released, it listens to nothing")
	# A dash lesson goes on after a success.
	var dash_run := _play(_lesson(&"l_dash"), TutorBot.new(&"dash", 0), 2, 400)
	check(dash_run[0] and (dash_run[2] as TutorialRules).fails == 0, "Two dashes in one go pass Chạy và lướt")


func _test_stage_drill() -> void:
	var sim := MatchSim.new(PARAMS, 1, 9)
	check(sim.tip_pending and sim.rules.phase == MatchRules.Phase.INBOUND, "A match starts with the jump ball's inbound")
	sim.athletes[0].stamina = 3.0
	sim.stage_drill(PackedFloat32Array([200.0, 410.0]), 1, PackedFloat32Array([100.0, 20.0]))
	check(sim.rules.is_live() and not sim.tip_pending and sim.inbound_left == 0, "A drill is live at once, without a jump ball")
	check(sim.holder == 1 and sim.ball_mode == MatchSim.BallMode.HELD and sim.rules.possession == 1, "the holder named holds the ball")
	check(sim.athletes[0].pos.x == 200.0 and sim.athletes[1].pos.x == 410.0, "each athlete stands where it is put")
	check(sim.athletes[0].facing.x > 0.0 and sim.athletes[1].facing.x < 0.0, "the defender faces the holder, the holder its rim")
	check(sim.athletes[0].energy == 100.0 and sim.athletes[1].energy == 20.0 and sim.athletes[0].stamina == PARAMS.stamina_max, "with the energy given and full stamina")
	var copy := MatchSim.new(PARAMS, 1, 1)
	copy.restore(sim.snapshot())
	check_eq(copy.snapshot(), sim.snapshot(), "snapshot() and restore() carry a drill exactly")
	var clock := sim.rules.ticks_left
	var none: Array[Intent] = []
	for i in 600:
		sim.step(none)
	check(sim.rules.ticks_left == clock - 600 and not sim.rules.period_over(), "Its clock runs but does not run out in a lesson")
	check(not sim.rules.is_over() and sim.rules.score == PackedInt32Array([0, 0]), "and no match ends")


func _tutorial() -> VersusTutorial:
	var tutorial := (load(TUTORIAL_SCENE) as PackedScene).instantiate() as VersusTutorial
	root.add_child(tutorial)
	tutorial.screen.set_physics_process(false)
	return tutorial


func _step(tutorial: VersusTutorial, count: int) -> void:
	for i in count:
		tutorial.screen._physics_process(DT)


## Steps until `done` is true (at most `limit` frames); returns the frames stepped.
func _until(tutorial: VersusTutorial, done: Callable, limit: int) -> int:
	var frames := 0
	while frames < limit and not done.call():
		_step(tutorial, 1)
		frames += 1
	return frames


func _phase_text(tutorial: VersusTutorial) -> String:
	return (tutorial.get_node("%Phase") as Label).text


func _test_lesson_screen() -> void:
	var tutorial := _tutorial()
	await ticks(1)
	var chapters := record(tutorial.chapter_completed)
	tutorial.start(0, 3)
	check(tutorial.screen.tutorial and tutorial.screen.sim.rules.is_live() and not tutorial.screen.sim.tip_pending, "The lessons run on a tutorial match, staged and live")
	check_eq((tutorial.screen.get_node("%WinLabel") as Label).text, VersusHud.PRACTICE, "The clock says Học chơi")
	check_eq((tutorial.get_node("%Step") as Label).text, "Chương 1 · Bài 1/5", "The panel says the chapter and the lesson")
	check_eq((tutorial.get_node("%Title") as Label).text, COURSE.lessons[0].title, "and its title")
	check(_phase_text(tutorial).begins_with(VersusTutorial.DEMO_LABEL.get_slice(" ", 0)), "It begins with XEM MẪU")
	var caps := tutorial.get_node("%Keys").get_children()
	check_eq(caps.map(func(cap: Node) -> String: return cap.get("text")), Array(COURSE.lessons[0].keys), "The lesson's key caps")
	var lit := false
	for i in 120:
		_step(tutorial, 1)
		lit = lit or caps.any(func(cap: Node) -> bool: return (cap as Control).modulate == Color.WHITE)
	check(lit, "the keys light up as the demo presses them")
	var frames := _until(tutorial, func() -> bool: return tutorial.phase == VersusTutorial.Phase.PLAY, VersusTutorial.DEMO_TICKS + 200)
	check(tutorial.phase == VersusTutorial.Phase.PLAY and _phase_text(tutorial) == VersusTutorial.PLAY_LABEL, "Then ĐẾN LƯỢT BẠN (after %d frames)" % frames)
	check(tutorial.screen.inputs[0] == tutorial.screen.player_input(), "and the keys drive the player's athlete")
	check_eq((tutorial.get_node("%Progress") as Label).text, "Lướt 2 lần: 0/2", "The goal's count starts at 0")
	# The player plays each lesson with its own demo from now on.
	var opened := tutorial.index
	tutorial.player_source = TutorBot.new(tutorial.lesson().demo, 0)
	tutorial.replay_demo()
	tutorial.skip_demo()
	_until(tutorial, func() -> bool: return tutorial.phase == VersusTutorial.Phase.PASSED, 600)
	check(tutorial.phase == VersusTutorial.Phase.PASSED and tutorial.feedback() == tutorial.lesson().praise, "The goal met: the praise with the tick")
	check(&"perfect" in tutorial.screen.audio.played, "and the perfect chime")
	_until(tutorial, func() -> bool: return tutorial.index != opened, VersusTutorial.PASS_TICKS + 5)
	check_eq(tutorial.index, 1, "Then the next lesson opens")
	check(tutorial.phase == VersusTutorial.Phase.DEMO, "with its demo")
	for i in range(1, 5):
		tutorial.player_source = TutorBot.new(tutorial.lesson().demo, 0)
		_until(tutorial, func() -> bool: return tutorial.phase == VersusTutorial.Phase.DONE or tutorial.index > i, 2400)
		check(tutorial.index > i or tutorial.phase == VersusTutorial.Phase.DONE, "%s is passed by the player" % COURSE.lessons_of(0)[i].id)
	check(tutorial.phase == VersusTutorial.Phase.DONE and (tutorial.get_node("%Done") as Control).visible, "After the last lesson the chapter's card shows")
	check(chapters == [[0]], "and the chapter is reported finished")
	check(tutorial.screen.paused and (tutorial.get_node("%Next") as Button).visible, "the match stands still; Chương tiếp is offered")
	check_eq((tutorial.get_node("%DoneTitle") as Label).text, "Xong chương 1 · Cơ bản", "Xong chương 1")
	var asked := record(tutorial.match_requested)
	(tutorial.get_node("%Play") as Button).pressed.emit()
	check_eq(asked.size(), 1, "Vào trận asks for a match")
	(tutorial.get_node("%Next") as Button).pressed.emit()
	check(tutorial.chapter == 1 and tutorial.index == 0 and not tutorial.screen.paused and not (tutorial.get_node("%Done") as Control).visible, "Chương tiếp opens chapter 2 at its first lesson")
	check_eq((tutorial.get_node("%Step") as Label).text, "Chương 2 · Bài 1/3", "Chương 2 · Bài 1/3")
	tutorial.queue_free()
	await ticks(1)


func _test_misses_and_pause() -> void:
	var tutorial := _tutorial()
	await ticks(1)
	tutorial.start(1, 5)
	await tap_action(&"ui_accept")
	check(tutorial.phase == VersusTutorial.Phase.PLAY, "Enter skips the demo")
	tutorial.player_source = TutorBot.new(&"idle", 0)
	tutorial.replay_demo()
	tutorial.skip_demo()
	var said := false
	for i in 900:
		_step(tutorial, 1)
		said = said or tutorial.feedback() == VersusTutorial.RETRY
	check(said and tutorial.rules.fails >= 1, "A missed try says Thử lại! (%d misses)" % tutorial.rules.fails)
	_until(tutorial, func() -> bool: return tutorial.rules.fails >= TutorialRules.HINT_AFTER, 3000)
	_step(tutorial, 1)
	var hint := tutorial.get_node("%Hint") as Label
	check(hint.visible and hint.text.ends_with(tutorial.lesson().hint), "After three misses the hint shows")
	await tap_action(&"pause")
	check(tutorial.is_paused() and tutorial.screen.paused, "Esc opens the lesson's pause and stops the match")
	var tick := tutorial.screen.sim.tick
	tutorial.screen._physics_process(DT)
	check_eq(tutorial.screen.sim.tick, tick, "Paused, the match does not step")
	check(tutorial.get_node("%Resume") == root.gui_get_focus_owner(), "on Tiếp tục")
	(tutorial.get_node("%Replay") as Button).pressed.emit()
	check(not tutorial.is_paused() and tutorial.phase == VersusTutorial.Phase.DEMO and tutorial.rules.fails == 0, "Xem mẫu lại plays the demo again")
	await tap_action(&"pause")
	(tutorial.get_node("%Skip") as Button).pressed.emit()
	check(tutorial.index == 1 and not tutorial.is_paused(), "Bỏ qua bài opens the next lesson")
	await tap_action(&"pause")
	await tap_action(&"pause")
	check(not tutorial.is_paused() and not tutorial.screen.paused, "Esc again goes back to the lesson")
	var exits := record(tutorial.exit_requested)
	var chapters := record(tutorial.chapters_requested)
	await tap_action(&"pause")
	(tutorial.get_node("%Chapters") as Button).pressed.emit()
	(tutorial.get_node("%Leave") as Button).pressed.emit()
	check(chapters.size() == 1 and exits.size() == 1, "Chọn chương and Thoát are asked for")
	tutorial.queue_free()
	await ticks(1)


func _test_chapter_menu() -> void:
	var menu := (load(MENU_SCENE) as PackedScene).instantiate() as VersusTutorialMenu
	root.add_child(menu)
	await ticks(2)
	for chapter in 3:
		check_eq((menu.get_node("%%Name%d" % chapter) as Label).text, COURSE.chapters[chapter], "Chapter %d: its name" % (chapter + 1))
	check_eq((menu.get_node("%Blurb0") as Label).text, "5 bài · " + COURSE.blurbs[0], "and its lessons")
	check(not menu.chapter_finished(0) and (menu.get_node("%Start0") as Button).text == VersusTutorialMenu.START, "Nothing finished at first: Bắt đầu")
	menu.setup([0])
	menu.focus_default()
	check(menu.chapter_finished(0) and (menu.get_node("%Start0") as Button).text == VersusTutorialMenu.AGAIN, "A finished chapter shows Đã xong and Học lại")
	check(root.gui_get_focus_owner() == menu.get_node("%Start1"), "Focus on the first chapter not finished")
	var chosen := record(menu.chapter_chosen)
	var backs := record(menu.back_requested)
	await tap_action(&"ui_accept")
	check_eq(chosen, [[1]], "Enter opens it")
	await tap_action(&"pause")
	check_eq(backs.size(), 1, "Esc goes back")
	menu.queue_free()
	await ticks(1)


func _test_wiring() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var host := Control.new()
	host.size = Vector2(640, 360)
	root.add_child(host)
	var shown: Array[Control] = []
	var swap := func(screen: Control) -> void:
		for child in host.get_children():
			host.remove_child(child)
			child.queue_free()
		if screen != null:
			host.add_child(screen)
			shown.append(screen)
	var wiring := VersusWiring.new(swap)
	wiring.settings = LocalSettings.new(TEST_SETTINGS)
	wiring.next_seed = 11
	wiring.open(&"court_1")
	await ticks(1)
	var kinds := shown.back() as VersusModeMenu
	check(kinds.offer_shown(), "The first time Kiểu đấu asks whether to learn first")
	(kinds.get_node("%OfferYes") as Button).pressed.emit()
	await ticks(1)
	var menu := shown.back() as VersusTutorialMenu
	check(menu != null and not menu.chapter_finished(0), "Học chơi opens the chapter screen")
	menu.chapter_chosen.emit(0)
	await ticks(1)
	var tutorial := shown.back() as VersusTutorial
	check(tutorial != null and tutorial.chapter == 0, "A chapter opens its lessons")
	tutorial.chapter_completed.emit(0)
	check_eq(wiring.chapters_done(), [0], "A finished chapter is kept")
	check_eq(LocalSettings.new(TEST_SETTINGS).value("basketball", "tutorial_chapters", []), [0], "on this device")
	tutorial.chapters_requested.emit()
	await ticks(1)
	check((shown.back() as VersusTutorialMenu).chapter_finished(0), "The chapter screen marks it Đã xong")
	(shown.back() as VersusTutorialMenu).chapter_chosen.emit(2)
	await ticks(1)
	(shown.back() as VersusTutorial).match_requested.emit()
	await ticks(1)
	check(shown.back() is VersusDifficulty and wiring.mode == &"npc_1v1", "Vào trận goes to the difficulty of Đấu NPC 1v1")
	wiring.open(&"court_1")
	await ticks(1)
	check(not (shown.back() as VersusModeMenu).offer_shown(), "Kiểu đấu asks only once")
	(shown.back().get_node("%Tutorial") as Button).pressed.emit()
	await ticks(1)
	(shown.back() as VersusTutorialMenu).chapter_chosen.emit(1)
	await ticks(1)
	(shown.back() as VersusTutorial).exit_requested.emit()
	await ticks(1)
	check(shown.back() is VersusModeMenu, "Thoát comes back to Kiểu đấu")
	var bare := VersusWiring.new(swap)
	bare.open(&"court_1")
	await ticks(1)
	check(not (shown.back() as VersusModeMenu).offer_shown(), "Without settings it does not ask")
	swap.call(null)
	host.queue_free()
	await ticks(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))


## Thử 30 giây: one basket, one stance, then a match against Dễ at once.
func _test_quick() -> void:
	var tutorial := _tutorial()
	await ticks(1)
	var chapters := record(tutorial.chapter_completed)
	var asked := record(tutorial.match_requested)
	tutorial.start_quick(3)
	check_eq(tutorial.lessons.map(func(lesson: TutorialLesson) -> StringName: return lesson.id), Array(VersusTutorial.QUICK_LESSONS), "Thử 30 giây: the shot and the stance")
	check_eq((tutorial.get_node("%Step") as Label).text, "Thử nhanh · Bài 1/2", "Thử nhanh · Bài 1/2")
	check_eq(tutorial.lessons[0].goal_count, 1, "One basket is enough")
	check(COURSE.lessons.any(func(lesson: TutorialLesson) -> bool: return lesson.id == &"l_jump_shot" and lesson.goal_count > 1), "The course's own lesson still asks for more")
	var spent := 0
	for i in 2:
		tutorial.skip_demo()
		tutorial.player_source = TutorBot.new(tutorial.lesson().demo, 0)
		tutorial.replay_demo()
		tutorial.skip_demo()
		spent += _until(tutorial, func() -> bool: return tutorial.phase == VersusTutorial.Phase.DONE or tutorial.index > i, 2400)
	check(tutorial.phase == VersusTutorial.Phase.DONE, "Both are done")
	check(spent <= 30 * 60, "in 30 seconds without the demos (%.1f s)" % (spent / 60.0))
	check(chapters.is_empty(), "No chapter counts as finished")
	check_eq([(tutorial.get_node("%DoneTitle") as Label).text, (tutorial.get_node("%Play") as Button).text], [VersusTutorial.QUICK_DONE, VersusTutorial.QUICK_PLAY], "Its card offers Đấu ngay")
	check(root.gui_get_focus_owner() == tutorial.get_node("%Play") and not (tutorial.get_node("%Next") as Control).visible, "with the focus, and no Chương tiếp")
	(tutorial.get_node("%Play") as Button).pressed.emit()
	check_eq(asked.size(), 1, "Đấu ngay asks for a match")
	tutorial.queue_free()
	await ticks(1)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var host := Control.new()
	host.size = Vector2(640, 360)
	root.add_child(host)
	var shown: Array[Control] = []
	var swap := func(screen: Control) -> void:
		for child in host.get_children():
			host.remove_child(child)
			child.queue_free()
		if screen != null:
			host.add_child(screen)
			shown.append(screen)
	var wiring := VersusWiring.new(swap)
	wiring.settings = LocalSettings.new(TEST_SETTINGS)
	wiring.open(&"court_1")
	await ticks(1)
	(shown.back().get_node("%OfferQuick") as Button).pressed.emit()
	await ticks(1)
	var quick := shown.back() as VersusTutorial
	check(quick != null and quick.quick, "Kiểu đấu's Thử 30 giây opens it")
	quick.match_requested.emit()
	await ticks(1)
	check(shown.back() is VersusScreen and wiring.difficulty == &"easy" and wiring.mode == &"npc_1v1", "Đấu ngay is a match against Dễ at once")
	check_eq(wiring.chapters_done(), [], "and no chapter is kept as finished")
	swap.call(null)
	host.queue_free()
	await ticks(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
