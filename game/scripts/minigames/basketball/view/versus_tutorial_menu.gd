class_name VersusTutorialMenu
extends Control
## Học chơi · chọn chương (G8T-5, PD-065): the three chapters of the course (TutorialCourse), each with its name, its
## lessons and a "Đã xong" chip once finished; Bắt đầu (Học lại when finished) opens it. Esc (or Quay lại) goes back.
## A view only: VersusWiring fills it with the finished chapters and listens to its signals.

signal chapter_chosen(chapter: int)
signal back_requested

const COURSE: TutorialCourse = preload("res://data/minigames/basketball/tutorial_course.tres")
const TITLE_FORMAT := "Chương %d"
const LESSONS_FORMAT := "%d bài · %s"
const START := "Bắt đầu"
const AGAIN := "Học lại"
const NOTE_PC := "Mỗi bài: xem máy làm mẫu rồi tự làm theo · Esc: tạm dừng, xem lại hoặc bỏ qua bài"
const NOTE_TOUCH := "Xem mẫu rồi làm theo các nút trên sân. Chạm II để tạm dừng, xem lại hoặc bỏ qua bài."

## The course on show (head football's inherited menu sets its own, PD-066). Cards past its chapters are hidden.
@export var course: TutorialCourse = COURSE


func _ready() -> void:
	for chapter in course.chapter_count():
		(_node("Start", chapter) as Button).pressed.connect(chapter_chosen.emit.bind(chapter))
		(_node("Title", chapter) as Label).text = TITLE_FORMAT % (chapter + 1)
		(_node("Name", chapter) as Label).text = course.chapters[chapter]
		(_node("Blurb", chapter) as Label).text = LESSONS_FORMAT % [course.lessons_of(chapter).size(), course.blurbs[chapter]]
	for card in range(course.chapter_count(), 3):
		var unused := get_node_or_null("Card%d" % card) as Control
		if unused != null:
			unused.hide()
	(%Back as Button).pressed.connect(back_requested.emit)
	setup([])


## Adapts Back button and chapter Start buttons (>= 44 px) for touch screens while keeping desktop Esc keycap.
func set_touch_enabled(on: bool) -> void:
	TouchUi.apply_back_panel(get_node_or_null("BackPanel") as Control, get_node_or_null("BackPanel/Row/EscKey") as Control,
			get_node_or_null("BackPanel/Row/BackLabel") as Label, on)
	for chapter in course.chapter_count():
		TouchUi.apply_min_height(get_node_or_null("%Start" + str(chapter)) as Control, on)
	($NotePanel/Note as Label).text = NOTE_TOUCH if on else NOTE_PC


## Marks the chapters in `done` as finished.
func setup(done: Array) -> void:
	for chapter in course.chapter_count():
		var finished := chapter in done
		(_node("Done", chapter) as Control).visible = finished
		(_node("Start", chapter) as Button).text = AGAIN if finished else START


## Keyboard focus on the first chapter not finished yet.
func focus_default() -> void:
	for chapter in course.chapter_count():
		if not (_node("Done", chapter) as Control).visible:
			(_node("Start", chapter) as Button).grab_focus()
			return
	(_node("Start", 0) as Button).grab_focus()


func chapter_finished(chapter: int) -> bool:
	return (_node("Done", chapter) as Control).visible


func _node(part: String, chapter: int) -> Node:
	return get_node("%" + part + str(chapter))


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not event.is_echo() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
