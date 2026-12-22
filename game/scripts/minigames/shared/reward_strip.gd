class_name RewardStrip
extends VBoxContainer
## The lines at the foot of every minigame's result (PX-21): what the game just brought, as its GameReport tells it, at
## most three. A result that is saved says nothing about the saving; one that is not says why, with Thử lại where sending
## it again can help. Online the room for the lines is kept from the start, so that the buttons under them stay put; a
## line too long for the card ends in "…".

const LINES := 3
const LINE_HEIGHT := 16.0

## Off where the screen marks a record beside its score (Ném bóng, the piano, the classroom): two lines are left.
@export var tells_record: bool = true
@export var centred: bool = false

var _report: GameReport


func _ready() -> void:
	(%Retry as Button).pressed.connect(func() -> void: _report.retry())
	if centred:
		for label: Label in [%Line1, %Line2, %Line3, %Saving]:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func follow(report: GameReport) -> void:
	_report = report
	report.changed.connect(_refresh)
	_refresh()


func set_touch_enabled(on: bool) -> void:
	TouchUi.apply_min_height(%Retry as Control, on)


## The lines on show.
func text() -> String:
	var shown := PackedStringArray()
	for label: Label in [%Line1, %Line2, %Line3, %Saving]:
		if label.is_visible_in_tree():
			shown.append(label.text)
	return "\n".join(shown)


func _refresh() -> void:
	var lines := _report.lines(tells_record)
	for i in LINES:
		var label := get_node("%%Line%d" % (i + 1)) as Label
		label.visible = i < lines.size()
		if label.visible:
			label.text = lines[i][0]
			label.theme_type_variation = &"OnlineGoodTitle" if lines[i][1] else &"OnlineMeta"
	var problem := _report.problem()
	(%Problem as Control).visible = not problem.is_empty()
	(%Saving as Label).text = problem
	(%Retry as Control).visible = _report.can_retry()
	custom_minimum_size.y = 0.0 if _report.saving == GameReport.Saving.OFFLINE \
			else LINE_HEIGHT * (LINES if tells_record else LINES - 1)
