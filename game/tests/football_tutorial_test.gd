extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/football_tutorial_test.gd
## PD-066: Học chơi of head football. The course has 2 chapters of 4 lessons with their copy and keys; every lesson
## is passed by its own demo (so each demo plays the move by the current physics), and a player who presses nothing
## misses every lesson that asks for a key. The lesson screen (the basketball panel over the football match): XEM
## MẪU then ĐẾN LƯỢT BẠN, the key caps lit while the demo presses them, Thử lại! and the hint after three misses, the
## praise, the next lesson, the chapter's end card; Enter skips a demo, Esc opens the lesson's pause. FootballWiring
## keeps the chapters finished on this device. Thử một cú sút: every press while a shot is on shows scores, a miss brings
## the ball back at once, and its goal leads into a match. Two kicks in a row that meet no ball say what to do.

const COURSE: TutorialCourse = preload("res://data/minigames/head_football/football_course.tres")
const TUTORIAL_SCENE := "res://scenes/minigames/head_football/football_tutorial.tscn"
const TEST_SETTINGS := "user://test_football_tutorial_settings.cfg"
const GOALS: Array[StringName] = [&"goal", &"over", &"header", &"trap", &"kick_style", &"save"]
const KEYS: PackedStringArray = ["A", "D", "W", "J", "I"]
## Lessons a player who presses nothing passes anyway: a trap is standing still, a header is the ball meeting the head.
const IDLE_PASSES: Array[StringName] = [&"l_fb_header", &"l_fb_trap"]
## The longest a lesson may take its demo to pass (ticks).
const PASS_LIMIT := 1200
const DT := 1.0 / 60.0


func run_tests() -> void:
	_test_course()
	_test_demos_pass()
	_test_idle_player_misses()
	await _test_lesson_screen()
	await _test_misses_and_pause()
	await _test_wiring()
	_test_first_shot_always_scores()
	await _test_first_shot_screen()
	await _test_extra_drills()
	await _test_shot_word()
	await _test_whiff_tips()
	check(true, "Ran to the end")


func _test_course() -> void:
	check_eq(COURSE.chapter_count(), 2, "Two chapters")
	check_eq(COURSE.chapters, PackedStringArray(["Cơ bản", "Nâng cao"]), "Cơ bản, Nâng cao")
	check_eq([COURSE.lessons_of(0).size(), COURSE.lessons_of(1).size()], [4, 4], "4 lessons a chapter")
	var ids := {}
	for lesson in COURSE.lessons:
		ids[lesson.id] = true
		check(String(lesson.id).begins_with("l_fb_"), "%s: a stable l_fb_ id" % lesson.id)
		check(not lesson.title.is_empty() and not lesson.instruction.is_empty() and not lesson.hint.is_empty() \
				and not lesson.praise.is_empty() and not lesson.goal_label.is_empty(), "%s: title, instruction, hint, praise and goal" % lesson.id)
		check(lesson.goal in GOALS and lesson.goal_count >= 1, "%s: a goal the rules know" % lesson.id)
		check(not lesson.keys.is_empty() and Array(lesson.keys).all(func(key: String) -> bool: return key in KEYS),
				"%s: its keys %s" % [lesson.id, lesson.keys])
		check(String(lesson.demo).begins_with("fb_"), "%s: a drill" % lesson.id)
	check_eq(ids.size(), 8, "The ids are unique")


## Plays `lesson` with `keys` (rules -> mask) on seat 0 until it is passed or `limit` ticks go by, staging again 40
## ticks after each decided try. Returns the rules.
func _play(lesson: TutorialLesson, keys: Callable, limit: int) -> FootballTutorialRules:
	var rules := FootballTutorialRules.new(lesson)
	rules.stage()
	var wait := -1
	var ticks_run := 0
	while ticks_run < limit and not rules.is_passed():
		ticks_run += 1
		rules.sim.step(keys.call(rules) as int, 0)
		rules.watch()
		if rules.decided and wait < 0:
			wait = 40
		elif wait > 0:
			wait -= 1
			if wait == 0:
				wait = -1
				rules.stage()
	return rules


