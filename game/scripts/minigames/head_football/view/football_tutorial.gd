class_name FootballTutorial
extends Control
## Học chơi of head football (PD-066), the football copy of the basketball lessons (VersusTutorial, PD-065): the same
## panel over the match (Chương · Bài, the lesson's title, XEM MẪU / ĐẾN LƯỢT BẠN, its keys lit while held, the
## instruction, the progress and, after three misses, the hint), "Thử lại!" or the praise with a tick under it, its own
## pause (Tiếp tục, Xem mẫu lại, Bỏ qua bài, Chọn chương, Thoát) and the chapter's end card. Each lesson first plays
## its demo (the computer presses the keys on the player's athlete; Enter skips it), then the player's turn on the
## same drill, staged again after each miss. From the second kick in a row that meets no ball the word is what to do
## about it (Tiến gần bóng, Đợi bóng rơi). On the player's turn, while a shot is on, a small word by the ball says how it
## would fly (Sút căng, Bóng bổng, Có thể bật biên). With touch controls the caps show the buttons' names. Thử một cú sút
## (`start_first_shot`) is one lesson of its own without a demo, staged again at once after a miss, whose end card leads
## into a match or to the two short drills of Tập thêm (its second chapter). FootballTutorialRules stages and judges; this screen only shows it.

signal chapter_completed(chapter: int)
signal chapters_requested
signal match_requested
signal exit_requested

enum Phase { DEMO, PLAY, PASSED, DONE }

const COURSE: TutorialCourse = preload("res://data/minigames/head_football/football_course.tres")
const FIRST_SHOT_COURSE: TutorialCourse = preload("res://data/minigames/head_football/football_first_shot.tres")
const FIRST_SHOT_STEP := "Khởi động"
const FIRST_SHOT_DONE := "Bạn vừa ghi bàn!"
const FIRST_SHOT_LINE := "Giờ vào trận thật với máy Dễ."
const PLAY_MATCH := "Vào trận 60 giây"
const EXTRA := "Tập thêm 2 bài"
const EXTRA_STEP := "Tập thêm · Bài %d/%d"
const EXTRA_DONE := "Xong 2 bài tập thêm!"
const LEARN := "Học chơi"
## The touch buttons of the keys (FootballTouchHud).
const TOUCH_KEYS := {"A": "←", "D": "→", "W": "Nhảy", "J": "Sút", "I": "Siêu sút"}
const DEMO_LABEL := "XEM MẪU · Enter bỏ qua"
const DEMO_LABEL_TOUCH := "XEM MẪU"
const PLAY_LABEL := "ĐẾN LƯỢT BẠN"
const STEP_FORMAT := "Chương %d · Bài %d/%d"
const PROGRESS_FORMAT := "%s: %d/%d"
const HINT_FORMAT := "Mẹo: %s"
const RETRY := "Thử lại!"
const DONE_FORMAT := "Xong chương %d · %s"
const DONE_LINE := "Tiếp theo: chương %d · %s"
const ALL_DONE_LINE := "Bạn đã học đủ mọi động tác. Vào trận thôi!"
## Ticks before a drill is staged again, before the next lesson, and the longest a demo runs.
const RESTAGE_TICKS := 50
const PASS_TICKS := 100
## Thử một cú sút: the ball is back at once after a miss, and the end card comes before the next kick-off.
const FIRST_SHOT_RESTAGE_TICKS := 15
const FIRST_SHOT_PASS_TICKS := 40
const DEMO_TICKS := 420
const FLASH_TICKS := 70
## The word by the ball: what it says, how steep a shot is lofted (degrees), how far it looks, and how often it is read
## (so that it does not flicker).
const SHOT_DRIVE := "Sút căng"
const SHOT_LOFT := "Bóng bổng"
const SHOT_WALL := "Có thể bật biên"
const SHOT_LOFT_ANGLE := 30.0
const SHOT_DISTANCE := 900.0
const SHOT_LOOKAHEAD := 110
const SHOT_HINT_TICKS := 6
## Where it is drawn: ahead of the ball and under its path.
const SHOT_HINT_OFFSET := Vector2(8, 5)
const CHECK_SCALE := 3
const FEEDBACK_GAP := 6.0
const KEY_DIM := Color(1, 1, 1, 0.5)
const KEY_BITS := {"A": FootballPlayer.Action.LEFT, "D": FootballPlayer.Action.RIGHT, "W": FootballPlayer.Action.JUMP,
		"J": FootballPlayer.Action.KICK, "I": FootballPlayer.Action.SUPER}
