class_name VersusTutorial
extends Control
## Học chơi (G8T-5, PD-065): the lessons of one chapter of the course (TutorialCourse) on a versus match screen
## (VersusScreen.start_tutorial). Each lesson: XEM MẪU, the computer plays the move on the player's athlete (a
## TutorBot) in the staged drill; then ĐẾN LƯỢT BẠN, the player does it with the keys until the goal is met
## (TutorialRules). A try that misses says Thử lại! and the drill is staged again; after HINT_AFTER misses the lesson's
## hint shows. A met goal shows a tick and the praise, then the next lesson. After the chapter's last lesson a card
## offers the next chapter, a match or the chapter screen.
## The panel at the top: Chương · Bài, the title, XEM MẪU or ĐẾN LƯỢT BẠN, the move's key caps (lit while pressed,
## also in the demo), the instruction, the goal's count and the hint. Esc opens the lesson's pause: Tiếp tục, Xem mẫu
## lại, Bỏ qua bài, Chọn chương, Thoát; Enter (ui_accept) skips a demo. A view only: VersusWiring listens to its signals and keeps the progress.

signal chapter_completed(chapter: int)
signal chapters_requested
signal match_requested
signal exit_requested

const COURSE: TutorialCourse = preload("res://data/minigames/basketball/tutorial_course.tres")
const DEMO_LABEL := "XEM MẪU · Enter bỏ qua"
const DEMO_LABEL_TOUCH := "XEM MẪU"
const PLAY_LABEL := "ĐẾN LƯỢT BẠN"
const STEP_FORMAT := "Chương %d · Bài %d/%d"
const PROGRESS_FORMAT := "%s: %d/%d"
const HINT_FORMAT := "Mẹo: %s"
const RETRY := "Thử lại!"
const DONE_FORMAT := "Xong chương %d · %s"
const DONE_LINE := "Tiếp theo: chương %d · %s"
## Thử 30 giây: the lessons it takes from the course (one success each) and what its card says.
const QUICK_LESSONS: Array[StringName] = [&"l_jump_shot", &"l_stance"]
const QUICK_STEP_FORMAT := "Thử nhanh · Bài %d/%d"
const QUICK_GOAL := "Ghi 1 bàn"
const QUICK_DONE := "Bạn biết ném và chặn rồi!"
const QUICK_DONE_LINE := "Đấu với máy mức Dễ, hoặc học thêm 10 động tác khác."
const QUICK_PLAY := "Đấu ngay"
const ALL_DONE_LINE := "Bạn đã học đủ mọi động tác. Vào trận thôi!"
## Ticks after a try is decided before the drill is staged again, after the goal is met before the next lesson, and
## the longest a demo plays.
const RESTAGE_TICKS := 50
const PASS_TICKS := 100
const DEMO_TICKS := 420
## How long a word (the praise, Thử lại!) stays, the tick's pixel scale and the gap under the panel.
const FLASH_TICKS := 70
const CHECK_SCALE := 3
const FEEDBACK_GAP := 6.0
## A key cap not pressed now is drawn faded.
const KEY_DIM := Color(1, 1, 1, 0.5)
const KEY_BITS := {"W": Intent.JUMP, "J": Intent.THROW, "S": Intent.DOWN, "Shift": Intent.DASH, "I": Intent.SUPER}
const TOUCH_KEYS := {"A": "←", "D": "→", "W": "Nhảy", "S": "Thủ", "Shift": "Lướt", "I": "Siêu"}
const GOOD := Color("a4bb72")
const BAD := Color("e5ac69")
const DEMO_COLOUR := Color("e5ac69")
const PLAY_COLOUR := Color("a4bb72")
const INK := Color("222034")
## The tick, pointing up-right ("#" pixels).
const CHECK: PackedStringArray = [
	".......##",
	"......##.",
	".....##..",
	"##..##...",
	".####....",
	"..##.....",
]

enum Phase { DEMO, PLAY, PASSED, DONE }