func _test_demos_pass() -> void:
	for lesson in COURSE.lessons:
		var rules := _play(lesson, func(r: FootballTutorialRules) -> int: return r.demo_keys(), PASS_LIMIT)
		check(rules.is_passed() and rules.fails == 0, "%s: its demo passes it at the first try (%d misses)" % [lesson.id, rules.fails])


func _test_idle_player_misses() -> void:
	for lesson in COURSE.lessons:
		if lesson.id in IDLE_PASSES:
			continue
		var limit := (FootballTutorialRules.ATTEMPT_TICKS + 40) * FootballTutorialRules.HINT_AFTER + 10
		var rules := _play(lesson, func(_r: FootballTutorialRules) -> int: return 0, limit)
		check(not rules.is_passed() and rules.hint_shown(), "%s: a player who presses nothing misses it (%d misses)" % [lesson.id, rules.fails])


func _tutorial() -> FootballTutorial:
	var tutorial := (load(TUTORIAL_SCENE) as PackedScene).instantiate() as FootballTutorial
	root.add_child(tutorial)
	tutorial.screen.set_physics_process(false)
	return tutorial


func _step(tutorial: FootballTutorial, count: int) -> void:
	for i in count:
		tutorial.screen._physics_process(DT)


## Steps until `done` is true (at most `limit` frames); returns the frames stepped.
func _until(tutorial: FootballTutorial, done: Callable, limit: int) -> int:
	var frames := 0
	while frames < limit and not done.call():
		_step(tutorial, 1)
		frames += 1
	return frames


func _phase_text(tutorial: FootballTutorial) -> String:
	return (tutorial.get_node("%Phase") as Label).text