const GOOD := Color("a4bb72")
const BAD := Color("e5ac69")
const DEMO_COLOUR := Color("e5ac69")
const PLAY_COLOUR := Color("a4bb72")
const INK := Color("222034")
## The tick drawn before a success: one character is one pixel.
const CHECK: PackedStringArray = [
	".......#",
	"......##",
	"#....##.",
	"##..##..",
	".####...",
	"..##....",
]

var course: TutorialCourse = COURSE
## Thử một cú sút instead of the course.
var first_shot: bool = false
var chapter: int = 0
var lessons: Array[TutorialLesson] = []
var index: int = 0
var phase: Phase = Phase.DEMO
var rules: FootballTutorialRules
## Ticks until the drill is staged again or the next lesson opens (-1: none pending), and how long the demo has run.
## Tests: the player's turn is played by the demo's keys too.
var autoplay: bool = false
var _wait: int = -1
var _demo_ticks: int = 0
var _flash: String = ""
var _flash_good: bool = false
var _flash_ticks: int = 0
var _shot_ticks: int = 0

@onready var screen: FootballVersusScreen = %Screen


func _ready() -> void:
	(%Feedback as Control).draw.connect(_draw_feedback)
	(%Resume as Button).pressed.connect(resume)
	(%Replay as Button).pressed.connect(func() -> void:
		resume()
		replay_demo())
	(%Skip as Button).pressed.connect(func() -> void:
		resume()
		if first_shot:
			match_requested.emit()
		else:
			next_lesson())
	(%Chapters as Button).pressed.connect(chapters_requested.emit)
	(%Leave as Button).pressed.connect(exit_requested.emit)
	(%Next as Button).pressed.connect(func() -> void: start(chapter + 1))
	(%Play as Button).pressed.connect(match_requested.emit)
	(%DoneChapters as Button).pressed.connect(chapters_requested.emit)
	(%SkipDemo as Button).pressed.connect(skip_demo)
	(%PauseMenu as Control).hide()
	(%Done as Control).hide()
	screen.stepped.connect(_on_stepped)


## Opens Thử một cú sút.
func start_first_shot() -> void:
	first_shot = true
	course = FIRST_SHOT_COURSE
	(%Skip as Button).text = PLAY_MATCH
	(%Chapters as Button).hide()
	(%Play as Button).text = PLAY_MATCH
	(%Play as Button).theme_type_variation = &"OnlinePrimary"
	(%DoneChapters as Button).text = LEARN
	(%Next as Button).text = EXTRA
	(%Next as Button).theme_type_variation = &"OnlineButton"
	(%Play as Button).get_parent().move_child(%Play, (%Next as Button).get_index())
	start(0)


## Opens chapter `chapter_index` at its first lesson.
func start(chapter_index: int) -> void:
	chapter = chapter_index
	lessons = course.lessons_of(chapter)
	(%Done as Control).hide()
	(%Panel as Control).show()
	open_lesson(0)


func lesson() -> TutorialLesson:
	return lessons[index]


func open_lesson(at: int) -> void:
	index = at
	if rules != null:
		rules.release()
	rules = FootballTutorialRules.new(lesson())
	rules.progressed.connect(_on_progressed)
	rules.passed.connect(_on_passed)
	rules.failed.connect(_on_failed)
	rules.whiffed.connect(_on_whiffed)
	_build_keys()
	if first_shot and chapter == 0:
		skip_demo()
	else:
		replay_demo()


## The demo of the lesson on show, from the start.
func replay_demo() -> void:
	phase = Phase.DEMO
	rules.clear()
	_stage()


## The player's turn at once.
func skip_demo() -> void:
	phase = Phase.PLAY
	rules.clear()
	_stage()