var course: TutorialCourse = COURSE
var chapter: int = 0
## Thử 30 giây instead of a chapter.
var quick: bool = false
var lessons: Array[TutorialLesson] = []
## The lesson on show.
var index: int = 0
var phase: Phase = Phase.DEMO
var rules: TutorialRules
var demo_bot: TutorBot
var opponent_bot: TutorBot
## The player's input source in its turn: null for the keys (LocalInput); a test plays it with a TutorBot.
var player_source: Variant = null
## Ticks until the drill is staged again or the next lesson opens (-1: none pending), and how long the demo has run.
var _wait: int = -1
var _demo_ticks: int = 0
var _flash: String = ""
var _flash_good: bool = false
var _flash_ticks: int = 0
var _touch_enabled: bool = false

@onready var screen: VersusScreen = %Screen


func _ready() -> void:
	(%Feedback as Control).draw.connect(_draw_feedback)
	(%Resume as Button).pressed.connect(resume)
	(%Replay as Button).pressed.connect(func() -> void:
		resume()
		replay_demo())
	(%Skip as Button).pressed.connect(func() -> void:
		resume()
		next_lesson())
	(%Chapters as Button).pressed.connect(chapters_requested.emit)
	(%Leave as Button).pressed.connect(exit_requested.emit)
	(%Next as Button).pressed.connect(func() -> void: start(chapter + 1))
	(%Play as Button).pressed.connect(match_requested.emit)
	(%DoneChapters as Button).pressed.connect(chapters_requested.emit)
	(%SkipDemo as Button).pressed.connect(skip_demo)
	(%PauseMenu as Control).hide()
	(%Done as Control).hide()
	_apply_touch_buttons()


## Adapts tutorial & quick-start action buttons (>= 44 px) and removes keyboard hints on touch screens.
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	if is_node_ready():
		_apply_touch_buttons()
		if not lessons.is_empty():
			_refresh_panel()


func _is_touch() -> bool:
	return _touch_enabled or TouchSettings.is_enabled(screen.settings if screen != null else null)


func _apply_touch_buttons() -> void:
	var on := _is_touch()
	for path: String in ["%SkipDemo", "%Resume", "%Replay", "%Skip", "%Chapters", "%Leave", "%Next", "%Play", "%DoneChapters"]:
		TouchUi.apply_min_height(get_node_or_null(path) as Control, on)


## Opens chapter `chapter_index` at its first lesson.
func start(chapter_index: int, rng_seed: int = 1) -> void:
	chapter = chapter_index
	quick = false
	_begin(course.lessons_of(chapter), rng_seed)


## Thử 30 giây: one basket with the meter, one dash stopped by the stance, then a match.
func start_quick(rng_seed: int = 1) -> void:
	quick = true
	var short: Array[TutorialLesson] = []
	for id in QUICK_LESSONS:
		for full in course.lessons:
			if full.id == id:
				var copy := full.duplicate() as TutorialLesson
				if copy.goal_count > 1:
					copy.goal_count = 1
					copy.goal_label = QUICK_GOAL
				short.append(copy)
	_begin(short, rng_seed)


func _begin(course_lessons: Array[TutorialLesson], rng_seed: int) -> void:
	lessons = course_lessons
	_apply_touch_buttons()
	(%Done as Control).hide()
	(%Panel as Control).show()
	if screen.sim == null:
		screen.start_tutorial(rng_seed)
		screen.stepped.connect(_on_stepped)
	screen.resume()
	open_lesson(0)


func lesson() -> TutorialLesson:
	return lessons[index]


func open_lesson(at: int) -> void:
	index = at
	if rules != null:
		rules.release()
	rules = TutorialRules.new(lesson(), screen.sim)
	rules.progressed.connect(_on_progressed)
	rules.passed.connect(_on_passed)
	rules.failed.connect(_on_failed)
	demo_bot = TutorBot.new(lesson().demo, 0)
	opponent_bot = TutorBot.new(lesson().opponent, 1)
	_build_keys()
	replay_demo()


## The demo of the lesson on show, from the start.
func replay_demo() -> void:
	phase = Phase.DEMO
	rules.clear()
	_stage()