func _test_lesson_screen() -> void:
	var tutorial := _tutorial()
	await ticks(1)
	var chapters := record(tutorial.chapter_completed)
	tutorial.start(0)
	check(tutorial.screen.tutorial and tutorial.screen.ai == null, "The lessons run on the match screen, with a still opponent")
	check_eq((tutorial.screen.get_node("%WinLabel") as Label).text, "Học chơi", "The clock says Học chơi")
	check_eq((tutorial.get_node("%Step") as Label).text, "Chương 1 · Bài 1/4", "The panel says the chapter and the lesson")
	check_eq((tutorial.get_node("%Title") as Label).text, COURSE.lessons[0].title, "and its title")
	check(tutorial.phase == FootballTutorial.Phase.DEMO and _phase_text(tutorial) == FootballTutorial.DEMO_LABEL, "The demo first: XEM MẪU")
	var caps := (tutorial.get_node("%Keys") as Node).get_children()
	check_eq(caps.map(func(cap: Node) -> String: return cap.get("text")), Array(COURSE.lessons[0].keys), "The lesson's key caps")
	var lit := false
	for i in 60:
		_step(tutorial, 1)
		lit = lit or caps.any(func(cap: Node) -> bool: return (cap as Control).modulate == Color.WHITE)
	check(lit, "the keys light up as the demo presses them")
	var frames := _until(tutorial, func() -> bool: return tutorial.phase == FootballTutorial.Phase.PLAY, FootballTutorial.DEMO_TICKS + 100)
	check(tutorial.phase == FootballTutorial.Phase.PLAY and _phase_text(tutorial) == FootballTutorial.PLAY_LABEL,
			"Then ĐẾN LƯỢT BẠN (after %d frames)" % frames)
	check(not tutorial.screen.demo.is_valid(), "and the keys drive the player's athlete")
	check_eq((tutorial.get_node("%Progress") as Label).text, "%s: 0/1" % COURSE.lessons[0].goal_label, "The goal's count starts at 0")
	# The player plays each lesson with its own demo from now on.
	tutorial.autoplay = true
	var opened := tutorial.index
	tutorial.skip_demo()
	_until(tutorial, func() -> bool: return tutorial.phase == FootballTutorial.Phase.PASSED, 600)
	check(tutorial.phase == FootballTutorial.Phase.PASSED and tutorial.feedback() == tutorial.lesson().praise, "The goal met: the praise")
	check(&"ding" in tutorial.screen.pitch.audio.played, "and the chime")
	_until(tutorial, func() -> bool: return tutorial.index != opened, FootballTutorial.PASS_TICKS + 5)
	check(tutorial.index == 1 and tutorial.phase == FootballTutorial.Phase.DEMO, "Then the next lesson opens with its demo")
	for i in range(1, 4):
		_until(tutorial, func() -> bool: return tutorial.phase == FootballTutorial.Phase.DONE or tutorial.index > i, 2400)
		check(tutorial.index > i or tutorial.phase == FootballTutorial.Phase.DONE, "%s is passed" % COURSE.lessons_of(0)[i].id)
	check(tutorial.phase == FootballTutorial.Phase.DONE and (tutorial.get_node("%Done") as Control).visible, "After the last lesson the chapter's card shows")
	check(chapters == [[0]], "and the chapter is reported finished")
	check(tutorial.screen.paused and (tutorial.get_node("%Next") as Button).visible, "the match stands still; Chương tiếp is offered")
	check_eq((tutorial.get_node("%DoneTitle") as Label).text, "Xong chương 1 · Cơ bản", "Xong chương 1")
	check_eq((tutorial.get_node("%DoneLine") as Label).text, "Tiếp theo: chương 2 · Nâng cao", "Tiếp theo: chương 2")
	var asked := record(tutorial.match_requested)
	(tutorial.get_node("%Play") as Button).pressed.emit()
	check_eq(asked.size(), 1, "Vào trận asks for a match")
	(tutorial.get_node("%Next") as Button).pressed.emit()
	check(tutorial.chapter == 1 and tutorial.index == 0 and not tutorial.screen.paused and not (tutorial.get_node("%Done") as Control).visible,
			"Chương tiếp opens chapter 2 at its first lesson")
	check_eq((tutorial.get_node("%Step") as Label).text, "Chương 2 · Bài 1/4", "Chương 2 · Bài 1/4")
	for i in 4:
		_until(tutorial, func() -> bool: return tutorial.phase == FootballTutorial.Phase.DONE or tutorial.index > i, 2400)
		check(tutorial.index > i or tutorial.phase == FootballTutorial.Phase.DONE, "%s is passed" % COURSE.lessons_of(1)[i].id)
	check(chapters == [[0], [1]] and not (tutorial.get_node("%Next") as Button).visible, "Chapter 2 finished: no Chương tiếp")
	check_eq((tutorial.get_node("%DoneLine") as Label).text, FootballTutorial.ALL_DONE_LINE, "and the course is done")
	tutorial.queue_free()
	await ticks(1)


func _test_misses_and_pause() -> void:
	var tutorial := _tutorial()
	await ticks(1)
	tutorial.start(0)
	await tap_action(&"ui_accept")
	check(tutorial.phase == FootballTutorial.Phase.PLAY, "Enter skips the demo")
	var said := false
	for i in FootballTutorialRules.ATTEMPT_TICKS + 20:
		_step(tutorial, 1)
		said = said or tutorial.feedback() == FootballTutorial.RETRY
	check(said and tutorial.rules.fails >= 1, "A missed try says Thử lại! (%d misses)" % tutorial.rules.fails)
	_until(tutorial, func() -> bool: return tutorial.rules.fails >= FootballTutorialRules.HINT_AFTER, 3000)
	_step(tutorial, 1)
	var hint := tutorial.get_node("%Hint") as Label
	check(hint.visible and hint.text.ends_with(tutorial.lesson().hint), "After three misses the hint shows")
	await tap_action(&"pause")
	check(tutorial.is_paused() and tutorial.screen.paused, "Esc opens the lesson's pause and stops the match")
	var tick := tutorial.screen.sim.ticks_left
	var ball := tutorial.screen.sim.ball
	_step(tutorial, 5)
	check(tutorial.screen.sim.ball == ball and tutorial.screen.sim.ticks_left == tick, "Paused, the match does not step")
	check(tutorial.get_node("%Resume") == root.gui_get_focus_owner(), "on Tiếp tục")
	(tutorial.get_node("%Replay") as Button).pressed.emit()
	check(not tutorial.is_paused() and tutorial.phase == FootballTutorial.Phase.DEMO, "Xem mẫu lại plays the demo again")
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