## The next lesson, or the chapter's end.
func next_lesson() -> void:
	if index + 1 < lessons.size():
		open_lesson(index + 1)
		return
	phase = Phase.DONE
	screen.paused = true
	screen._refresh_touch_hud()
	var last := chapter + 1 >= course.chapter_count()
	if first_shot:
		(%DoneTitle as Label).text = EXTRA_DONE if last else FIRST_SHOT_DONE
		(%DoneLine as Label).text = FIRST_SHOT_LINE
	else:
		(%DoneTitle as Label).text = DONE_FORMAT % [chapter + 1, course.chapters[chapter]]
		(%DoneLine as Label).text = ALL_DONE_LINE if last else DONE_LINE % [chapter + 2, course.chapters[chapter + 1]]
	(%Next as Button).visible = not last
	(%Panel as Control).hide()
	(%Done as Control).show()
	(%Next as Button if not last and not first_shot else %Play as Button).grab_focus()
	screen.pitch.audio.play(&"cheer")
	if not first_shot:
		chapter_completed.emit(chapter)


func pause() -> void:
	if phase == Phase.DONE or is_paused():
		return
	screen.paused = true
	screen.pitch.set_paused(true)
	screen._refresh_touch_hud()
	(%PauseMenu as Control).show()
	(%Resume as Button).grab_focus()


func resume() -> void:
	(%PauseMenu as Control).hide()
	screen.paused = false
	screen.pitch.set_paused(false)
	screen._refresh_touch_hud()


func is_paused() -> bool:
	return (%PauseMenu as Control).visible


## The player left the window or the tab (the match screen under the lessons lets go of the keys).
func _notification(what: int) -> void:
	if what in FootballVersusScreen.LEFT_NOTICES and rules != null:
		pause()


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
		if first_shot:
			exit_requested.emit()
		else:
			chapters_requested.emit()
	elif is_paused():
		resume()
	else:
		pause()


## Stages the drill again and hands the player's athlete to the demo or to the keys.
func _stage() -> void:
	var drill := rules.stage()
	screen.touch_allowed = phase == Phase.PLAY
	screen.start_lesson(drill, null)
	screen.demo = rules.demo_keys if phase == Phase.DEMO or autoplay else Callable()
	screen._refresh_touch_hud()
	_wait = -1
	_demo_ticks = 0
	_show_shot("")
	_refresh_panel()


func _on_stepped() -> void:
	if rules == null or phase == Phase.DONE:
		return
	rules.watch()
	if phase == Phase.DEMO:
		_demo_ticks += 1
		if _wait < 0 and (rules.decided or _demo_ticks >= DEMO_TICKS):
			_wait = RESTAGE_TICKS
	elif phase == Phase.PLAY and _wait < 0 and rules.decided:
		_wait = FIRST_SHOT_RESTAGE_TICKS if first_shot else RESTAGE_TICKS
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			_after_wait()
	_flash_ticks = maxi(_flash_ticks - 1, 0)
	_watch_shot()
	_refresh_panel()
	(%Feedback as Control).queue_redraw()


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
		_say("%d/%d" % [rules.count, maxi(lesson().goal_count, 1)], true)
		screen.pitch.audio.play(&"ding")


func _on_passed() -> void:
	if phase != Phase.PLAY:
		return
	phase = Phase.PASSED
	_wait = FIRST_SHOT_PASS_TICKS if first_shot else PASS_TICKS
	_say(lesson().praise, true)
	screen.pitch.audio.play(&"ding")


func _on_failed(_fails: int) -> void:
	if phase == Phase.PLAY:
		_say(RETRY, false)