## The next lesson, or the chapter's end.
func next_lesson() -> void:
	if index + 1 < lessons.size():
		open_lesson(index + 1)
		return
	phase = Phase.DONE
	screen.pause()
	if quick:
		_show_quick_done()
		return
	var last := chapter + 1 >= course.chapter_count()
	(%DoneTitle as Label).text = DONE_FORMAT % [chapter + 1, course.chapters[chapter]]
	(%DoneLine as Label).text = ALL_DONE_LINE if last else DONE_LINE % [chapter + 2, course.chapters[chapter + 1]]
	(%Next as Button).visible = not last
	(%Panel as Control).hide()
	(%Done as Control).show()
	(%Next as Button if not last else %Play as Button).grab_focus()
	screen.audio.play(&"cheer")
	chapter_completed.emit(chapter)


func _show_quick_done() -> void:
	(%DoneTitle as Label).text = QUICK_DONE
	(%DoneLine as Label).text = QUICK_DONE_LINE
	(%Next as Button).hide()
	(%Play as Button).text = QUICK_PLAY
	(%Play as Button).theme_type_variation = &"OnlinePrimary"
	(%Panel as Control).hide()
	(%Done as Control).show()
	(%Play as Button).grab_focus()
	screen.audio.play(&"cheer")


func pause() -> void:
	if phase == Phase.DONE or screen.paused:
		return
	screen.pause()
	(%PauseMenu as Control).show()
	(%Resume as Button).grab_focus()


func resume() -> void:
	(%PauseMenu as Control).hide()
	screen.resume()


## The player left the window or the tab: the lesson waits.
func _notification(what: int) -> void:
	if what in VersusScreen.LEFT_NOTICES and is_node_ready() and is_visible_in_tree() and screen.sim != null:
		pause()


func is_paused() -> bool:
	return (%PauseMenu as Control).visible


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or event.is_echo():
		return
	if phase == Phase.DEMO and not is_paused() and event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		skip_demo()
		return
	if not event.is_action_pressed(&"pause"):
		return
	get_viewport().set_input_as_handled()
	if phase == Phase.DONE:
		chapters_requested.emit()
	elif is_paused():
		resume()
	else:
		pause()


## Stages the drill again and hands the player's athlete to the demo or to the keys.
func _stage() -> void:
	rules.begin()
	demo_bot.reset()
	opponent_bot.reset()
	var player: Variant = player_source if player_source != null else screen.player_input()
	screen.inputs = [demo_bot if phase == Phase.DEMO else player, opponent_bot]
	screen.touch_allowed = phase == Phase.PLAY
	_wait = -1
	_demo_ticks = 0
	_refresh_panel()


func _on_stepped() -> void:
	rules.watch()
	if phase == Phase.DEMO:
		_demo_ticks += 1
		if _wait < 0 and (rules.decided or _demo_ticks >= DEMO_TICKS):
			_wait = RESTAGE_TICKS
	elif phase == Phase.PLAY and _wait < 0 and rules.decided:
		_wait = RESTAGE_TICKS
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			_after_wait()
	_flash_ticks = maxi(_flash_ticks - 1, 0)
	_refresh_panel()
	(%Feedback as Control).queue_redraw()


## The player's turn at once.
func skip_demo() -> void:
	phase = Phase.PLAY
	rules.clear()
	_stage()


func _after_wait() -> void:
	match phase:
		Phase.DEMO:
			skip_demo()
		Phase.PLAY:
			_stage()
		Phase.PASSED:
			next_lesson()


func _on_progressed(_count: int) -> void:
	if phase == Phase.PLAY and not rules.is_passed():
		_say("%d/%d" % [rules.count, lesson().goal_count], true)
		screen.audio.play(&"ding")


func _on_passed() -> void:
	if phase != Phase.PLAY:
		return
	phase = Phase.PASSED
	_wait = PASS_TICKS
	_say(lesson().praise, true)
	screen.audio.play(&"perfect")


func _on_failed(_fails: int) -> void:
	if phase == Phase.PLAY:
		_say(RETRY, false)


func _say(text: String, good: bool) -> void:
	_flash = text
	_flash_good = good
	_flash_ticks = FLASH_TICKS
	(%Feedback as Control).queue_redraw()


func _build_keys() -> void:
	var row := %Keys as HBoxContainer
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	for key in lesson().keys:
		var cap := KeyCap.new()
		cap.text = key
		cap.compact = true
		cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(cap)