func _test_wiring() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	var host := Control.new()
	host.size = Vector2(640, 360)
	root.add_child(host)
	var modes := ModeController.new()
	var wiring := FootballWiring.new(modes, host)
	wiring.settings = LocalSettings.new(TEST_SETTINGS)
	check(wiring.open(&"pitch_test"), "The pitch opens")
	await ticks(1)
	check((wiring.screen as VersusModeMenu).get_node("%Offer").visible, "The first time, Lần đầu chơi bóng đá? is asked")
	wiring.open_tutorial()
	await ticks(1)
	var menu := wiring.screen as VersusTutorialMenu
	check(menu != null and not menu.chapter_finished(0), "Học chơi: nothing finished yet")
	menu.chapter_chosen.emit(0)
	await ticks(1)
	var tutorial := wiring.screen as FootballTutorial
	check(tutorial != null and tutorial.chapter == 0, "A chapter opens its lessons")
	tutorial.chapter_completed.emit(0)
	check_eq(wiring.chapters_done(), [0], "A finished chapter is kept")
	check_eq(Array(LocalSettings.new(TEST_SETTINGS).value("football", "tutorial_chapters", [])), [0], "on this device")
	tutorial.chapters_requested.emit()
	await ticks(1)
	check((wiring.screen as VersusTutorialMenu).chapter_finished(0), "The chapter screen marks it Đã xong")
	wiring.close()
	check(modes.is_exploring(), "Closing gives the campus back")
	wiring.open(&"pitch_test")
	await ticks(1)
	check(not (wiring.screen as VersusModeMenu).get_node("%Offer").visible, "The question is asked only once")
	wiring.close()
	host.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	await ticks(1)


## The kick pressed on tick `press` of Thử một cú sút: [was a shot on show then, did it pass].
func _first_shot(press: int) -> Array:
	var rules := FootballTutorialRules.new(FootballTutorial.FIRST_SHOT_COURSE.lessons[0])
	rules.stage()
	for tick in press:
		rules.sim.step(0, 0)
		rules.watch()
	var shown := rules.sim.preview_kick(0, 0, 0) != null
	for tick in 220:
		rules.sim.step(FootballPlayer.Action.KICK if tick == 0 else 0, 0)
		rules.watch()
		if rules.decided or rules.is_passed():
			break
	return [shown, rules.is_passed()]


func _test_first_shot_always_scores() -> void:
	var shown := 0
	var missed := PackedInt32Array()
	var early := _first_shot(5)
	check(early == [false, false], "Thử một cú sút: a press before the ball is there misses")
	for press in range(6, 500):
		var result := _first_shot(press)
		if result[0]:
			shown += 1
			if not result[1]:
				missed.append(press)
	check(shown > 400 and missed.is_empty(), "Every press while the shot shows scores (%d ticks, missed %s)" % [shown, missed])


func _tap_kick(tutorial: FootballTutorial) -> void:
	tutorial.screen._pressed_between_ticks |= FootballPlayer.Action.KICK
	_step(tutorial, 1)