## From the second kick in a row that meets no ball: what to do about it.
func _on_whiffed(whiffs: int) -> void:
	if phase == Phase.PLAY and whiffs >= FootballTutorialRules.TIP_AFTER and not rules.whiff_tip.is_empty():
		_say(rules.whiff_tip, false)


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
	var touch := TouchSettings.is_enabled(screen.settings)
	if first_shot:
		(%Step as Label).text = FIRST_SHOT_STEP if chapter == 0 else EXTRA_STEP % [index + 1, lessons.size()]
	else:
		(%Step as Label).text = STEP_FORMAT % [chapter + 1, index + 1, lessons.size()]
	(%Title as Label).text = current.title
	var demo := phase == Phase.DEMO
	(%Phase as Label).text = (DEMO_LABEL_TOUCH if touch else DEMO_LABEL) if demo else PLAY_LABEL
	(%Phase as Label).add_theme_color_override(&"font_color", DEMO_COLOUR if demo else PLAY_COLOUR)
	var skip_btn := %SkipDemo as Button
	skip_btn.visible = demo
	TouchUi.apply_min_height(skip_btn, touch)
	(%Instruction as Label).text = current.touch_instruction if touch and not current.touch_instruction.is_empty() else current.instruction
	(%Progress as Label).text = PROGRESS_FORMAT % [current.goal_label, rules.count if not demo else 0, maxi(current.goal_count, 1)]
	(%Hint as Label).visible = not demo and rules.hint_shown() and not current.hint.is_empty()
	(%Hint as Label).text = HINT_FORMAT % (_touch_hint(current.hint) if touch else current.hint)
	var caps := (%Keys as HBoxContainer).get_children()
	for i in caps.size():
		var key := current.keys[i]
		var cap := caps[i] as KeyCap
		var shown := str(TOUCH_KEYS.get(key, key)) if touch else key
		if cap.text != shown:
			cap.text = shown
		cap.modulate = Color.WHITE if screen.last_keys & int(KEY_BITS.get(key, 0)) else KEY_DIM


## The word by the ball: only on the player's turn, while the pitch shows the shot.
func _watch_shot() -> void:
	_shot_ticks = maxi(_shot_ticks - 1, 0)
	if phase != Phase.PLAY or rules.decided:
		_show_shot("")
	elif _shot_ticks == 0:
		var word := "" if screen.pitch.paths[0] == null else shot_word(screen.sim, screen.last_keys)
		if word != shot_hint():
			_show_shot(word)
			_shot_ticks = SHOT_HINT_TICKS if not word.is_empty() else 0
	_place_shot()


## How a kick pressed now would fly ("" when it would not meet the ball).
static func shot_word(sim: FootballMatch, keys: int) -> String:
	var shot := sim.preview_kick(0, keys, 0, true, SHOT_DISTANCE, SHOT_LOOKAHEAD)
	if shot == null:
		return ""
	if shot.off_wall:
		return SHOT_WALL
	return SHOT_LOFT if rad_to_deg(atan2(-shot.direction.y, absf(shot.direction.x))) > SHOT_LOFT_ANGLE else SHOT_DRIVE


func _show_shot(word: String) -> void:
	(%ShotHint as OutlineLabel).text = word
	(%ShotHint as Control).visible = not word.is_empty()


## What the word by the ball says now.
func shot_hint() -> String:
	return (%ShotHint as OutlineLabel).text


func _place_shot() -> void:
	var label := %ShotHint as Control
	if not label.visible:
		return
	label.size = label.get_combined_minimum_size()
	var at := screen.pitch.shown_ball + SHOT_HINT_OFFSET
	label.position = at.round().clamp(Vector2(4, 0), size - label.size - Vector2(4, 4))


## The word of the moment under the panel, after the tick for a success.
func _draw_feedback() -> void:
	if _flash_ticks <= 0 or _flash.is_empty():
		return
	var canvas := %Feedback as Control
	var font := get_theme_font(&"font", VersusHudBase.FONT_TYPE)
	var font_size := get_theme_default_font_size()
	var box := OutlineLabel.chunky_size(font, _flash, font_size, VersusHudBase.WORD_SCALE)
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
	OutlineLabel.draw_chunky(canvas, font, Vector2(left + check.x + gap, top), _flash, font_size, VersusHudBase.WORD_SCALE,
			GOOD if _flash_good else BAD)


## What the feedback says now (tests read it).
func feedback() -> String:
	return _flash if _flash_ticks > 0 else ""


static func _touch_hint(text: String) -> String:
	return text.replace("Bấm I ", "Chạm Siêu sút ").replace("bấm J ", "chạm Sút ")