func _refresh_panel() -> void:
	var current := lesson()
	var touch := _is_touch()
	(%Step as Label).text = QUICK_STEP_FORMAT % [index + 1, lessons.size()] if quick else STEP_FORMAT % [chapter + 1, index + 1, lessons.size()]
	(%Title as Label).text = current.title
	var demo := phase == Phase.DEMO
	var demo_text := DEMO_LABEL_TOUCH if touch else DEMO_LABEL
	(%Phase as Label).text = demo_text if demo else PLAY_LABEL
	(%Phase as Label).add_theme_color_override(&"font_color", DEMO_COLOUR if demo else PLAY_COLOUR)
	(%SkipDemo as Button).visible = demo
	(%Instruction as Label).text = current.touch_instruction if touch and not current.touch_instruction.is_empty() else current.instruction
	(%Progress as Label).text = PROGRESS_FORMAT % [current.goal_label, rules.count if not demo else 0, current.goal_count]
	(%Hint as Label).visible = not demo and rules.hint_shown() and not current.hint.is_empty()
	(%Hint as Label).text = HINT_FORMAT % (_touch_hint(current.hint, current) if touch else current.hint)
	var held: Intent = screen.last_intents[0] if not screen.last_intents.is_empty() else Intent.new()
	var caps := (%Keys as HBoxContainer).get_children()
	for i in caps.size():
		var key := current.keys[i]
		var cap := caps[i] as KeyCap
		var shown := _touch_key(key, current) if touch else key
		if cap.text != shown:
			cap.text = shown
		cap.modulate = Color.WHITE if key_pressed(key, held) else KEY_DIM


## Whether the key cap `key` is pressed in `held`.
static func key_pressed(key: String, held: Intent) -> bool:
	match key:
		"A":
			return held.move.x < 0.0
		"D":
			return held.move.x > 0.0
	return held.has(int(KEY_BITS.get(key, 0)))


## The word of the moment under the panel, after the tick for a success (one line, clear of the words over the heads).
func _draw_feedback() -> void:
	if _flash_ticks <= 0 or _flash.is_empty():
		return
	var canvas := %Feedback as Control
	var font := get_theme_font(&"font", VersusHud.FONT_TYPE)
	var font_size := get_theme_default_font_size()
	var box := OutlineLabel.chunky_size(font, _flash, font_size, VersusHud.WORD_SCALE)
	var check := Vector2(CHECK[0].length(), CHECK.size()) * CHECK_SCALE if _flash_good else Vector2.ZERO
	var gap := CHECK_SCALE * 3.0 if _flash_good else 0.0
	var left := roundf((canvas.size.x - check.x - gap - box.x) / 2.0)
	var top := (%Panel as Control).get_rect().end.y + FEEDBACK_GAP
	if _flash_good:
		var corner := Vector2(left, top + roundf((box.y - check.y) / 2.0))
		for pass_index in 2:
			for y in CHECK.size():
				for x in CHECK[y].length():
					if CHECK[y][x] != "#":
						continue
					var pixel := Rect2(corner + Vector2(x, y) * CHECK_SCALE, Vector2.ONE * CHECK_SCALE)
					canvas.draw_rect(pixel.grow(CHECK_SCALE) if pass_index == 0 else pixel, INK if pass_index == 0 else GOOD)
	OutlineLabel.draw_chunky(canvas, font, Vector2(left + check.x + gap, top), _flash, font_size, VersusHud.WORD_SCALE,
			GOOD if _flash_good else BAD)


## What the feedback says now (tests read it).
func feedback() -> String:
	return _flash if _flash_ticks > 0 else ""


static func _touch_key(key: String, current: TutorialLesson) -> String:
	if key == "J":
		return "Cướp" if current.goal in [&"steal", &"air_steal"] else "Ném"
	return str(TOUCH_KEYS.get(key, key))


static func _touch_hint(text: String, current: TutorialLesson) -> String:
	var j_name := "Cướp" if current.goal in [&"steal", &"air_steal"] else "Ném"
	return text \
			.replace("thả J ", "thả nút %s " % j_name) \
			.replace("Thả J ", "Thả nút %s " % j_name) \
			.replace("giữ J ", "giữ nút %s " % j_name) \
			.replace("bấm J", "chạm %s" % j_name) \
			.replace("Bấm I ", "Chạm Siêu ") \
			.replace("Giữ S ", "Giữ nút Thủ ") \
			.replace("giữ S,", "giữ Thủ,")