func _test_first_shot_screen() -> void:
	var tutorial := _tutorial()
	await ticks(1)
	tutorial.start_first_shot()
	var chapters := record(tutorial.chapter_completed)
	var asked := record(tutorial.match_requested)
	check(tutorial.phase == FootballTutorial.Phase.PLAY, "Thử một cú sút has no demo: the player's turn at once")
	check_eq((tutorial.get_node("%Title") as Label).text, "Thử một cú sút", "It is titled so")
	check_eq((tutorial.get_node("%Step") as Label).text, FootballTutorial.FIRST_SHOT_STEP, "and is no lesson of a chapter")
	check_eq((tutorial.get_node("%Keys").get_child(0) as KeyCap).text, "J", "The key is J")
	_step(tutorial, 4)
	_tap_kick(tutorial)
	_until(tutorial, func() -> bool: return tutorial.rules.fails > 0, 60)
	check(tutorial.rules.fails == 1 and tutorial.feedback() == FootballTutorial.RETRY, "A whiff is a miss at once")
	var back := _until(tutorial, func() -> bool: return not tutorial.rules.decided, 60)
	check(back <= FootballTutorial.FIRST_SHOT_RESTAGE_TICKS + 2, "and the ball is back after about 1/4 s (%d ticks)" % back)
	_step(tutorial, 4)
	_tap_kick(tutorial)
	_until(tutorial, func() -> bool: return tutorial.rules.fails > 1, 60)
	check_eq(tutorial.feedback(), FootballTutorialRules.TIP_CLOSER, "The second whiff in a row says Tiến gần bóng")
	_until(tutorial, func() -> bool: return tutorial.screen.pitch.ready_ticks > 0, 200)
	check(tutorial.screen.pitch.ready_ticks > 0, "The ring shows when the ball can be shot")
	_tap_kick(tutorial)
	_until(tutorial, func() -> bool: return tutorial.phase == FootballTutorial.Phase.DONE, 300)
	check(tutorial.phase == FootballTutorial.Phase.DONE and (tutorial.get_node("%Done") as Control).visible, "Shot then, it scores and the card shows")
	check_eq((tutorial.get_node("%DoneTitle") as Label).text, FootballTutorial.FIRST_SHOT_DONE, "Bạn vừa ghi bàn!")
	var play := tutorial.get_node("%Play") as Button
	check(play.text == "Vào trận 60 giây" and play == root.gui_get_focus_owner(), "Vào trận 60 giây has the focus (%s)" % root.gui_get_focus_owner())
	var more := tutorial.get_node("%Next") as Button
	check(more.visible and more.text == "Tập thêm 2 bài" and more.get_index() > play.get_index(), "Tập thêm 2 bài is offered under it")
	check(chapters.is_empty(), "It finishes no chapter")
	play.pressed.emit()
	check_eq(asked.size(), 1, "It asks for a match")
	var exits := record(tutorial.exit_requested)
	await tap_action(&"pause")
	check_eq(exits.size(), 1, "Esc on the card goes back to Kiểu đấu")
	tutorial.queue_free()
	await ticks(1)


## Tập thêm: the two drills after Thử một cú sút, by their demos and from the end card.
func _test_extra_drills() -> void:
	var drills := FootballTutorial.FIRST_SHOT_COURSE.lessons_of(1)
	check_eq(drills.map(func(l: TutorialLesson) -> String: return l.title), ["Sút dưới xà", "Cứu bóng sát xà"], "The two drills")
	for lesson in drills:
		check(lesson.goal in GOALS and Array(lesson.keys).all(func(key: String) -> bool: return key in KEYS)
				and not lesson.hint.is_empty() and not lesson.touch_instruction.is_empty(), "%s: its goal, keys and copy" % lesson.id)
		var shown := _play(lesson, func(r: FootballTutorialRules) -> int: return r.demo_keys(), PASS_LIMIT)
		check(shown.is_passed() and shown.fails == 0, "%s: its demo passes it (%d misses)" % [lesson.id, shown.fails])
		var idle := _play(lesson, func(_r: FootballTutorialRules) -> int: return 0, 1200)
		check(not idle.is_passed() and idle.hint_shown(), "%s: pressing nothing misses it" % lesson.id)
	# Under the bar: a kick while the ball is up by the body goes over, and one once it lies on the grass goes in.
	var kick_at := func(press: int) -> FootballTutorialRules:
		var rules := FootballTutorialRules.new(drills[0])
		rules.stage()
		for tick in press + 120:
			rules.sim.step(FootballPlayer.Action.KICK if tick == press else 0, 0)
			rules.watch()
			if rules.decided:
				break
		return rules
	check(range(0, 25, 4).all(func(press: int) -> bool: return kick_at.call(press).fails == 1), "Under the bar: shot at once, it goes over")
	check(range(110, 160, 10).all(func(press: int) -> bool: return kick_at.call(press).is_passed()), "shot off the grass, it goes in")
	# From the end card: never a round with the server, and the ball is back at once after a miss.
	var tutorial := _tutorial()
	await ticks(1)
	tutorial.start_first_shot()
	var chapters := record(tutorial.chapter_completed)
	var asked := record(tutorial.match_requested)
	tutorial.next_lesson()
	(tutorial.get_node("%Next") as Button).pressed.emit()
	check(tutorial.phase == FootballTutorial.Phase.DEMO and tutorial.lesson() == drills[0] and not tutorial.screen.paused,
			"Tập thêm 2 bài opens Sút dưới xà with its demo")
	check_eq((tutorial.get_node("%Step") as Label).text, "Tập thêm · Bài 1/2", "Tập thêm · Bài 1/2")
	tutorial.skip_demo()
	_step(tutorial, 2)
	_tap_kick(tutorial)
	_until(tutorial, func() -> bool: return tutorial.rules.fails > 0, 200)
	check(tutorial.rules.fails == 1 and tutorial.feedback() == FootballTutorial.RETRY, "Shot over the bar: Thử lại!")
	var back := _until(tutorial, func() -> bool: return not tutorial.rules.decided, 60)
	check(back <= FootballTutorial.FIRST_SHOT_RESTAGE_TICKS + 2, "and the ball is back at once (%d ticks)" % back)
	tutorial.autoplay = true
	tutorial.skip_demo()
	_until(tutorial, func() -> bool: return tutorial.index == 1, 1200)
	check(tutorial.index == 1 and tutorial.phase == FootballTutorial.Phase.DEMO, "Then Cứu bóng sát xà")
	tutorial.skip_demo()
	_until(tutorial, func() -> bool: return tutorial.phase == FootballTutorial.Phase.DONE, 1200)
	check_eq((tutorial.get_node("%DoneTitle") as Label).text, FootballTutorial.EXTRA_DONE, "Both passed: the card says so")
	check(not (tutorial.get_node("%Next") as Button).visible and tutorial.get_node("%Play") == root.gui_get_focus_owner(),
			"with Vào trận 60 giây in focus and no more drills")
	check(chapters.is_empty() and asked.is_empty(), "No chapter is marked and no match asked for")
	tutorial.queue_free()
	await ticks(1)


## The word by the ball on the player's turn: how a kick now would fly.
func _test_shot_word() -> void:
	var sim := FootballMatch.new(FootballMatch.VariantMode.WOW, FootballMatch.Scenario.MATCH, false, true)
	var me := sim.players[0]
	sim.players[1].feet.x = 60
	me.feet.x = 300
	# [where the ball is from the feet, the player's x, the word].
	for case: Array in [[Vector2(44, -8), 300.0, FootballTutorial.SHOT_DRIVE], [Vector2(22, -8), 300.0, FootballTutorial.SHOT_LOFT],
			[Vector2(200, -8), 300.0, ""]]:
		me.feet.x = case[1]
		sim.ball = me.feet + case[0]
		sim.velocity = Vector2.ZERO
		check_eq(FootballTutorial.shot_word(sim, 0), case[2], "The ball %s from the feet: %s" % [case[0], case[2]])
	# Every word of the bouncing ball against the kick it announces.
	var wrong := PackedStringArray()
	var said := {}
	for press in range(1, 100, 3):
		var rules := FootballTutorialRules.new(FootballTutorial.FIRST_SHOT_COURSE.lessons_of(1)[0])
		var shot := rules.stage()
		for tick in press:
			shot.step(0, 0)
		var word := FootballTutorial.shot_word(shot, 0)
		said[word] = true
		var wall := false
		for tick in FootballTutorial.SHOT_LOOKAHEAD:
			shot.step(FootballPlayer.Action.KICK if tick == 0 else 0, 0)
			wall = wall or shot._off_wall
		if wall != (word == FootballTutorial.SHOT_WALL):
			wrong.append("%d: %s" % [press, word])
	check(wrong.is_empty() and said.has(FootballTutorial.SHOT_WALL) and said.has(FootballTutorial.SHOT_LOFT),
			"Có thể bật biên is said of the kicks that do, and of no other (%s)" % wrong)
	var tutorial := _tutorial()
	await ticks(1)
	tutorial.start(0)
	_step(tutorial, 8)
	check_eq(tutorial.shot_hint(), "", "No word during the demo")
	tutorial.skip_demo()
	_step(tutorial, 3)
	var label := tutorial.get_node("%ShotHint") as Control
	check(tutorial.shot_hint() == FootballTutorial.SHOT_DRIVE and label.visible, "The player's turn: Sút căng by the ball (%s)" % tutorial.shot_hint())
	check(label.get_global_rect().position.distance_to(tutorial.screen.pitch.shown_ball) < 30.0
			and Rect2(0, 0, 640, 360).encloses(label.get_global_rect()), "next to it, on screen")
	_tap_kick(tutorial)
	_step(tutorial, 12)
	check(tutorial.shot_hint() == "" and not label.visible, "Gone once it is shot")
	tutorial.queue_free()
	await ticks(1)
	# A real match has none: the word belongs to the lessons' screen.
	var game := (load("res://scenes/minigames/head_football/football_versus.tscn") as PackedScene).instantiate()
	check(game.get_node_or_null("%ShotHint") == null, "A real match has no such word")
	game.free()


func _test_whiff_tips() -> void:
	var lesson := COURSE.lessons[0]
	var rules := FootballTutorialRules.new(lesson)
	var sim := rules.stage()
	var whiff := func(at: Vector2) -> void:
		# The swing, then the recovery from the miss.
		for tick in 40:
			sim.ball = at
			sim.velocity = Vector2.ZERO
			sim.step(FootballPlayer.Action.KICK if tick == 0 else 0, 0)
			rules.watch()
	var me := sim.players[0]
	var far := me.feet + Vector2(200, -FootballMatch.BALL)
	var high := me.head() + Vector2(30, -120)
	whiff.call(far)
	check(rules.whiffs == 1 and rules.whiff_tip == FootballTutorialRules.TIP_CLOSER, "A kick at a ball far off: Tiến gần bóng")
	whiff.call(high)
	check(rules.whiffs == 2 and rules.whiff_tip == FootballTutorialRules.TIP_WAIT, "A kick under a high ball: Đợi bóng rơi")
	rules.stage()
	check_eq(rules.whiffs, 2, "The drill staged again keeps the count")
	sim = rules.sim
	me = sim.players[0]
	sim.ball = me.feet + Vector2(46, -FootballMatch.BALL)
	sim.velocity = Vector2.ZERO
	for tick in 14:
		sim.step(FootballPlayer.Action.KICK if tick == 0 else 0, 0)
		rules.watch()
	check_eq(rules.whiffs, 0, "A kick that meets the ball starts the count again")
	rules.whiffs = 2
	rules.clear()
	check_eq(rules.whiffs, 0, "and so does the next turn")
